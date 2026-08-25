import 'dart:math';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';

/// 서버가 준 실패. **코드를 잃지 않는다.**
///
/// 백엔드는 실패를 `detail: {"code": "...", "params": {...}}`로 준다(`app/core/errors.py`).
/// 그 코드를 버리고 상태 번호만 남기면 화면은 401·404·422를 각각 무슨 뜻인지 모른 채
/// "실패했습니다"로 덮게 된다 — 지금까지 화면마다 상태 번호를 직접 해석하던 자리가
/// 그래서 생겼다.
///
/// **문구를 여기서 만들지 않는다.** 코드만 들고 다니고, 사람이 읽을 말은 화면이
/// [localizedMessage]로 만든다. 서버 문구를 그대로 쓰면 언어가 서버 로케일에 묶인다.
class ApiException implements Exception {
  const ApiException(this.status, this.message, {this.code, this.params = const {}});

  /// HTTP 상태. 네트워크가 아예 안 닿았으면 0이다.
  final int status;

  /// 코드에 대응하는 문구가 없을 때 쓰는 최후의 말. 서버 원문이거나 코드 자체다.
  final String message;

  /// `detail.code`. 없으면 구조화되지 않은 실패다.
  final String? code;

  /// 문구에 끼워 넣을 값들(`{name}` 같은 자리).
  final Map<String, dynamic> params;

  /// 이 코드를 화면 언어로 옮긴다. 모르는 코드면 [message]가 남는다 —
  /// **모르는 실패를 조용히 삼키지 않는다.**
  String localizedMessage(BuildContext context) {
    final c = code;
    if (c == null) return message;
    return AppLocalizations.of(context).errorMessageOrNull(c, params) ?? message;
  }

  @override
  String toString() => 'ApiException($status, ${code ?? "-"}, $message)';
}

/// [DioException]에서 [ApiException]을 꺼낸다. 없으면 null — 그때는 부르는 쪽이
/// 자기 말로 실패를 설명해야 한다.
ApiException? apiExceptionOf(Object? e) =>
    e is DioException && e.error is ApiException ? e.error as ApiException : null;

/// 실패 하나를 화면에 쓸 한 문장으로. 화면마다 상태 번호를 다시 해석하지 않도록
/// 순서를 여기 한 자리에 둔다:
///
/// 1. **서버가 준 코드** — 아는 코드면 그 말이 가장 정확하다.
/// 2. **401·422** — 로그인하고 왔는데도 나온다면 토큰이 만료됐거나 다른 기기에서
///    로그아웃된 것이다. "실패했습니다"로 덮으면 사용자가 할 수 있는 일(다시 로그인)을
///    알 수 없다.
/// 3. [fallback] — 그 동작에서만 할 수 있는 말(평가를 못 보냈다, 덧글을 못 썼다).
///
/// 모르는 코드를 여기서 "알 수 없는 오류"로 만들지 않는다. 서버가 새 코드를
/// 내보내기 시작해도 아무도 눈치채지 못하게 되기 때문이다.
String failureMessage(BuildContext context, Object error, String fallback) {
  final api = apiExceptionOf(error);
  if (api == null) return fallback;

  final code = api.code;
  if (code != null) {
    final localized =
        AppLocalizations.of(context).errorMessageOrNull(code, api.params);
    if (localized != null) return localized;
  }
  if (api.status == 401 || api.status == 422) {
    return AppLocalizations.of(context).sessionExpired;
  }
  return fallback;
}

/// 백엔드 API 클라이언트 — 모든 데이터 접근은 backend 경유.
/// Supabase 직접 접근 금지 (결정 15-4 — 필요성은 G6 모니터링).
///
/// 배포 단위마다 인스턴스를 따로 만든다: universe-api(열람·평가)와 app-api(계정·지갑,
/// 결정 31). baseUrl만 다르고 규칙은 같다.
///
/// **frontend와 공유하지 않는다**(총괄 확정 2026-08 — 각 앱이 자기 것을 갖는다).
/// 대신 **갈라지면 안 되는 것**은 같은 규칙으로 둔다. 아래 멱등성이 그것이다.
class ApiClient {
  /// [adapter]는 **검사용**이다. 실제 네트워크 없이 인터셉터가 무엇을 붙이고 몇 번
  /// 보내는지 보려면 여기를 갈아 끼워야 한다 — 멱등성은 틀려도 조용해서, 눈으로
  /// 확인할 자리가 없으면 확인되지 않는다.
  ApiClient({required String baseUrl, HttpClientAdapter? adapter})
      : _dio = Dio(BaseOptions(
          baseUrl: baseUrl,
          connectTimeout: const Duration(seconds: 15),
          receiveTimeout: const Duration(seconds: 30),
        )) {
    if (adapter != null) _dio.httpClientAdapter = adapter;
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final user = _currentUser();
        if (user != null) {
          final token = await user.getIdToken();
          options.headers['Authorization'] = 'Bearer $token';
        }
        if (options.method == 'POST' && _isIdempotent(options.path)) {
          // 재시도가 **같은 키**를 보내야 서버 캐시에 맞는다. 그래서 키를 extra에
          // 남겨 두고, 재시도 때는 새로 만들지 않는다.
          final key = options.extra[_keyField] as String? ??
              _newIdempotencyKey(user?.uid);
          options.extra[_keyField] = key;
          options.headers['Idempotency-Key'] = key;
        }
        handler.next(options);
      },
      onError: (DioException e, handler) async {
        final req = e.requestOptions;

        // ── 응답이 아예 없다: 끊겼거나 시간이 다 됐다 ──
        //
        // **요청이 서버에 닿았는지 알 수 없는 상태다.** 그냥 다시 보내면 두 번
        // 처리될 수 있고, 그 대상이 결제면 돈이 두 번 빠진다. 같은
        // Idempotency-Key로 보내면 서버가 첫 응답을 돌려주므로 그 위험이 없다.
        if (e.response == null &&
            req.method == 'POST' &&
            _isIdempotent(req.path) &&
            req.extra[_retriedField] != true) {
          req.extra[_retriedField] = true;
          try {
            return handler.resolve(await _dio.fetch(req));
          } catch (_) {
            // 두 번째도 실패하면 아래로 흘려 원래 오류를 그대로 준다.
          }
        }

        // ── 401: 토큰이 만료됐을 수 있다 ──
        //
        // 인터셉터가 붙인 토큰은 그 시점에 유효했다. 서버까지 가는 사이에 만료되면
        // 401이 오는데, 강제 갱신 후 한 번 더 보내면 대부분 통과한다. 이걸 안 하면
        // 앱을 오래 열어 둔 사용자가 아무 이유 없이 로그인 만료를 본다.
        final user = _currentUser();
        if (e.response?.statusCode == 401 &&
            user != null &&
            req.extra[_authRetriedField] != true) {
          req.extra[_authRetriedField] = true;
          try {
            final token = await user.getIdToken(true);
            req.headers['Authorization'] = 'Bearer $token';
            return handler.resolve(await _dio.fetch(req));
          } catch (_) {
            return handler.reject(e);
          }
        }

        // ── 서버가 준 실패를 코드째 싣는다 ──
        final detail = e.response?.data is Map
            ? (e.response!.data as Map)['detail']
            : null;
        if (detail is Map && detail['code'] is String) {
          final code = detail['code'] as String;
          return handler.reject(DioException(
            requestOptions: req,
            response: e.response,
            error: ApiException(
              e.response?.statusCode ?? 500,
              code,
              code: code,
              params: detail['params'] is Map
                  ? Map<String, dynamic>.from(detail['params'] as Map)
                  : const {},
            ),
          ));
        }

        // 응답이 없는 실패도 코드로 만든다. 화면이 "왜"를 물을 자리를 남긴다.
        if (e.response == null) {
          final timeout = e.type == DioExceptionType.connectionTimeout ||
              e.type == DioExceptionType.receiveTimeout;
          return handler.reject(DioException(
            requestOptions: req,
            error: ApiException(
              0,
              timeout ? 'CONNECTION_TIMEOUT' : 'NETWORK_UNAVAILABLE',
              code: timeout ? 'CONNECTION_TIMEOUT' : 'NETWORK_UNAVAILABLE',
            ),
          ));
        }

        // **코드가 없는 HTTP 실패도 감싼다.** 여기서 그냥 흘려보내면 화면은 상태
        // 번호를 볼 방법이 없고, 401을 "로그인이 만료됐다"로 말해 주는 자리가 죽는다
        // — 서버가 모든 실패에 코드를 싣는 것은 아니다.
        final raw = e.response?.data;
        final rawDetail = raw is Map ? raw['detail'] : null;
        return handler.reject(DioException(
          requestOptions: req,
          response: e.response,
          error: ApiException(
            e.response?.statusCode ?? 0,
            rawDetail is String ? rawDetail : (e.message ?? 'request failed'),
          ),
        ));
      },
    ));
  }

  final Dio _dio;

  Future<Map<String, dynamic>> getJson(String path,
      {Map<String, dynamic>? query}) async {
    final res = await _dio.get<Map<String, dynamic>>(path, queryParameters: query);
    return res.data ?? const {};
  }

  Future<List<dynamic>> getList(String path, {Map<String, dynamic>? query}) async {
    final res = await _dio.get<List<dynamic>>(path, queryParameters: query);
    return res.data ?? const [];
  }

  Future<Map<String, dynamic>> postJson(String path, Object body) async {
    final res = await _dio.post<Map<String, dynamic>>(path, data: body);
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> putJson(String path, Object body) async {
    final res = await _dio.put<Map<String, dynamic>>(path, data: body);
    return res.data ?? const {};
  }

  Future<Map<String, dynamic>> patchJson(String path, Object body) async {
    final res = await _dio.patch<Map<String, dynamic>>(path, data: body);
    return res.data ?? const {};
  }

  Future<void> delete(String path) => _dio.delete<void>(path);
}

/// 지금 로그인한 사용자. **Firebase가 없는 환경에서도 죽지 않는다** — 검사와 로컬
/// 스캐폴드가 그렇다. 그때는 토큰이 안 붙고 서버가 401로 답하는데, 그건 올바른
/// 결과다(`auth.dart`가 화면에서 같은 태도를 취한다).
User? _currentUser() {
  try {
    return FirebaseAuth.instance.currentUser;
  } catch (_) {
    return null;
  }
}

const _keyField = 'idempotencyKey';
const _retriedField = 'idempotencyRetried';
const _authRetriedField = 'authRetried';

/// 같은 요청이 두 번 처리되면 안 되는 POST 경로.
///
/// **여기 빠진 경로는 재시도되지 않는다** — 안전한 쪽이다. 반대로 잘못 넣으면
/// 재시도가 조용히 일어나므로, 서버가 Idempotency-Key를 실제로 처리하는 경로만 넣는다.
///
/// GET·PUT·DELETE는 넣지 않는다. 본래 여러 번 보내도 같은 결과라, 키가 없어도 된다
/// (평가 제출이 PUT인 이유이기도 하다).
///
/// **결제·구매가 생기면 여기 들어온다.** 지갑은 app-api에 있고(결정 31) universe가
/// 직접 부르므로, 그 경로를 만들 때 이 목록에 같이 넣어야 한다. 넣지 않으면 끊긴
/// 네트워크 한 번에 돈이 두 번 빠지고, **두 요청 다 200이라 어디서도 실패가 안 난다.**
bool _isIdempotent(String rawPath) {
  const paths = {
    // 계정 생성. 서버가 멱등으로 만들어 두었지만(재로그인에도 부른다), 끊긴 네트워크
    // 뒤의 재시도가 안전하려면 키가 있어야 한다.
    '/auth/register',
  };
  return paths.contains(_relative(rawPath));
}

/// `/api/v1` 앞을 떼어 낸다.
///
/// 절대 URL로 부르는 자리가 생기면(다른 배포 단위를 직접 가리킬 때) 경로 대조가
/// 전부 빗나가고 **키가 조용히 안 붙는다.** 접두사가 어디에 있든 같게 보이도록 자른다.
String _relative(String path) {
  const marker = '/api/v1';
  final i = path.indexOf(marker);
  return i >= 0 ? path.substring(i + marker.length) : path;
}

/// 키에 uid를 접두해 사용자 단위로 네임스페이스한다.
///
/// 서버는 이 키를 문서 ID로 그대로 쓴다. uid가 없으면 두 사용자가 우연히 같은 키를
/// 보낼 때 교차 캐시 히트가 이론적으로 가능하다 — 서버 미들웨어는 라우트 의존성보다
/// 먼저 돌아서 검증된 uid가 없으므로(토큰 재검증은 비싸다), 클라이언트가 붙이는 것이
/// 싼 해법이다. 로그에서 키를 추적하기도 쉬워진다.
String _newIdempotencyKey(String? uid) {
  final rand = Random.secure();
  final random =
      List.generate(32, (_) => rand.nextInt(16).toRadixString(16)).join();
  return '${uid ?? 'anon'}:$random';
}

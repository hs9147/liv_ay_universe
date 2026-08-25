import 'dart:math';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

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

        handler.next(e);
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

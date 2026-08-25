import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/l10n/app_localizations.dart';
import 'package:liv_ay_universe/services/api_client.dart';

import 'support/app.dart';

/// 서버가 준 실패 코드가 **화면 말까지 살아서 오는가.**
///
/// 끊기면 401도 404도 "실패했습니다"가 되고, 사용자는 자기가 할 수 있는 일을 알 수
/// 없다. 조용히 끊기는 종류라 여기서 잡는다.
///
/// 검사를 둘로 나눈다: 인터셉터가 코드를 꺼내는지는 실제 Dio로, 그 코드가 문구가
/// 되는지는 위젯으로. **위젯 검사 안에서 Dio를 기다리면 안 된다** — flutter_test는
/// 가짜 시계로 돌아서 실제 I/O의 Future가 영영 완료되지 않는다.
class _Responds implements HttpClientAdapter {
  _Responds(this.status, this.body);

  final int status;
  final String body;

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream,
      Future<void>? cancelFuture) async =>
      ResponseBody.fromString(body, status,
          headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});

  @override
  void close({bool force = false}) {}
}

Future<ApiException?> _capture(int status, String body) async {
  final client =
      ApiClient(baseUrl: 'https://example.test', adapter: _Responds(status, body));
  try {
    await client.getJson('/api/v1/boardgames/x');
    return null;
  } catch (e) {
    return apiExceptionOf(e);
  }
}

/// 화면 안에서 문구를 만든다. 에러는 미리 만들어 넘긴다 — 여기서 통신하지 않는다.
Future<String> _message(WidgetTester tester, Object error, String fallback) async {
  late String out;
  await tester.pumpWidget(testApp(Builder(builder: (context) {
    out = failureMessage(context, error, fallback);
    return const SizedBox.shrink();
  })));
  return out;
}

/// 인터셉터를 거친 것과 같은 모양의 실패.
DioException _wrapped(ApiException api) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      error: api,
    );

void main() {
  group('인터셉터가 코드를 꺼낸다', () {
    test('구조화 에러는 코드째 온다', () async {
      final api = await _capture(
          404, '{"detail":{"code":"STUDIO_BOARDGAME_NOT_PUBLISHED","params":{}}}');
      expect(api, isNotNull);
      expect(api!.code, 'STUDIO_BOARDGAME_NOT_PUBLISHED');
      expect(api.status, 404);
    });

    test('코드가 없는 실패는 code가 null이다 — 없는 것을 지어내지 않는다', () async {
      final api = await _capture(500, '{"detail":"boom"}');
      expect(api?.code, isNull);
      expect(api?.status, 500);
    });

    test('params가 함께 실린다', () async {
      final api = await _capture(
          400, '{"detail":{"code":"COMMENT_TOO_LONG","params":{"max":500}}}');
      expect(api?.params['max'], 500);
    });
  });

  group('코드가 화면 말이 된다', () {
    testWidgets('아는 코드는 화면 언어로 옮겨진다', (tester) async {
      final msg = await _message(
        tester,
        _wrapped(const ApiException(404, 'STUDIO_BOARDGAME_NOT_PUBLISHED',
            code: 'STUDIO_BOARDGAME_NOT_PUBLISHED')),
        '기본 문구',
      );
      expect(msg, '아직 공개되지 않은 게임입니다.');
    });

    testWidgets('모르는 코드는 부르는 쪽 말이 남는다 — 알 수 없는 오류로 덮지 않는다', (tester) async {
      // 서버가 새 코드를 내보내기 시작해도 화면이 뭉개면 아무도 눈치채지 못한다.
      final msg = await _message(
        tester,
        _wrapped(const ApiException(400, 'SOME_NEW_CODE', code: 'SOME_NEW_CODE')),
        '평가를 보내지 못했습니다.',
      );
      expect(msg, '평가를 보내지 못했습니다.');
    });

    testWidgets('401은 코드가 없어도 로그인 만료로 말한다', (tester) async {
      // 로그인하고 왔는데도 401이면 토큰이 만료된 것이다 — 할 수 있는 일이 있다.
      final msg = await _message(
        tester,
        _wrapped(const ApiException(401, 'Unauthorized')),
        '평가를 보내지 못했습니다.',
      );
      expect(msg, contains('로그인'));
    });

    testWidgets('ApiException이 아닌 실패는 부르는 쪽 말 그대로다', (tester) async {
      final msg = await _message(tester, Exception('boom'), '평가를 보내지 못했습니다.');
      expect(msg, '평가를 보내지 못했습니다.');
    });

    testWidgets('params는 문구 자리에 꽂힌다', (tester) async {
      // 치환이 안 되면 사용자가 '{max}'를 그대로 본다.
      late String? out;
      await tester.pumpWidget(testApp(Builder(builder: (context) {
        out = AppLocalizations.of(context)
            .errorMessageOrNull('COMMENT_TOO_LONG', {'max': 500});
        return const SizedBox.shrink();
      })));
      expect(out, isNotNull);
      expect(out, isNot(contains('{')));
    });
  });
}

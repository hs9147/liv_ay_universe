import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/services/api_client.dart';

/// 멱등성은 **틀려도 조용하다.** 키가 안 붙은 채 재시도되면 두 요청 다 200이라
/// 화면에도 로그에도 아무 일이 없고, 그 대상이 결제면 돈만 두 번 빠진다. 그래서
/// 여기서 잡는다.
///
/// Dio 어댑터를 갈아 끼워 실제 네트워크 없이 헤더와 재시도 횟수를 본다.
class _Recorder implements HttpClientAdapter {
  _Recorder({this.failFirst = false});

  /// 첫 요청을 네트워크 오류로 떨어뜨린다 — "닿았는지 알 수 없는" 상태의 재현.
  final bool failFirst;

  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<List<int>>? requestStream,
      Future<void>? cancelFuture) async {
    requests.add(options);
    if (failFirst && requests.length == 1) {
      throw DioException.connectionError(
          requestOptions: options, reason: 'simulated');
    }
    return ResponseBody.fromString('{"ok":true}', 200,
        headers: {Headers.contentTypeHeader: [Headers.jsonContentType]});
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(_Recorder rec) =>
    ApiClient(baseUrl: 'https://example.test', adapter: rec);

void main() {
  test('멱등 경로 POST에는 Idempotency-Key가 붙는다', () async {
    final rec = _Recorder();
    await _client(rec).postJson('/api/v1/auth/register', {'nickname': 'x'});

    final key = rec.requests.single.headers['Idempotency-Key'] as String?;
    expect(key, isNotNull);
    // uid를 앞에 붙여 사용자 단위로 갈라 둔다. 로그인 전이면 'anon'.
    expect(key, startsWith('anon:'));
    expect(key!.split(':').last.length, 32);
  });

  test('목록에 없는 POST에는 붙지 않는다', () async {
    final rec = _Recorder();
    await _client(rec).postJson('/api/v1/comments', {'body': 'x'});
    expect(rec.requests.single.headers.containsKey('Idempotency-Key'), isFalse);
  });

  test('GET에는 붙지 않는다 — 여러 번 보내도 같은 결과다', () async {
    final rec = _Recorder();
    await _client(rec).getJson('/api/v1/boardgames');
    expect(rec.requests.single.headers.containsKey('Idempotency-Key'), isFalse);
  });

  test('네트워크가 끊기면 같은 키로 한 번 더 보낸다', () async {
    final rec = _Recorder(failFirst: true);
    await _client(rec).postJson('/api/v1/auth/register', {'nickname': 'x'});

    expect(rec.requests.length, 2, reason: '한 번만 재시도한다');
    // **키가 같아야** 서버가 첫 응답을 돌려준다. 새 키면 두 번 처리된다.
    expect(rec.requests[0].headers['Idempotency-Key'],
        rec.requests[1].headers['Idempotency-Key']);
  });

  test('멱등 목록에 없으면 끊겨도 다시 보내지 않는다', () async {
    final rec = _Recorder(failFirst: true);
    await expectLater(
      _client(rec).postJson('/api/v1/comments', {'body': 'x'}),
      throwsA(isA<DioException>()),
    );
    expect(rec.requests.length, 1);
  });
}

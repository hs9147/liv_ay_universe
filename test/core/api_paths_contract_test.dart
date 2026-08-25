// universe가 부르는 경로가 백엔드에 **실재하는가.**
//
// 지금까지 universe에는 이 검사가 없었다. frontend에는 있는데 여기만 없어서,
// 백엔드에서 라우트 이름이 바뀌면 앱은 404를 받고 화면에는 "목록을 불러오지
// 못했습니다"만 떴다 — 어디서도 계약이 깨졌다고 말해 주지 않는다.
//
// **어느 단위를 부르는지까지 본다.** 열람·평가는 universe-api지만, **계정과 지갑은
// app-api에 남는다**(결정 31 — 지갑에 네트워크 경계를 넣지 않는다). 그래서 "백엔드
// 어딘가에는 있다"로 만족하지 않고, 파일이 부르도록 허락된 단위에 있는지를 본다:
//
//   app_api.dart  → app-api      (가입·계정·지갑)
//   그 외          → universe-api (발행물 열람·평가)
//
// 이 경계가 흐려지면 결정 31이 정한 배포 단위가 코드에서 의미를 잃는다 — app-api
// 경로가 아무 파일에서나 튀어나오면 무엇이 어느 단위에 묶여 있는지 아무도 모른다.
//
// 스냅숏 갱신: 백엔드 저장소에서
//   UPDATE_OPENAPI_SNAPSHOT=1 pytest tests/test_openapi_snapshot.py
// 실행 후 liv_ay_backend/tests/openapi_paths.json 을 test/core/ 로 복사.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 경로 세그먼트 정규화: 백엔드 '{param}'과 클라이언트 '$variable'을 모두 '*'로.
String _normalize(String path) => path
    .split('/')
    .map((s) => s.startsWith('{') || s.contains(r'$') ? '*' : s)
    .join('/');

void main() {
  final snapshot =
      json.decode(File('test/core/openapi_paths.json').readAsStringSync())
          as Map<String, dynamic>;

  Set<String> pathsOf(String unit) =>
      (snapshot[unit] as Map<String, dynamic>).keys.map(_normalize).toSet();

  test('services의 모든 경로가 허락된 배포 단위에 존재한다', () {
    final universe = pathsOf('universe');
    final app = pathsOf('app');
    final media = pathsOf('media');

    final missing = <String>{};
    final wrongUnit = <String>{};

    for (final file in Directory('lib/services').listSync().whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      // api_client.dart는 경로를 **부르는** 파일이 아니라 클라이언트 자체다. 접두사
      // 상수('/api/v1')와 멱등 목록이 들어 있어 여기서 보면 호출로 오인된다.
      if (file.path.endsWith('api_client.dart')) continue;
      // app-api를 부르는 자리는 app_api.dart 하나다. 그 규칙이 여기서 지켜진다.
      final callsAppApi = file.path.endsWith('app_api.dart');
      final allowed = callsAppApi ? app : universe;
      final other = callsAppApi ? universe.union(media) : app.union(media);
      final allowedName = callsAppApi ? 'app-api' : 'universe-api';

      for (final m in RegExp(r"'(/api/v1[^']*)'").allMatches(file.readAsStringSync())) {
        var path = m.group(1)!;
        final q = path.indexOf('?');
        if (q >= 0) path = path.substring(0, q);
        final normalized = _normalize(path);
        if (allowed.contains(normalized)) continue;
        if (other.contains(normalized)) {
          wrongUnit.add('${file.path}: $path → $allowedName에 없고 다른 단위에 있다');
        } else {
          missing.add(path);
        }
      }
    }

    expect(
      wrongUnit,
      isEmpty,
      reason: '파일이 부르도록 허락되지 않은 단위의 경로입니다(결정 31):\n'
          '${wrongUnit.join("\n")}',
    );
    expect(
      missing,
      isEmpty,
      reason: '백엔드에 없는 경로를 호출하고 있습니다: $missing\n'
          '백엔드 라우트가 바뀌었다면 스냅숏을 재생성해 '
          'test/core/openapi_paths.json 을 갱신하세요.',
    );
  });

  test('universe-api가 네 축을 다 서비스한다', () {
    // 스냅숏 쪽 사실 확인. 축이 하나 빠지면 위 검사는 "부르지도 않으니 통과"가
    // 되는데, 그건 앱이 그 축을 잃은 것이지 계약이 맞는 것이 아니다.
    final universe = pathsOf('universe');

    for (final axis in ['ebooks', 'comics', 'reels']) {
      expect(universe, contains('/api/v1/$axis'), reason: axis);
      expect(universe, contains('/api/v1/$axis/*'), reason: axis);
      expect(universe, contains('/api/v1/$axis/me'), reason: axis);
      expect(universe, contains('/api/v1/$axis/*/visibility'), reason: axis);
    }
    expect(universe, contains('/api/v1/community/authors/*'));
  });
}

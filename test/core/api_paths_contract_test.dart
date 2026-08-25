// universe가 부르는 경로가 백엔드에 **실재하는가.**
//
// 지금까지 universe에는 이 검사가 없었다. frontend에는 있는데 여기만 없어서,
// 백엔드에서 라우트 이름이 바뀌면 앱은 404를 받고 화면에는 "목록을 불러오지
// 못했습니다"만 떴다 — 어디서도 계약이 깨졌다고 말해 주지 않는다.
//
// **universe-api만 본다.** 이 앱은 다른 배포 단위를 부르지 않는다(결정 15-4 —
// 데이터 접근은 backend 경유 전용). app-api에만 있는 경로를 부르고 있으면 그것도
// 결함이므로, "백엔드 어딘가에는 있다"로 만족하지 않는다.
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

  test('services의 모든 경로가 universe-api에 존재한다', () {
    final universe = pathsOf('universe');
    final elsewhere = pathsOf('app').union(pathsOf('media'));

    final missing = <String>{};
    final wrongUnit = <String>{};

    for (final file in Directory('lib/services').listSync().whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      for (final m in RegExp(r"'(/api/v1[^']*)'").allMatches(file.readAsStringSync())) {
        var path = m.group(1)!;
        final q = path.indexOf('?');
        if (q >= 0) path = path.substring(0, q);
        final normalized = _normalize(path);
        if (universe.contains(normalized)) continue;
        if (elsewhere.contains(normalized)) {
          wrongUnit.add('$path → universe-api에 없고 다른 단위에 있다');
        } else {
          missing.add(path);
        }
      }
    }

    expect(
      wrongUnit,
      isEmpty,
      reason: 'universe는 universe-api만 부른다(결정 15-4). 다른 단위의 경로를 '
          '부르고 있습니다:\n${wrongUnit.join("\n")}',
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

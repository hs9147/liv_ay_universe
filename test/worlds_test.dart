import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/l10n/app_localizations.dart';
import 'package:liv_ay_universe/screens/community_landing_screen.dart';
import 'package:liv_ay_universe/screens/worlds_screen.dart';
import 'package:liv_ay_universe/services/community.dart';
import 'package:liv_ay_universe/services/society_worlds.dart';

import 'support/app.dart';

/// 세계 페이지 — society가 준 세계·시계·장소·연결을 그대로 그린다.
///
/// 못 박는 것: 계약대로 읽는다(시계·궤도가 null이어도), 열린 연결과 닫힌 연결을
/// 다르게 말한다, society 주소가 없는 빌드에는 입구가 없다.

Widget _worlds(List<SocietyWorld> worlds) => ProviderScope(
  overrides: [worldsProvider.overrideWith((ref) async => worlds)],
  child: testApp(const WorldsScreen()),
);

Widget _community(String societyUrl) => ProviderScope(
  overrides: [
    browseWorksProvider.overrideWith((ref) async => const <CommunityWork>[]),
    societyBaseUrlProvider.overrideWithValue(societyUrl),
    worldsProvider.overrideWith((ref) async => const <SocietyWorld>[]),
  ],
  child: testApp(const Scaffold(body: CommunityScreen())),
);

void main() {
  group('JSON', () {
    test('계약의 모든 필드를 읽는다', () {
      final w = SocietyWorld.fromJson({
        'name': 'main',
        'description': '현실과 이어진 세계',
        'clock': {
          'mode': 'real',
          'rate': 1,
          'epoch_ref': '2026-11-25T00:00:00+09:00',
          'epoch_world': '2026-11-25T00:00:00',
          'calendar': 'gregorian',
          'now_world': '2026-11-25T03:12:00',
        },
        'places': [
          {'name': '여의도공원', 'description': '넓은 공원', 'location': {'label': '서울 여의도공원', 'lat': 37.52, 'lon': 126.92, 'resolved': '여의도공원, 서울'}},
          {'name': '편의점', 'description': ''},
        ],
        'links': [
          {
            'from': 'main',
            'to': 'dreamland',
            'movement': false,
            'messaging': true,
            'one_way': true,
            'hold': true,
            'orbit': {'period_hours': 168, 'window_hours': 6, 'phase_hours': 0},
            'open': false,
            'next_change': '2026-11-30T00:00:00Z',
          },
        ],
      });

      expect(w.name, 'main');
      expect(w.clock!.mode, 'real');
      expect(w.clock!.rate, 1.0);
      expect(w.clock!.nowWorld, '2026-11-25T03:12:00');
      expect(w.clock!.calendar, 'gregorian');
      expect(w.places, hasLength(2));
      expect(w.places[0].location, '여의도공원, 서울');
      expect(w.places[1].location, isNull);
      final l = w.links.single;
      expect(l.oneWay, isTrue);
      expect(l.hold, isTrue);
      expect(l.messaging, isTrue);
      expect(l.movement, isFalse);
      expect(l.orbit!.periodHours, 168);
      expect(l.orbit!.windowHours, 6);
      expect(l.open, isFalse);
      expect(l.nextChange, DateTime.utc(2026, 11, 30));
    });

    test('시계·궤도·다음 변화가 null이어도 읽는다', () {
      final w = SocietyWorld.fromJson({
        'name': 'dreamland',
        'description': '',
        'clock': null,
        'places': [],
        'links': [
          {
            'from': 'dreamland',
            'to': 'main',
            'movement': true,
            'messaging': true,
            'one_way': false,
            'hold': false,
            'orbit': null,
            'open': true,
            'next_change': null,
          },
        ],
      });

      expect(w.clock, isNull);
      expect(w.places, isEmpty);
      expect(w.links.single.orbit, isNull);
      expect(w.links.single.nextChange, isNull);
      expect(w.links.single.open, isTrue);
    });
  });

  test('남은 시간은 분을 올려 짧게 말한다', () {
    final l10n = AppLocalizations(const Locale('ko'));
    expect(formatCountdown(l10n, const Duration(seconds: 10)), '1분');
    expect(
      formatCountdown(l10n, const Duration(hours: 3, minutes: 29, seconds: 30)),
      '3시간 30분',
    );
    expect(formatCountdown(l10n, const Duration(days: 2, hours: 5)), '2일 5시간');
    // 이미 지난 시각도 "0분"이나 음수로 그리지 않는다.
    expect(formatCountdown(l10n, const Duration(minutes: -3)), '1분');
  });

  testWidgets('세계의 설명·시계·장소·연결을 그린다', (tester) async {
    await tester.pumpWidget(
      _worlds([
        const SocietyWorld(
          name: 'main',
          description: '현실과 이어진 세계',
          clock: WorldClock(
            mode: 'real',
            rate: 1,
            nowWorld: '2026-11-25T03:12',
          ),
          places: [WorldPlace(name: '여의도공원', description: '넓은 공원')],
        ),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('현실과 이어진 세계'), findsOneWidget);
    expect(find.text('실시간 · ×1 · 지금 2026-11-25T03:12'), findsOneWidget);
    expect(find.text('여의도공원'), findsOneWidget);
  });

  testWidgets('열린 연결과 닫힌 연결을 다르게 말하고, 다음 변화까지 남은 시간을 준다', (tester) async {
    final soon = DateTime.now().add(const Duration(hours: 2, minutes: 10));
    await tester.pumpWidget(
      _worlds([
        SocietyWorld(
          name: 'main',
          links: [
            WorldLink(
              from: 'main',
              to: 'dreamland',
              messaging: true,
              oneWay: true,
              orbit: const WorldOrbit(periodHours: 168, windowHours: 6),
              open: false,
              nextChange: soon,
            ),
            WorldLink(
              from: 'main',
              to: 'harbor',
              movement: true,
              orbit: const WorldOrbit(periodHours: 24, windowHours: 3),
              open: true,
              nextChange: soon,
            ),
            const WorldLink(from: 'main', to: 'garden', open: true),
          ],
        ),
        const SocietyWorld(name: 'dreamland'),
      ]),
    );
    await tester.pumpAndSettle();

    expect(find.text('main → dreamland'), findsOneWidget);
    expect(find.textContaining(RegExp('^닫힘 · ')), findsOneWidget);
    expect(find.textContaining('후 열림'), findsOneWidget);
    expect(find.textContaining(RegExp('^열림 · ')), findsOneWidget);
    expect(find.textContaining('후 닫힘'), findsOneWidget);
    expect(find.text('늘 열림'), findsOneWidget);
    expect(find.byIcon(Icons.link_off), findsOneWidget);
    expect(find.byIcon(Icons.link), findsNWidgets(2));
  });

  testWidgets('세계가 없으면 그렇다고 말한다', (tester) async {
    await tester.pumpWidget(_worlds(const []));
    await tester.pumpAndSettle();

    expect(find.text('아직 세계가 없습니다.'), findsOneWidget);
  });

  testWidgets('불러오지 못하면 다시 시도할 자리를 준다', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          worldsProvider.overrideWith(
            (ref) => Future<List<SocietyWorld>>.error(Exception('네트워크')),
          ),
        ],
        child: testApp(const WorldsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('목록을 불러오지 못했습니다.'), findsOneWidget);
    expect(find.text('다시 시도'), findsOneWidget);
  });

  testWidgets('society 주소가 없으면 커뮤니티 탭에 입구가 없다', (tester) async {
    await tester.pumpWidget(_community(''));
    await tester.pumpAndSettle();

    expect(find.text('세계'), findsNothing);
  });

  testWidgets('society 주소가 있으면 입구를 눌러 세계 페이지로 간다', (tester) async {
    await tester.pumpWidget(_community('http://society.test'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('세계'));
    await tester.pumpAndSettle();

    expect(find.byType(WorldsScreen), findsOneWidget);
    expect(find.text('아직 세계가 없습니다.'), findsOneWidget);
  });
}

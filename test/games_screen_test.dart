import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/games_screen.dart';
import 'package:liv_ay_universe/services/community.dart';
import 'package:liv_ay_universe/services/game_host.dart';
import 'package:liv_ay_universe/services/public_games.dart';
import 'package:liv_ay_universe/services/vn_link.dart';

import 'support/app.dart';

/// [embedded]는 Unity as a Library가 이 빌드에 들어 있는지다 — 실행 버튼이 있고
/// 없고가 여기서 갈린다. 기본값이 false인 이유는 검사 환경에 Unity가 없기 때문이고,
/// 화면의 기본값이 false인 이유와 같다.
Widget _screen(List<PublicGame> games,
        {bool embedded = false,
        Locale locale = const Locale('ko'),
        List<CommunityWork> vn = const []}) =>
    ProviderScope(
      overrides: [
        publicGamesProvider.overrideWith((ref) async => games),
        gameHostAvailableProvider.overrideWith((ref) async => embedded),
        // VN 탭은 커뮤니티와 **같은 provider**를 읽는다 — 목록 구현이 둘이 되지
        // 않게 한 결과가 검사에도 그대로 나온다.
        browseWorksProvider.overrideWith((ref) async => vn),
      ],
      child: testApp(Scaffold(body: GamesScreen()), locale: locale),
    );

void main() {
  testWidgets('공개된 게임이 목록에 뜬다', (tester) async {
    await tester.pumpWidget(_screen(const [
      PublicGame(gameId: 'bg_1', name: '우물고누', version: 2),
      PublicGame(gameId: 'bg_2', name: '장기', version: 1),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('우물고누'), findsOneWidget);
    expect(find.textContaining('v2'), findsOneWidget);
    expect(find.text('장기'), findsOneWidget);
  });

  testWidgets('공개된 게임이 없는 것은 정상 상태다', (tester) async {
    // 작업은 비공개가 기본이고 발행만으로는 오지 않으므로, 빈 목록이 오류로 보이면 안 된다.
    await tester.pumpWidget(_screen(const []));
    await tester.pumpAndSettle();

    expect(find.text('아직 공개된 게임이 없습니다.'), findsOneWidget);
  });

  testWidgets('최소 인원을 넘긴 평가는 목록에 공개된다', (tester) async {
    await tester.pumpWidget(_screen(const [
      PublicGame(
        gameId: 'bg_1',
        name: '우물고누',
        version: 2,
        rating: Rating(count: 6, minCount: 5, fun: 4.5, function: 4.0, difficulty: 2.0),
      ),
    ]));
    await tester.pumpAndSettle();

    expect(find.textContaining('재미 4.5'), findsOneWidget);
    expect(find.textContaining('6명'), findsOneWidget);
  });

  testWidgets('최소 인원 전에는 점수를 보여주지 않고 몇 명 남았는지 말한다', (tester) async {
    await tester.pumpWidget(_screen(const [
      PublicGame(
        gameId: 'bg_1',
        name: '새 게임',
        version: 1,
        rating: Rating(count: 2, minCount: 5),
      ),
    ]));
    await tester.pumpAndSettle();

    expect(find.textContaining('3명 더 모이면 공개'), findsOneWidget);
    expect(find.textContaining('재미'), findsNothing);
  });

  testWidgets('아무도 안 매긴 게임을 0점으로 그리지 않는다', (tester) async {
    await tester.pumpWidget(_screen(const [PublicGame(gameId: 'bg_1', name: '새 게임', version: 1)]));
    await tester.pumpAndSettle();

    expect(find.textContaining('평가 없음'), findsOneWidget);
    expect(find.textContaining('재미'), findsNothing);
  });

  test('백엔드 목록 행을 읽는다', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1a2b',
      'name': '우물고누',
      'version': 3,
      'published_at': '2026-08-12T00:00:00Z',
      'rating': {'count': 7, 'min_count': 5, 'fun': 4.5, 'function': 3.0, 'difficulty': 2.5},
    });

    expect(game.gameId, 'bg_1a2b');
    expect(game.nameFor('ko'), '우물고누');
    expect(game.version, 3);
    expect(game.publishedAt, DateTime.utc(2026, 8, 12));
    expect(game.rating.count, 7);
    expect(game.rating.fun, 4.5);
    expect(game.rating.isPublic, isTrue);
  });

  test('평가가 없는 행은 0점이 아니라 빈 평가다', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '새 게임',
      'version': 1,
      'rating': {'count': 0, 'min_count': 5, 'fun': null, 'function': null, 'difficulty': null},
    });

    expect(game.rating.isEmpty, isTrue);
    expect(game.rating.isPublic, isFalse);
    expect(game.rating.fun, isNull);
  });

  test('최소 인원 전에는 인원수만 오고 남은 인원을 셀 수 있다', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '새 게임',
      'version': 1,
      'rating': {'count': 2, 'min_count': 5, 'fun': null, 'function': null, 'difficulty': null},
    });

    expect(game.rating.isEmpty, isFalse);
    expect(game.rating.isPublic, isFalse);
    expect(game.rating.remaining, 3);
  });

  test('이름이 비어 있어도 목록에서 사라지지 않는다', () {
    final game = PublicGame.fromJson(const {'game_id': 'bg_1a2b', 'name': '  ', 'version': 1});
    expect(game.nameFor('ko'), 'bg_1a2b');
  });

  test('한 번도 안 매긴 게임은 mine이 null이다 — 0이 아니다', () {
    final mine = MyRating.fromJson(null);
    expect(mine.hasRated, isFalse);
    expect(mine.fun, isNull);
  });

  test('매긴 적 있는 게임은 mine에 세 축 점수가 그대로 온다', () {
    final mine = MyRating.fromJson(const {'fun': 4, 'function': 4, 'difficulty': 3});
    expect(mine.hasRated, isTrue);
    expect(mine.fun, 4);
    expect(mine.function, 4);
    expect(mine.difficulty, 3);
  });

  // 평가 시트를 열 때 쓸 초기값 — mine을 무시하고 계산하면(예: `mine.fun ?? 3` 대신
  // `3`으로 되돌리면) 아래 두 검사가 바로 깨진다. 실제로 되돌려 확인했다.
  test('이미 매긴 축은 그 점수로, 안 매긴 축은 3으로 시트를 연다', () {
    final scores = initialRatingScores(
      const MyRating(fun: 5, function: null, difficulty: 2),
    );
    expect(scores, {'fun': 5, 'function': 3, 'difficulty': 2});
  });

  test('한 번도 안 매긴 게임은 3/3/3으로 시트를 연다', () {
    expect(initialRatingScores(const MyRating()), {'fun': 3, 'function': 3, 'difficulty': 3});
  });

  testWidgets('임베드가 없어도 규칙은 읽을 수 있다', (tester) async {
    // 못 띄우는 것과 무슨 게임인지 못 보는 것은 다른 문제다. 실행 모듈이 없다는
    // 안내는 그대로 두되, 규칙으로 가는 길은 막지 않는다.
    await tester.pumpWidget(_screen(const [
      PublicGame(gameId: 'bg_1', name: '우물고누', version: 1),
    ]));
    await tester.pumpAndSettle();

    expect(find.text('규칙'), findsOneWidget);
    expect(find.text('이 빌드에는 게임 실행 모듈이 없습니다.'), findsOneWidget);
  });

  testWidgets('게임마다 규칙 버튼이 선다', (tester) async {
    await tester.pumpWidget(_screen(const [
      PublicGame(gameId: 'bg_1', name: '우물고누', version: 1),
      PublicGame(gameId: 'bg_2', name: '장기', version: 1),
    ], embedded: true));
    await tester.pumpAndSettle();

    expect(find.text('규칙'), findsNWidgets(2));
    // 임베드가 있으면 안내 문구는 할 말이 없다.
    expect(find.text('이 빌드에는 게임 실행 모듈이 없습니다.'), findsNothing);
  });

  testWidgets('평가는 규칙과 무관하게 남는다', (tester) async {
    // 규칙을 붙이면서 평가를 밀어내지 않았는지 본다 — 둘은 다른 기능이다.
    await tester.pumpWidget(_screen(const [
      PublicGame(gameId: 'bg_1', name: '우물고누', version: 1),
    ], embedded: true));
    await tester.pumpAndSettle();

    expect(find.text('평가'), findsOneWidget);
  });

  // ---------------------------------------------------------------
  // 제목의 언어 — 목록 줄이 앱 언어를 따르는가
  //
  // 실측(2026-08-27, 에뮬레이터): 영어 UI에서 목록이 `틱택토 / v1 · no ratings`로
  // 떴다. 부제는 번역되는데 제목만 한국어였다 — 서버가 작가의 작업실 라벨(번역 없는
  // 단일 문자열)을 내보내고 있었기 때문이다. 계약의 metadata.name은 처음부터
  // 로케일 맵이었다.
  // ---------------------------------------------------------------

  test('요청한 언어의 이름을 고른다', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '틱택토',
      'names': {'ko': '틱택토', 'en': 'Tic-tac-toe'},
      'version': 1,
    });

    expect(game.nameFor('en'), 'Tic-tac-toe');
    expect(game.nameFor('ko'), '틱택토');
  });

  test('없는 언어는 ko로 떨어진다 — 서버 _localized와 같은 순서', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '틱택토',
      'names': {'ko': '틱택토', 'en': 'Tic-tac-toe'},
      'version': 1,
    });

    // 앱은 ja·zh도 지원하지만 예시 정의들은 ko/en만 싣는다.
    expect(game.nameFor('ja'), '틱택토');
  });

  test('ko도 없으면 있는 것 중 하나를 쓴다 — 제목 없는 줄을 그리지 않는다', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': 'workspace',
      'names': {'en': 'Tic-tac-toe'},
      'version': 1,
    });

    expect(game.nameFor('ja'), 'Tic-tac-toe');
  });

  test('맵이 비면 작업실 라벨로 떨어진다 — 옛 형식을 주는 서버', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '틱택토',
      'version': 1,
    });

    expect(game.nameFor('en'), '틱택토');
  });

  test('빈 문자열은 있는 것으로 치지 않는다', () {
    final game = PublicGame.fromJson(const {
      'game_id': 'bg_1',
      'name': '틱택토',
      'names': {'en': '   ', 'ko': '틱택토'},
      'version': 1,
    });

    expect(game.nameFor('en'), '틱택토');
  });

  testWidgets('영어 UI에서 목록 제목이 영어로 뜬다', (tester) async {
    await tester.pumpWidget(_screen(
      const [
        PublicGame(
          gameId: 'bg_1',
          name: '틱택토',
          names: {'ko': '틱택토', 'en': 'Tic-tac-toe'},
          version: 1,
        )
      ],
      locale: const Locale('en'),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Tic-tac-toe'), findsOneWidget);
    expect(find.text('틱택토'), findsNothing);
  });

  testWidgets('한국어 UI에서는 한국어 제목이 뜬다', (tester) async {
    await tester.pumpWidget(_screen(const [
      PublicGame(
        gameId: 'bg_1',
        name: 'workspace label',
        names: {'ko': '틱택토', 'en': 'Tic-tac-toe'},
        version: 1,
      )
    ]));
    await tester.pumpAndSettle();

    expect(find.text('틱택토'), findsOneWidget);
    // 작업실 라벨은 어느 언어에서도 화면에 나오지 않는다.
    expect(find.text('workspace label'), findsNothing);
  });


  // ---------------------------------------------------------------
  // Games 탭의 세 갈래 — 보드게임 · 월드 · VN
  //
  // 한 목록으로 섞지 않는다(Books가 전자책과 웹툰을 가른 것과 같은 이유).
  // 노는 방식이 셋 다 다르고, 사는 곳도 다르다.
  // ---------------------------------------------------------------

  testWidgets('세 갈래가 탭으로 선다', (tester) async {
    await tester.pumpWidget(_screen(const []));
    await tester.pumpAndSettle();

    expect(find.text('보드게임'), findsOneWidget);
    expect(find.text('월드'), findsOneWidget);
    expect(find.text('비주얼 노벨'), findsOneWidget);
  });

  testWidgets('첫 화면은 보드게임이다 — 지금 실제로 놀 수 있는 것', (tester) async {
    await tester.pumpWidget(_screen(const [
      PublicGame(gameId: 'bg_1', name: '틱택토', names: {'ko': '틱택토'}, version: 1),
    ]));
    await tester.pumpAndSettle();

    // 목록이 탭을 누르지 않아도 보인다.
    expect(find.text('틱택토'), findsOneWidget);
  });

  testWidgets('월드 탭은 빈 목록이 아니라 아직 못 본다고 말한다', (tester) async {
    // 빈 목록으로 그리면 "월드가 하나도 없다"로 읽힌다. 사실은 물어볼 곳이 아직 없다.
    await tester.pumpWidget(_screen(const []));
    await tester.pumpAndSettle();

    await tester.tap(find.text('월드'));
    await tester.pumpAndSettle();

    expect(find.text('월드는 아직 둘러볼 수 없습니다.'), findsOneWidget);
    expect(find.text('아직 공개된 게임이 없습니다.'), findsNothing);
  });

  testWidgets('VN 탭이 공개된 작품을 보이고, 어디로 가는지 미리 말한다', (tester) async {
    await tester.pumpWidget(_screen(const [],
        vn: [CommunityWork(contentId: 'c1', title: '달빛 아래')]));
    await tester.pumpAndSettle();

    await tester.tap(find.text('비주얼 노벨'));
    await tester.pumpAndSettle();

    expect(find.text('달빛 아래'), findsOneWidget);
    expect(find.text('플레이'), findsOneWidget);
    // 누르기 전에 다른 앱이 뜬다는 것을 말한다.
    expect(find.text('비주얼 노벨은 Liv-ay 본 앱에서 읽습니다.'), findsOneWidget);
  });

  testWidgets('공개된 VN이 없으면 그렇다고 말한다', (tester) async {
    await tester.pumpWidget(_screen(const []));
    await tester.pumpAndSettle();

    await tester.tap(find.text('비주얼 노벨'));
    await tester.pumpAndSettle();

    expect(find.text('아직 공개된 작품이 없습니다.'), findsOneWidget);
  });

  testWidgets('플레이는 frontend가 정한 딥링크로 나간다', (tester) async {
    // 형식이 바뀌면 frontend가 못 받는다. 무엇을 열려고 했는지 검사가 본다.
    final opened = <Uri>[];
    vnLauncher = (uri) async {
      opened.add(uri);
      return true;
    };
    addTearDown(() => vnLauncher =
        (uri) async => throw UnimplementedError('검사에서 실제로 열지 않는다'));

    await tester.pumpWidget(_screen(const [],
        vn: [CommunityWork(contentId: 'c1', title: '달빛 아래')]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('비주얼 노벨'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('플레이'));
    await tester.pumpAndSettle();

    expect(opened.single.toString(), 'livay://play/c1');
  });

  testWidgets('앱이 없으면 웹 폴백으로 넘어간다 — 실패로 끝내지 않는다', (tester) async {
    // 스킴이 실패하는 것은 앱 미설치이고, 그건 정상 상태다.
    final opened = <Uri>[];
    vnLauncher = (uri) async {
      opened.add(uri);
      return uri.scheme == 'https';
    };
    addTearDown(() => vnLauncher =
        (uri) async => throw UnimplementedError('검사에서 실제로 열지 않는다'));

    // LIVAY_APP_API_URL이 주입되지 않은 검사 빌드에서는 폴백 주소가 없다 —
    // 그때는 스킴 한 번으로 끝나고 사유를 말한다.
    await tester.pumpWidget(_screen(const [],
        vn: [CommunityWork(contentId: 'c1', title: '달빛 아래')]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('비주얼 노벨'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('플레이'));
    await tester.pumpAndSettle();

    expect(opened.first.scheme, 'livay');
    if (appApiBaseUrl.isEmpty) {
      expect(opened.length, 1);
      expect(find.text('링크를 열지 못했습니다.'), findsOneWidget);
    } else {
      expect(opened.last.scheme, 'https');
      expect(opened.last.path, endsWith('/play/c1'));
    }
  });

  testWidgets('탭 이름도 앱 언어를 따른다', (tester) async {
    await tester.pumpWidget(_screen(const [], locale: const Locale('en')));
    await tester.pumpAndSettle();

    expect(find.text('Board games'), findsOneWidget);
    expect(find.text('Worlds'), findsOneWidget);
    expect(find.text('Visual novels'), findsOneWidget);
  });

}

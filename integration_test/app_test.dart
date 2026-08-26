// 실기기/시뮬레이터에서 실제로 돌려 화면을 보는 검증 — docs/local-session-work-order.md
// §1. 위젯 테스트(test/)와 달리 여기서는 아무것도 오버라이드하지 않는다: 실제
// Firebase(liv-ay 프로젝트), 실제 universe-api를 그대로 쓴다.
//
// 실행 전 필요한 것:
//   1. universe-api가 로컬에 떠 있을 것: uvicorn app.entrypoints.universe_api:app --port 8000
//      (liv_ay_backend/docs/DEV_SETUP.md §7-2)
//   2. 아래 이메일/비밀번호로 로그인 가능한 Firebase 계정이 liv-ay 프로젝트에 있을 것.
//
// 실행:
//   flutter test integration_test/app_test.dart -d <device> \
//     --dart-define-from-file=.env
//     (로컬 서버로 돌릴 때만 --dart-define=LIVAY_UNIVERSE_API_URL=http://localhost:8000 으로 덮는다)
//
// 게임 목록 검증은 "공개된 게임이 없다"는 현재 서버 상태를 그대로 확인한다 — 게임을
// 눌러 작가/작품 페이지로 가는 경로는 공개된 게임이 하나도 없어 여기서 확인할 수
// 없다(목록이 비어 있으면 그것도 정상 상태라는 것까지가 이 파일의 범위). Apple
// 로그인은 네이티브 OAuth 팝업이라 여전히 자동화 밖이다 — 이메일 로그인으로 같은
// 인증 경로(Firebase 토큰 발급 → 셸이 그 상태를 읽음)를 대신 검증한다.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:liv_ay_universe/main.dart' as app;

const _testEmail = 'test@test.com';
const _testPassword = 'dkagh23!!';

/// `app.main()`은 Firebase 초기화를 기다린 뒤에야 `runApp`을 부른다 — 그 사이
/// 위젯 트리가 비어 있는 짧은 구간에 pumpAndSettle을 부르면 "더 그릴 게 없다"고
/// 오판하고 즉시 반환된다(Android 콜드 스타트에서 실제로 이렇게 깨졌다: iOS보다
/// 느려서 그 구간이 pumpAndSettle 한 번보다 길었다). finder가 뭔가 찾을 때까지
/// 짧은 간격으로 직접 pump한다.
Future<void> _waitFor(WidgetTester tester, Finder finder,
    {Duration timeout = const Duration(seconds: 30)}) async {
  final end = DateTime.now().add(timeout);
  while (finder.evaluate().isEmpty) {
    if (DateTime.now().isAfter(end)) {
      fail('시간 안에 찾지 못함: $finder');
    }
    await tester.pump(const Duration(milliseconds: 200));
  }
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('앱이 뜨고, 로그인 없이 games 목록을 읽고, 이메일로 로그인·로그아웃한다',
      (tester) async {
    app.main();
    await _waitFor(tester, find.byType(NavigationBar));

    // 1. 5개 탭이 뜬다.
    final navBar = find.byType(NavigationBar);
    expect(find.descendant(of: navBar, matching: find.text('Books')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Reels')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Games')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Community')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Shop')), findsOneWidget);

    // 로그아웃 상태로 시작한다 — 로그인 아이콘이 보인다.
    expect(find.byIcon(Icons.login), findsOneWidget);

    // 2. 로그인하지 않은 채로 games 목록을 연다. "불러오지 못했습니다"가 뜨면 실패.
    await tester.tap(find.descendant(of: navBar, matching: find.text('Games')));
    await tester.pumpAndSettle();
    expect(find.text('목록을 불러오지 못했습니다.'), findsNothing);
    // 지금 서버에 공개된 게임이 없다 — 빈 목록도 정상 상태라는 것을 그대로 확인한다.
    expect(find.text('아직 공개된 게임이 없습니다.'), findsOneWidget);

    // 4. 상단 계정 버튼 → 로그인 화면 → 이메일로 로그인.
    await tester.tap(find.byIcon(Icons.login));
    await tester.pumpAndSettle();
    expect(find.text('로그인'), findsWidgets);

    await tester.tap(find.text('이메일로 로그인'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, '이메일'), _testEmail);
    await tester.enterText(find.widgetWithText(TextField, '비밀번호'), _testPassword);
    await tester.tap(find.text('로그인').last);
    await tester.pumpAndSettle(const Duration(seconds: 3));

    // 로그인 성공 → 시트가 닫히고 셸로 돌아온다. 상단 버튼이 로그아웃으로 바뀐다.
    expect(find.byIcon(Icons.logout), findsOneWidget);
    expect(find.byIcon(Icons.login), findsNothing);

    // 5. 로그아웃 — 확인 대화상자에 계정을 말하고, 누르면 다시 로그인 아이콘으로.
    await tester.tap(find.byIcon(Icons.logout));
    await tester.pumpAndSettle();
    expect(find.textContaining(_testEmail), findsOneWidget);

    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();

    expect(find.text('로그아웃했습니다.'), findsOneWidget);
    expect(find.byIcon(Icons.login), findsOneWidget);
    expect(find.byIcon(Icons.logout), findsNothing);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/home_shell.dart';
import 'package:liv_ay_universe/services/auth.dart';
import 'package:liv_ay_universe/services/ebooks.dart';
import 'package:liv_ay_universe/services/public_games.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app.dart';

void main() {
  // IndexedStack은 탭 다섯 개를 한 번에 만든다 — games·books 탭이 첫 프레임부터
  // 목록을 요청하므로, 오버라이드 없이 띄우면 이 테스트가 네트워크를 건드린다.
  //
  // 로그인 상태도 오버라이드한다. Firebase가 없는 테스트에서 `authUserProvider`는
  // 오류로 끝나고 화면은 그것을 "계정 없음"으로 그리는데, 그러면 이 검사는 오류를
  // 통과로 읽는 셈이 된다 — 로그아웃 상태를 검사하려면 로그아웃 상태를 줘야 한다.
  Widget shell() => ProviderScope(
        overrides: [
          publicGamesProvider.overrideWith((ref) async => const <PublicGame>[]),
          browseEbooksProvider.overrideWith((ref) async => const <Ebook>[]),
          authUserProvider.overrideWith((ref) => Stream.value(null)),
        ],
        child: testApp(HomeShell()),
      );

  testWidgets('5개 섹션 탭이 뜨고 전환된다', (tester) async {
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();

    // IndexedStack이 5개 섹션을 전부 마운트해 두고, 각 섹션 본문도 자기 이름을 헤더로
    // 그리므로(예: BooksScreen "Books") 탭 라벨과 겹친다 — 탭 바 안에서만 찾는다.
    final navBar = find.byType(NavigationBar);
    expect(find.descendant(of: navBar, matching: find.text('Books')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Reels')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Games')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Community')), findsOneWidget);
    expect(find.descendant(of: navBar, matching: find.text('Shop')), findsOneWidget);

    // 기본 탭 = Books. 지금까지는 자리표시자였고, 이제 실제 목록 화면이다.
    expect(find.text('아직 공개된 전자책이 없습니다.'), findsOneWidget);

    // Shop 탭 전환
    await tester.tap(find.descendant(of: navBar, matching: find.text('Shop')));
    await tester.pumpAndSettle();
    expect(find.text('굿즈 판매 · 경매'), findsOneWidget);
  });

  testWidgets('로그아웃 상태에서는 로그인으로 들어가는 자리가 보인다', (tester) async {
    // 로그인한 상태의 반대편(로그아웃 아이콘·확인 대화상자)은 여기서 검사하지 못한다 —
    // `User`를 만들려면 Firebase 목이 필요하고, 그 의존성은 아직 없다.
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.login), findsOneWidget);
    expect(find.byIcon(Icons.logout), findsNothing);
  });

  testWidgets('언어는 로그인하지 않아도 바꿀 수 있다', (tester) async {
    // 둘러보기가 로그인 없이 되므로(결정 33) 언어를 계정 시트에 넣으면 로그인하지
    // 않은 사람은 화면 언어를 못 바꾼다. 위 shell()은 로그아웃 상태를 준다.
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.language));
    await tester.pumpAndSettle();

    // 언어 이름은 그 언어로 적는다 — 지금 화면이 무슨 언어든 자기 것을 찾는다.
    expect(find.text('한국어'), findsOneWidget);
    expect(find.text('English'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/home_shell.dart';
import 'package:liv_ay_universe/services/public_games.dart';

void main() {
  // IndexedStack은 탭 다섯 개를 한 번에 만든다 — games 탭이 첫 프레임부터 목록을
  // 요청하므로, 오버라이드 없이 띄우면 이 테스트가 네트워크를 건드린다.
  Widget shell() => ProviderScope(
        overrides: [publicGamesProvider.overrideWith((ref) async => const <PublicGame>[])],
        child: const MaterialApp(home: HomeShell()),
      );

  testWidgets('5개 섹션 탭이 뜨고 전환된다', (tester) async {
    await tester.pumpWidget(shell());
    await tester.pumpAndSettle();

    expect(find.text('Books'), findsOneWidget);
    expect(find.text('Reels'), findsOneWidget);
    expect(find.text('Games'), findsOneWidget);
    expect(find.text('Community'), findsOneWidget);
    expect(find.text('Shop'), findsOneWidget);

    // 기본 탭 = Books
    expect(find.text('전자책 · 웹툰 · 코믹스'), findsOneWidget);

    // Shop 탭 전환
    await tester.tap(find.text('Shop'));
    await tester.pumpAndSettle();
    expect(find.text('굿즈 판매 · 경매'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/home_shell.dart';

void main() {
  testWidgets('5개 섹션 탭이 뜨고 전환된다', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HomeShell()));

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

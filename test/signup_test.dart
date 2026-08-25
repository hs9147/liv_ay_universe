import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/screens/signup_dialog.dart';

import 'support/app.dart';

/// 가입 입력의 규칙을 지킨다. **frontend와 같은 구성**이라는 확정(총괄 2026-08)은
/// 화면이 같아 보이는 것이 아니라 **같은 것을 거르는 것**이라, 그 경계를 여기서 잡는다.
void main() {
  group('만 14세', () {
    test('생일이 지났으면 만 14세다', () {
      final now = DateTime.now();
      expect(isAtLeast14(DateTime(now.year - 14, now.month, now.day)), isTrue);
    });

    test('생일 하루 전이면 아직 13세다', () {
      // 경계에서 한 살이 갈린다 — 연도만 빼면 생일 전 사람도 통과한다.
      final now = DateTime.now();
      final tomorrow = now.add(const Duration(days: 1));
      expect(
        isAtLeast14(DateTime(now.year - 14, tomorrow.month, tomorrow.day)),
        isFalse,
      );
    });

    test('한참 위는 당연히 통과한다', () {
      expect(isAtLeast14(DateTime(1990, 1, 1)), isTrue);
    });
  });

  test('생년월일은 서버가 받는 YYYY-MM-DD로 나간다', () {
    // 한 자리 월·일이 그대로 나가면 서버가 파싱에서 거절한다.
    expect(formatDate(DateTime(2001, 2, 3)), '2001-02-03');
  });

  group('가입 다이얼로그', () {
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(testApp(Builder(
        builder: (context) => TextButton(
          onPressed: () => showSignupDialog(context, suggested: '나그네'),
          child: const Text('열기'),
        ),
      )));
      await tester.tap(find.text('열기'));
      await tester.pumpAndSettle();
    }

    testWidgets('제안된 이름이 닉네임에 채워져 있다', (tester) async {
      await open(tester);
      expect(find.widgetWithText(TextField, '나그네'), findsOneWidget);
    });

    testWidgets('생년월일 없이는 넘어가지 않는다', (tester) async {
      await open(tester);
      await tester.tap(find.text('가입'));
      await tester.pumpAndSettle();

      // 다이얼로그가 그대로 있고, 이유가 적혀 있다.
      expect(find.text('생년월일을 선택해 주세요.'), findsOneWidget);
      expect(find.text('가입'), findsOneWidget);
    });

    testWidgets('약관·개인정보는 선택 항목이 아니다', (tester) async {
      await open(tester);
      // 알림만 켜고 제출하면 — 필수 둘이 비어 있으므로 막혀야 한다.
      await tester.tap(find.text('알림 수신에 동의합니다 (선택)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('가입'));
      await tester.pumpAndSettle();

      expect(find.text('생년월일을 선택해 주세요.'), findsOneWidget);
    });

    testWidgets('약관을 읽을 자리가 있다 — 동의만 받고 문서를 안 보여주지 않는다', (tester) async {
      await open(tester);
      // 필수 두 항목 각각에 '보기'가 붙는다. 알림에는 없다(문서가 없으므로).
      expect(find.text('보기'), findsNWidgets(2));
    });
  });
}

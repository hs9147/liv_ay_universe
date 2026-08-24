import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/l10n/app_localizations.dart';
import 'package:liv_ay_universe/main.dart';

/// 앱이 지역화 계층을 **실제로 달고 있는가**.
///
/// 검사용 껍데기([testApp])는 계층을 달아 주므로, 앱에서 빠져도 화면 검사는 전부
/// 통과한다. 그리고 빠진 앱은 실패하지 않는다 — `Localizations.localeOf`가 조용히
/// `en_US`를 돌려주고, 한국어 기기까지 영어를 보게 될 뿐이다. 그 조용한 경로를
/// 여기서 막는다.
void main() {
  testWidgets('MaterialApp이 지역화 델리게이트와 지원 언어를 갖는다', (tester) async {
    // 셸을 띄우지 않고 앱이 만드는 MaterialApp만 본다. 통째로 띄우면 홈이
    // 네트워크·타이머를 걸어서, 확인하려는 것과 상관없는 이유로 실패한다.
    late Widget built;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (context, ref, _) {
        built = const UniverseApp().build(context, ref);
        return const SizedBox.shrink();
      }),
    ));

    final app = built as MaterialApp;
    expect(app.localizationsDelegates, contains(AppLocalizations.delegate));
    expect(app.supportedLocales, contains(const Locale('ko')));
    expect(app.supportedLocales, contains(const Locale('en')));
  });

  test('기본 언어는 한국어다 — 맞는 언어가 없으면 여기로 떨어진다', () {
    expect(AppLocalizations.supportedLocales.first, const Locale('ko'));
  });

  test('문구가 없는 언어는 지원 목록에 올리지 않는다', () {
    // 목록에만 올리면 그 언어 사용자는 한국어를 자기 언어인 줄 알고 본다.
    // frontend는 ja·zh도 지원하지만 여기엔 그 문구가 없다(§11).
    expect(AppLocalizations.supportedLocales, hasLength(2));
  });
}

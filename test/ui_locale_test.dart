import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liv_ay_universe/l10n/app_localizations.dart';
import 'package:liv_ay_universe/main.dart';
import 'package:liv_ay_universe/screens/content_notice.dart';
import 'package:liv_ay_universe/services/ai_provenance.dart';
import 'package:liv_ay_universe/services/ui_locale.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// UI 언어 (총괄 확정 2026-08 — 화면 고지는 UI 언어를 따르고, 기기 언어가 그 초기값).
///
/// 두 가지를 갈라서 본다: **초기값이 기기 언어인가**와 **고지가 그 언어를 따라가는가**.
/// 앞이 맞아도 뒤가 안 붙으면 설정만 바뀌고 화면은 그대로다.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(binding.platformDispatcher.clearLocaleTestValue);

  group('초기값은 기기 언어다', () {
    test('지원하는 기기 언어는 그대로 쓴다', () {
      for (final code in ['ko', 'en']) {
        binding.platformDispatcher.localeTestValue = Locale(code);
        expect(deviceLocale(), Locale(code));
      }
    });

    test('지원하지 않는 기기 언어는 한국어로 떨어진다', () {
      // 그대로 두면 화면은 한국어가 나오는데 설정에는 그 언어가 골라진 것처럼 남는다.
      // 일본어는 이제 지원 언어라 예시가 될 수 없다 — 정말 없는 언어를 쓴다.
      binding.platformDispatcher.localeTestValue = const Locale('fr', 'FR');
      expect(deviceLocale(), const Locale('ko'));
    });

    test('일본어 기기는 일본어로 시작한다', () {
      binding.platformDispatcher.localeTestValue = const Locale('ja', 'JP');
      expect(deviceLocale(), const Locale('ja'));
    });

    test('나라 코드는 떼고 언어만 본다', () {
      binding.platformDispatcher.localeTestValue = const Locale('en', 'GB');
      expect(deviceLocale(), const Locale('en'));
    });

    test('provider가 그 값으로 시작한다 — 고정 기본값이 아니다', () {
      binding.platformDispatcher.localeTestValue = const Locale('en');

      final container = ProviderContainer();
      addTearDown(container.dispose);

      expect(container.read(uiLocaleProvider), const Locale('en'));
    });

    test('고른 적이 있으면 그 선택이 기기 설정을 이긴다', () async {
      SharedPreferences.setMockInitialValues({'ui_locale': 'en'});
      binding.platformDispatcher.localeTestValue = const Locale('ko');

      final container = ProviderContainer();
      addTearDown(container.dispose);
      container.read(uiLocaleProvider);
      await Future<void>.delayed(Duration.zero);

      expect(container.read(uiLocaleProvider), const Locale('en'));
    });

    test('고른 값은 저장된다 — 다음에 켤 때도 남아 있어야 한다', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(uiLocaleProvider.notifier).setLocale(const Locale('en'));

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('ui_locale'), 'en');
    });
  });

  group('앱이 그 언어로 그린다', () {
    testWidgets('MaterialApp의 locale이 UI 언어다', (tester) async {
      binding.platformDispatcher.localeTestValue = const Locale('en');

      late Widget built;
      await tester.pumpWidget(ProviderScope(
        child: Consumer(builder: (context, ref, _) {
          built = const UniverseApp().build(context, ref);
          return const SizedBox.shrink();
        }),
      ));

      expect((built as MaterialApp).locale, const Locale('en'));
    });
  });

  group('고지가 UI 언어를 따른다', () {
    testWidgets('언어를 바꾸면 고지 문장이 따라 바뀐다', (tester) async {
      // 초기값·저장까지 맞아도 고지가 안 따라오면 설정만 바뀌고 화면은 그대로다.
      binding.platformDispatcher.localeTestValue = const Locale('ko');
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: Consumer(
          builder: (context, ref, _) => MaterialApp(
            locale: ref.watch(uiLocaleProvider),
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const Scaffold(
              body: ContentNotice(provenance: AiProvenance(images: true)),
            ),
          ),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('AI로 생성한 이미지'), findsOneWidget);

      await container.read(uiLocaleProvider.notifier).setLocale(const Locale('en'));
      await tester.pumpAndSettle();

      expect(find.textContaining('AI-generated images'), findsOneWidget);
      expect(find.textContaining('AI로 생성한 이미지'), findsNothing);
    });
  });
}

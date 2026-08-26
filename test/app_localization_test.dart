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
  test('치환 자리는 이 저장소 규약(`{이름}`)을 따른다', () {
    // `{{이름}}`으로 쓰면 `_f`가 안쪽만 바꿔서 화면에 `{2} players`가 뜬다.
    // 문구가 그대로 나오므로 화면 검사도 통과하고, 사람이 눈으로 볼 때까지 남는다.
    final offenders = <String>[];
    AppLocalizations.table.forEach((lang, entries) {
      entries.forEach((key, value) {
        if (value.contains('{{')) offenders.add('$lang/$key: $value');
      });
    });
    expect(offenders, isEmpty, reason: '중괄호가 겹쳤습니다:\n${offenders.join("\n")}');
  });

  test('치환 자리를 쓰는 문구는 네 언어가 같은 이름을 쓴다', () {
    // 한 언어만 `{count}`를 빠뜨리면 그 언어에서만 숫자가 사라진다.
    final ko = AppLocalizations.table['ko']!;
    final placeholders = RegExp(r'\{(\w+)\}');
    for (final entry in ko.entries) {
      final names = placeholders.allMatches(entry.value).map((m) => m.group(1)).toSet();
      if (names.isEmpty) continue;
      for (final lang in ['en', 'ja', 'zh']) {
        final other = AppLocalizations.table[lang]?[entry.key];
        if (other == null) continue;
        final otherNames =
            placeholders.allMatches(other).map((m) => m.group(1)).toSet();
        expect(otherNames, names, reason: '$lang/${entry.key}');
      }
    }
  });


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

  test('frontend와 같은 네 언어를 지원한다', () {
    // 하나라도 빠지면 그 언어 기기에서 **두 앱이 서로 다른 언어로 뜬다** —
    // 같은 사용자, 같은 기기, 같은 플랫폼인데.
    expect(AppLocalizations.supportedLocales,
        const [Locale('ko'), Locale('en'), Locale('ja'), Locale('zh')]);
  });

  test('네 언어가 같은 키를 다 갖는다', () {
    // 키 하나를 한국어에만 넣으면 나머지 언어는 `_t`가 **조용히 한국어로 떨군다**.
    // 화면은 멀쩡히 그려지고, 그 언어 사용자만 한국어 문장을 보게 된다.
    final ko = AppLocalizations.table['ko']!.keys.toSet();
    for (final code in ['en', 'ja', 'zh']) {
      final theirs = AppLocalizations.table[code]!.keys.toSet();
      expect(theirs, ko, reason: '$code에 없는 키: ${ko.difference(theirs)}');
    }
  });

  test('게임 화면은 UI 언어를 따른다 — 한국어가 박혀 있지 않다', () {
    // 실측에서 앱은 영어인데 게임 화면만 한국어였다: 앱바는 `틱택토`, 본문은
    // `Tic-tac-toe`, 실패는 `게임을 열지 못했습니다.`. 문구를 만든 자리(서비스·
    // 네이티브)가 언어를 정하고 있었기 때문이다.
    const keys = ['gameOpening', 'gameRunning', 'gameOpenFailed', 'gameHostMissing', 'gameSignInToPlay'];
    for (final code in AppLocalizations.supportedLocales.map((l) => l.languageCode)) {
      for (final key in keys) {
        final text = AppLocalizations.table[code]![key];
        expect(text, isNotNull, reason: '$code에 $key가 없다');
        if (code != 'ko') {
          expect(RegExp('[가-힣]').hasMatch(text!), isFalse,
              reason: '$code의 $key가 한국어다: $text');
        }
      }
    }
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../l10n/app_localizations.dart';

const _kLocaleKey = 'ui_locale';

/// UI 언어 (총괄 확정 2026-08 — 화면 고지는 UI 언어를 따르고, **기기 언어가 그
/// 초기값**이다).
///
/// frontend의 `providers/locale_provider.dart`와 같은 규칙이다. 고른 적이 없으면
/// 기기 언어로 시작하고, 한 번 고르면 그 선택이 기기 설정을 이긴다.
final uiLocaleProvider =
    NotifierProvider<UiLocaleNotifier, Locale>(UiLocaleNotifier.new);

class UiLocaleNotifier extends Notifier<Locale> {
  @override
  Locale build() {
    _load();
    return deviceLocale();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final code = prefs.getString(_kLocaleKey);
    if (code != null) state = Locale(code);
  }

  Future<void> setLocale(Locale locale) async {
    state = locale;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kLocaleKey, locale.languageCode);
  }
}

/// 기기 언어 — UI 언어의 **초기값**.
///
/// 지원하지 않는 언어면 한국어로 떨어진다. 지원 목록에 없는 언어를 그대로 두면
/// 화면은 한국어가 나오는데 설정에는 그 언어가 골라진 것처럼 남아 **설정과 보이는
/// 것이 어긋난다.**
Locale deviceLocale() {
  // `PlatformDispatcher.instance`가 아니라 바인딩을 거친다 — 앞의 것은 검사 더블을
  // 지나치므로 언어별 검사를 아예 쓸 수 없다.
  final code = WidgetsBinding.instance.platformDispatcher.locale.languageCode;
  final supported =
      AppLocalizations.supportedLocales.any((l) => l.languageCode == code);
  return supported ? Locale(code) : const Locale('ko');
}

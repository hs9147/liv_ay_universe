import 'package:flutter/foundation.dart' show SynchronousFuture;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

/// universe의 지역화 계층 (총괄 확정 2026-08 — 다국어 지원 대비).
///
/// **frontend와 같은 모양이다**(`liv_ay_frontend/lib/l10n/app_localizations.dart`).
/// 두 앱을 오가는 사람이 두 가지 방식을 배우지 않도록 맞췄다. 지원 언어는 지금
/// ko·en 둘뿐이다 — frontend는 ja·zh도 지원하지만 여기엔 그 문구가 없고, 없는
/// 언어를 목록에만 올리면 그 언어 사용자는 빈 화면 대신 **한국어를 영어인 줄 알고**
/// 보게 된다.
///
/// **아직 이 계층에 들어온 것은 콘텐츠 고지뿐이다.** 나머지 화면 문자열은 한국어로
/// 박혀 있다 — 옮기려면 영어 문안이 있어야 하고 그건 확정된 것이 없다. 계층은
/// 여기 있으니 문안이 오는 대로 키를 늘리면 된다.
class AppLocalizations {
  AppLocalizations(this.locale);

  final Locale locale;

  static AppLocalizations of(BuildContext context) =>
      Localizations.of<AppLocalizations>(context, AppLocalizations)!;

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates = [
    _AppLocalizationsDelegate(),
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ];

  /// 첫 번째가 기본값이다 — 맞는 언어가 없으면 Flutter가 이걸 고른다.
  static const List<Locale> supportedLocales = [Locale('ko'), Locale('en')];

  String _t(String key) =>
      _l[locale.languageCode]?[key] ?? _l['ko']![key] ?? key;

  // ── 콘텐츠 고지 (§11 — 허구 및 AI 생성 표기) ────────────────────────────
  //
  // 어느 문장을 낼지는 [ContentNotice]가 정한다. 여기는 문구만 갖는다 — 두 언어가
  // 같은 것을 말해야 하므로 나란히 둔다.

  /// AI 근거가 없는 작품 — 허구 고지만.
  String get contentNoticeFiction => _t('contentNoticeFiction');

  /// 이미지가 AI 산출물인 작품.
  String get contentNoticeFictionWithAiImages =>
      _t('contentNoticeFictionWithAiImages');

  /// 목록 한 줄에 얹는 짧은 표시 — 허구는 넣지 않는다.
  String get contentNoticeAiImagesShort => _t('contentNoticeAiImagesShort');
}

const Map<String, Map<String, String>> _l = {
  'ko': {
    'contentNoticeFiction': '허구의 창작물입니다.',
    'contentNoticeFictionWithAiImages':
        '허구의 창작물이며, AI로 생성한 이미지가 포함되어 있습니다.',
    'contentNoticeAiImagesShort': 'AI 생성 이미지 포함',
  },
  'en': {
    'contentNoticeFiction': 'This is a work of fiction.',
    'contentNoticeFictionWithAiImages':
        'This is a work of fiction and includes AI-generated images.',
    'contentNoticeAiImagesShort': 'Includes AI-generated images',
  },
};

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  bool isSupported(Locale locale) => _l.containsKey(locale.languageCode);

  @override
  Future<AppLocalizations> load(Locale locale) =>
      SynchronousFuture(AppLocalizations(locale));

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

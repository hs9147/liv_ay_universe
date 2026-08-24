import 'package:flutter/material.dart';
import 'package:liv_ay_universe/l10n/app_localizations.dart';

/// 검사용 앱 껍데기 — **실제 앱과 같은 지역화 설정을 준다**.
///
/// `MaterialApp`을 맨몸으로 띄우면 지원 언어 목록이 없어 Flutter가 en_US로 정하고,
/// 그러면 한국어 문구를 확인하는 검사가 영어를 보게 된다. 앱은 `UniverseApp`에서
/// 계층을 달고 있으므로 검사도 같은 것을 달아야 같은 것을 본다.
///
/// [locale]을 주면 그 언어로 그린다 — 언어별 문구 검사에 쓴다.
Widget testApp(Widget home, {Locale locale = const Locale('ko')}) => MaterialApp(
      locale: locale,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: home,
    );

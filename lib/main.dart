import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firebase_options.dart';
import 'l10n/app_localizations.dart';
import 'screens/home_shell.dart';
import 'services/ui_locale.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase — frontend와 동일 프로젝트·계정 체계.
  var firebaseReady = false;
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
    firebaseReady = true;
  } catch (e) {
    // 미구성 환경(로컬 스캐폴드)에서도 셸은 뜨게 한다 — 인증 필요 기능은 각 화면이 가드.
    debugPrint('Firebase init skipped: $e');
  }

  // 크래시 수집 — Firebase가 실제로 뜬 모바일에서만. 웹은 Crashlytics 미지원이고,
  // 미구성 로컬에서는 걸어봐야 보낼 곳이 없다.
  if (firebaseReady && !kIsWeb) {
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
  }

  runApp(const ProviderScope(child: UniverseApp()));
}

class UniverseApp extends ConsumerWidget {
  const UniverseApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'Liv-ay Universe',
      // 화면 고지가 이 언어를 따른다. 기기 언어로 시작하고, 고른 적이 있으면 그것.
      locale: ref.watch(uiLocaleProvider),
      // 지역화 계층 — 이걸 달지 않으면 `Localizations.localeOf`가 모두에게
      // 기본값 en_US를 돌려준다. 한국어 기기까지 영어를 보게 되는 자리다.
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark,
        ),
        useMaterial3: true,
      ),
      home: const HomeShell(),
    );
  }
}

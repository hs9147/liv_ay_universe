import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'screens/home_shell.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Firebase — frontend와 동일 프로젝트·계정 체계.
  // 배포 전 `flutterfire configure` 실행 후 firebase_options.dart의
  // DefaultFirebaseOptions.currentPlatform을 options로 지정한다 (frontend 패턴).
  var firebaseReady = false;
  try {
    await Firebase.initializeApp();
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

class UniverseApp extends StatelessWidget {
  const UniverseApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Liv-ay Universe',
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

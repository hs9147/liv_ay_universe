# liv_ay_universe

**Liv-ay Universe** — OSMU 소비 플랫폼 **네이티브 앱** (Flutter). frontend(VN 앱)와 별개의 신규 앱이다 (총괄 확정 2026-07, decisions 21·25).

## 섹션 (5)

| 섹션 | 내용 | Phase |
|------|------|-------|
| **books** | 전자책 · 웹툰 · 코믹스 | 1 (전자책) · 2 (웹툰/코믹스) |
| **reels** | 애니화 · 실사화 | 4 |
| **games** | 게임 (**VN 제외** — VN은 frontend) | 3 |
| **community** | 작가 페이지 · 작품 페이지 | 상시 |
| **shop** | 굿즈 판매 · 경매 | 2 |

## 아키텍처 확정 사항

- **네이티브 앱 (Flutter)** — 웹-주력 배제. frontend와 Auth·지갑·API·디자인 **공유 패키지 추출 예정**(그 전까지 동일 의존성 버전 정합 유지). (decisions 25)
- **games = Unity as a Library 네이티브 임베드** — unity native 앱과 성능 차이 없어야 함. WebGL 배제(WebGL은 Studio 저작 테스트 전용). (decisions 26)
- **데이터 접근 = backend 경유 전용** — Supabase 직접 접근 금지(G6 모니터링). `lib/services/api_client.dart`. (decisions 15-4)
- 경제: 게임 수수료 30%(결정 23) · 굿즈 10%+POD+예치금(결정 24). 팬 2차 창작은 books/reels 한정(결정 22).

## 구조

```
lib/
  main.dart              # Firebase 초기화 + ProviderScope (frontend 패턴)
  screens/
    home_shell.dart      # 5-섹션 하단 탭 셸
    section_screens.dart # 섹션 플레이스홀더 (Phase 라벨)
  services/
    api_client.dart      # dio + Firebase ID 토큰 — backend 경유 전용 (아직 화면에서 미사용)
test/
  home_shell_test.dart   # 섹션 탭 위젯 테스트
```

## 개발 시작

```bash
flutter create .               # ① 플랫폼 폴더 생성 — 저장소에 android/ios/web이 없어 지금은 빌드 대상이 없다
flutter pub get                # ② firebase_crashlytics 포함 의존성 해석 (버전 미검증 — 아래 주의)
flutterfire configure          # ③ firebase_options.dart 생성 (frontend와 동일 Firebase 프로젝트)
# 이후 main.dart의 Firebase.initializeApp에 DefaultFirebaseOptions.currentPlatform 지정
flutter test
flutter run
```

> ⚠️ 본 스캐폴드는 Flutter 툴체인이 없는 환경에서 작성됨 — `flutter analyze/test` 미검증. 첫 로컬 체크아웃에서 위 명령으로 검증할 것.
>
> **①이 없으면 `flutter run`이 불가능하다** — 현재 저장소에는 `lib/`·`test/`·`pubspec.yaml`만 있고 플랫폼 폴더가 없다.
> **②의 `firebase_crashlytics: 5.2.3`은 pub.dev 제약 확인 후 고정한 값**(이 버전의 firebase_core 제약 = `^4.10.0`, frontend가 잠근 core와 일치). 다만 `pub get` 자체는 이 환경에서 실행하지 못했다.
> `flutter create .`가 기존 파일을 덮지 않도록 실행 후 `git status`로 확인하고, `lib/main.dart`가 바뀌었으면 되돌릴 것.

## 미결 (착수 게이트)

- **D-f** books/reels 발행 경로(서버 렌더 vs 업로드+검증) — Phase 2 전
- **D-g** 팬 2차 창작 권리(법무) — Phase 2 전 · **D-h** 예치금 지갑 · **D-i** 경매 상세
- 공유 패키지 추출 범위(frontend ↔ universe) — books 실장 착수 시

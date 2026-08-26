# liv_ay_universe

**Liv-ay Universe** — OSMU 소비 플랫폼 **네이티브 앱** (Flutter). frontend(VN 앱)와 별개의 신규 앱이다 (총괄 확정 2026-07, decisions 21·25).

## 섹션 (5)

| 섹션 | 내용 | Phase |
|------|------|-------|
| **books** | 전자책 · 웹툰 · 코믹스 | **실장** (전자책·웹툰) |
| **reels** | 애니화 · 실사화 | **실장** (목록·재생) |
| **games** | 보드게임 · 월드 · VN 세 갈래 | **보드게임 실장** (목록·규칙·실행) · VN은 딥링크로 frontend · 월드는 별도 앱 |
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
    books_screen.dart    # 전자책·웹툰 두 서가
    reels_screen.dart    # 쇼츠 목록·재생
    section_screens.dart # 남은 자리표시자 (shop)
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
flutter run --dart-define-from-file=.env
```

### 서버 주소는 `.env`가 준다

`lib/services/public_games.dart`·`vn_link.dart`가 읽는 값은 **컴파일 시점에** 박히는
`String.fromEnvironment`다. 빼고 빌드하면 앱은 뜨지만 목록이 "불러오지 못했습니다"가
되고 VN 플레이가 막다른 길이 된다 — 실행 중에 고칠 방법이 없다.

`.env`는 공개 Cloud Run 주소뿐이라 **커밋한다**(frontend `.env`와 같은 관례).
`run`·`build`·`test` 어디서든 `--dart-define-from-file=.env`를 붙인다:

```bash
flutter run   --dart-define-from-file=.env
flutter build apk --debug --dart-define-from-file=.env
```

> **①·③은 이미 끝났다** — `android/`·`ios/`와 `firebase_options.dart`가 저장소에 있다(2026-08 로컬 세션).
> 지금 `flutter create .`를 다시 돌리면 기존 파일을 덮어쓸 수 있으니 **돌리지 말 것.**
> 새 체크아웃에서는 `flutter pub get` → `flutter test`부터 하면 된다.

## 미결 (착수 게이트)

- **D-g** 팬 2차 창작 권리(법무) — Phase 2 전 · **D-h** 예치금 지갑 · **D-i** 경매 상세
- 공유 패키지 추출 범위(frontend ↔ universe) — **지금이 그 시점이다.** books가 실장됐고,
  두 앱의 `api_client.dart`가 서로 다르게 자라고 있다(frontend에 media 라우팅·
  Idempotency 처리가 들어갔고 여기엔 없다). 미룰수록 격차가 벌어진다.
- **게임 실행** — Unity as a Library 임베드(결정 26). Unity 빌드 산출물이 필요하다.

### 해소된 것

- **D-f** books/reels 발행 경로 — **해소**(총괄 2026-08). 컴퓨팅은 클라이언트에서 한다:
  브라우저가 웹툰 페이지·쇼츠 영상을 구워 서명 URL로 올리고, 서버는 받은 것을 검증한다
  (`upload_grant_service`). universe 쪽 읽기 경로도 붙었다 — `/comics`·`/reels`.
- **community 탭 랜딩 목록** — 해소. `/community/works`와 `community_landing_screen.dart`.

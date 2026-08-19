# local-session-work-order.md 실행 결과

> `docs/local-session-work-order.md`의 지시를 이 세션(Flutter 툴체인·Firebase 콘솔·iOS
> 시뮬레이터·Android 에뮬레이터가 있는 로컬 머신)에서 실행한 결과. "무엇을 돌렸고 무엇이
> 나왔는지"를 남긴다 — 못 한 것은 못 했다고 적는다.

기준 커밋: universe `main` = `53ddaf8`. 작업 브랜치 `claude/liv-ay-platform-spec-qninux`.

---

## 1. 플랫폼 프로젝트와 Firebase 구성

**한 것:**

- `flutter create . --platforms=android,ios`로 `android/`·`ios/` 생성. 패키지명/번들ID는
  `com.chofam.livay.universe` (frontend의 `com.chofam.livay`에 `.universe`를 붙인 계열).
- `flutterfire configure`로 `liv-ay` Firebase 프로젝트(frontend와 동일 프로젝트)에 새
  Android/iOS 앱을 등록하고 `lib/firebase_options.dart` 생성. `main.dart`가
  `DefaultFirebaseOptions.currentPlatform`을 쓰도록 연결.
- Android SHA-1(디버그 키스토어) 등록 완료 — Firebase Management API로
  `projects/liv-ay/androidApps/.../sha`에 직접 등록.
- 서버 주소는 `--dart-define=LIVAY_UNIVERSE_API_URL`로 주입. 로컬 검증엔 로컬
  universe-api(`uvicorn app.entrypoints.universe_api:app --port 8000`)를 그대로 씀 —
  iOS 시뮬레이터는 `http://localhost:8000`, Android 에뮬레이터는 `http://10.0.2.2:8000`
  (에뮬레이터가 보는 호스트 머신 주소).

**실행 중 걸린 것 — 전부 의존성 버전 문제였다, 코드가 아니라:**

| 문제 | 원인 | 조치 |
|---|---|---|
| iOS SPM resolve 실패 | `firebase_core 4.12.0`이 firebase-ios-sdk 12.15.0, `firebase_auth 6.5.2`가 12.14.0을 요구 | `firebase_core`를 frontend가 실제로 쓰는 `4.10.0`에 고정 |
| iOS 빌드 실패(Target Integrity) | 기본 iOS 배포 타겟 13.0 vs firebase 패키지들이 요구하는 15.0+ | `IPHONEOS_DEPLOYMENT_TARGET`을 frontend와 같은 `15.6`으로 |
| `Firebase.initializeApp`이 RangeError로 스킵 | `firebase_core_platform_interface 7.1.0`이 `CoreFirebaseOptions`에 필드를 추가했는데, `firebase_core 4.10.0`에 내장된 iOS 네이티브 코드는 옛 스키마(필드 하나 적게)로 생성돼 있었음 | `dependency_overrides`로 `firebase_core_platform_interface`를 `7.0.1`에 고정 |

세 건 다 `pubspec.yaml`에 이유를 주석으로 남겼다.

**6단계 검증:**

1. **앱이 뜨고 5개 탭이 전환된다** — ✅ iOS/Android 둘 다 확인.
   `docs/verification-screenshots/ios-books-tab.png`,
   `docs/verification-screenshots/android-books-tab.png`.
2. **로그인하지 않은 채로 games 목록이 뜬다** — ✅ "불러오지 못했습니다"는 안 뜬다.
   다만 지금 `liv-ay` 서버에 공개된 게임이 0개라 "아직 공개된 게임이 없습니다"(빈 목록도
   정상 상태)까지만 실기기로 확인했다 — 실제 행이 있는 목록 렌더링은 위젯 테스트
   (`test/games_screen_test.dart`)로만 커버된다.
3. **게임을 눌러 작가 페이지 → 작품 페이지** — ❌ **미검증.** 공개된 게임이 하나도 없어
   누를 대상 자체가 없다. 프로덕션 Firestore에 테스트용 게임 데이터를 만드는 것은
   부작용이 커서(발행·공개 전환에 studio-api·Pro 게이트가 걸림) 하지 않았다.
4. **평가를 누르면 로그인 화면이 뜨고, 로그인 뒤 평가 시트로 이어진다** — 로그인까지는
   ✅(아래 참조). 평가 시트 진입은 3번과 같은 이유로 미검증.
5. **상단 계정 버튼이 로그아웃으로 바뀌고, 눌러 로그아웃하면 다시 로그인으로** — ✅.
6. **Apple 로그인** — ❌ 네이티브 OAuth 팝업이라 자동화 밖. 대신 이메일/비밀번호
   로그인(순수 Flutter 위젯이라 자동화 가능, Firebase 콘솔에 이미 활성화돼 있었다)으로
   **같은 인증 경로**(Firebase 토큰 발급 → `authUserProvider`가 그 상태를 읽어 셸이
   반응)를 검증했다 — Apple/Google 자체의 OAuth 성공 여부는 여전히 미검증.

**자동화:** `integration_test/app_test.dart` — 실제 Firebase(`liv-ay`)·실제 로컬
universe-api에 대해 앱 기동 → 5탭 확인 → 비로그인 games 목록(빈 상태) → 이메일 로그인 →
로그아웃까지 한 번에 돈다. iOS 시뮬레이터·Android 에뮬레이터 둘 다 `All tests passed!`.

Android 에뮬레이터는 이 머신의 메모리 경합(다른 무거운 프로세스들과 동시 실행)으로 두 번
죽었다 — 재부팅 후 통과했다. 일회성 환경 문제로 보고 코드 쪽 조치는 하지 않았다.

---

## 2. 내가 매긴 평가를 보여주고 고치게 한다

**한 것** (`lib/services/public_games.dart`, `lib/screens/games_screen.dart`):

- `MyRating`(서버 `mine` 필드 그대로 — 매긴 적 없으면 세 축 다 `null`, 0이 아니다),
  `fetchMyRating`(`GET /api/v1/boardgames/{id}/rating`), `initialRatingScores`(매긴 축은
  그 점수, 안 매긴 축은 3) 추가.
- `_rate()`가 로그인 확인 다음, 평가 시트를 열기 전에 `fetchMyRating`을 부른다. 실패하면
  (네트워크 등) 첫 평가로 취급하고 그대로 진행한다 — 이유는 제출 시점에 다시 온다.
- 이미 매긴 경우 시트에 "이미 매긴 평가입니다 — 다시 보내면 값이 바뀝니다."를 보인다
  (work order가 요구한 "문구 하나"). 목록 줄(`_ratingLine`)은 건드리지 않았다 — 최소
  인원 미만 게임이 "N명 더 모이면 공개"를 계속 말하는 것은 그래서 그대로다.

**서버 계약 확인** (코드 읽기로, `liv_ay_backend`):

- `GET /api/v1/boardgames/{game_id}/rating` — universe-api 마운트, 인증 필수(라우트
  게이팅 테스트로 못박혀 있음).
- `mine`은 매긴 적 없으면 정말 `null`, 있으면 `{fun, function, difficulty}`.
- `aggregate`와 목록 API의 `rating`은 **같은 함수**(`aggregate_of`)를 쓴다 — 완전히 같은
  스키마.
- 비공개/미발행 게임은 404(`STUDIO_BOARDGAME_NOT_PUBLISHED`) — 존재 여부 자체를 노출하지
  않는다.
- 전부 `tests/test_boardgame_rating.py`·`tests/routes/test_universe_surface_auth.py`에
  테스트로 있다.

**검증:**

1. 로그인 → 4/4/3 제출 → 다시 열면 4/4/3 — **미검증.** 3번과 같은 이유(공개 게임 없음).
2. 안 매긴 게임은 3/3/3으로 열린다 — ✅ 단위 테스트로.
3. 최소 인원 미만 게임의 "N명 더 모이면 공개" 문구가 그대로다 — ✅ `_ratingLine`을
   건드리지 않았으므로 기존 위젯 테스트가 그대로 보장.
4. `flutter test` 전체 통과 + 부정 대조 — ✅. `test/games_screen_test.dart`에 4개 추가
   (`MyRating.fromJson` null/값 파싱, `initialRatingScores` 매핑 2건). 부정 대조는 실제로
   `initialRatingScores`를 `mine`을 무시하고 3/3/3만 반환하도록 되돌려 해당 테스트가
   깨지는 것을 확인한 뒤 원복했다(코드에는 남기지 않음, 방법은 이 파일과 테스트 파일
   주석에 남겼다).

`flutter test`: **27 passed, 0 failed** (기존 23 + 이번에 추가한 4).

---

## 결론

1번 항목은 "돌아가는 것을 눈으로 보는" 목표를 iOS·Android 둘 다에서 실제로 달성했다 —
남은 미검증은 전부 **공개된 게임이 서버에 하나도 없다는 데이터 문제**이지 코드나 설정
문제가 아니다. 2번 항목은 코드·서버 계약·단위 테스트까지 다 됐고, 실기기에서 값이
채워지는 것 자체만 같은 이유로 못 봤다.

다음 세션이 게임 하나를 studio-api로 발행·공개 전환해 두면(Pro 게이트 필요, §7-3 참고)
3·4번과 2-1번을 마저 실기기로 볼 수 있다.

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'api_client.dart';

/// app-api 클라이언트 — universe-api와 **다른 배포 단위**다 (결정 31).
///
/// 발행물 열람·평가는 universe-api가 받지만, **계정과 지갑은 app-api에 남는다.**
/// 지갑에 네트워크 경계를 넣지 않기로 한 결정이고, 가입(`/auth/register`)도 그쪽에
/// 있다 — app_api.py에만 마운트돼 있어 universe-api로는 부를 수 없다.
///
/// `public_games.dart`가 "부르는 곳이 생기기 전에 미리 만들지 않는다"며 미뤄 둔
/// 두 번째 provider가 이것이다. 가입이 그 첫 호출자다.
const appApiBaseUrl = String.fromEnvironment('LIVAY_APP_API_URL');

final appApiProvider = Provider<ApiClient>((ref) => ApiClient(baseUrl: appApiBaseUrl));

/// `--dart-define`을 빼고 빌드하면 baseUrl이 빈 문자열이라 요청이 상대 경로로 나가고,
/// 화면에는 그냥 "가입하지 못했습니다"만 남는다. 빠진 것이 설정이라는 것을 알 수 있게
/// 여기서 갈라 둔다 — `game_host`가 `LIVAY_UNIVERSE_API_URL`에 대해 하는 것과 같다.
class AppApiNotConfigured implements Exception {
  const AppApiNotConfigured();

  @override
  String toString() => 'AppApiNotConfigured: LIVAY_APP_API_URL이 비어 있습니다.';
}

/// 신규 가입 — frontend와 **같은 구성**이다 (총괄 확정 2026-08).
///
/// 반쪽만 옮기면 약관 동의 기준이 앱마다 달라진다. 그래서 닉네임·생년월일까지
/// 같은 필드로 보내고, 판정(중복·연령·차단)은 서버가 한다.
///
/// **재로그인에도 부른다.** `/auth/register`는 멱등이라 이미 있는 계정이면 그대로
/// 통과하고, 그 대신 device_id·device_locale이 최신으로 갱신된다 — frontend가 같은
/// 이유로 재로그인 경로에서도 부른다.
Future<Map<String, dynamic>> registerUser(
  ApiClient client,
  String nickname, {
  String? deviceLocale,
  String? birthDate,
}) async {
  if (appApiBaseUrl.isEmpty) throw const AppApiNotConfigured();
  return client.postJson('/api/v1/auth/register', {
      'nickname': nickname,
      'device_id': await safeDeviceId(),
      if (deviceLocale != null) 'device_locale': deviceLocale,
    if (birthDate != null) 'birth_date': birthDate,
  });
}

/// 알림 수신 동의. 가입 다이얼로그의 선택 항목이라 실패해도 가입을 되돌리지 않는다.
Future<void> patchNotifications(ApiClient client, bool enabled) =>
    client.patchJson('/api/v1/auth/notifications', {'enabled': enabled});

/// 기기 식별자. **못 읽어도 가입을 막지 않는다** — 서버가 받는 것은 문자열이고,
/// 여기서 실패하면 계정을 못 만드는 쪽이 더 나쁘다. frontend와 같은 값을 쓴다.
Future<String> safeDeviceId() async {
  if (kIsWeb) return 'web_device';
  try {
    final info = DeviceInfoPlugin();
    if (defaultTargetPlatform == TargetPlatform.android) {
      return (await info.androidInfo).id;
    }
    if (defaultTargetPlatform == TargetPlatform.iOS) {
      return (await info.iosInfo).identifierForVendor ?? 'unknown_device';
    }
  } catch (_) {}
  return 'unknown_device';
}

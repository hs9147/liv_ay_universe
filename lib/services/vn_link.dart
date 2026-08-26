/// VN을 연다 — **여는 것은 frontend 앱이다** (결정 21: "VN은 frontend").
///
/// universe에 VN 런타임을 두지 않는 이유는 정책이 아니라 물리다. Unity는 네이티브
/// 라이브러리(.aar + libunity.so)로 출하되어 호스트 앱이 링크할 수 있지만, Flutter
/// 앱에는 그 형태가 없다 — frontend와 universe는 각자 완결된 Dart AOT 바이너리이고,
/// 한쪽이 다른 쪽을 품는 경로가 존재하지 않는다(`FlutterEngineGroup`은 **같은**
/// libapp.so의 다른 entrypoint를 띄우는 것이지 남의 앱 바이너리가 아니다).
/// 남는 길은 코드를 합치는 것뿐이고, 그건 다른 크기의 결정이다.
///
/// **여기서 새 규칙을 만들지 않는다.** 링크 형식은 frontend가 이미 정해 뒀고
/// (`lib/services/deep_link_service.dart`), 서버도 이미 그 형식을 받는다:
///
///   `livay://play/<contentId>`      앱이 깔려 있으면 그 작품으로 바로 들어간다
///   `<app-api>/play/<contentId>`    앱이 없으면 백엔드 리다이렉트 페이지가 받는다
///                                   (`domains/content/routes/deeplink.py`, 실측 200)
///
/// 규칙을 여기에 한 벌 더 쓰면 한쪽만 고쳐진다(결정 32).
library;

import 'package:flutter/foundation.dart';
import 'package:url_launcher/url_launcher.dart';

/// app-api(①) 루트. **universe-api가 아니다** — 딥링크 리다이렉트 페이지는 VN을
/// 소유한 app-api가 서빙한다. 빌드 시 주입한다:
///   flutter run --dart-define=LIVAY_APP_API_URL=https://<app-api 호스트>
///
/// 비어 있으면 스킴만 시도한다. 앱이 깔린 기기에서는 그래도 열리고, 안 깔린
/// 기기에서는 실패로 답한다 — 없는 주소로 브라우저를 띄우는 것보다 낫다.
const appApiBaseUrl = String.fromEnvironment('LIVAY_APP_API_URL');

/// 실제로 URL을 여는 자리. 검사가 **무엇을 열려고 했는지** 보려면 갈아 끼울
/// 자리가 하나 있어야 한다 — 그러지 않으면 딥링크 형식이 검사되지 않는다.
@visibleForTesting
Future<bool> Function(Uri) vnLauncher =
    (uri) => launchUrl(uri, mode: LaunchMode.externalApplication);

/// 이 작품을 frontend 앱에서 연다. 열렸으면 true.
///
/// 스킴을 먼저 시도하는 이유: 앱이 깔려 있는 흔한 경우에 브라우저를 한 번
/// 거치지 않는다. 안 깔려 있으면 스킴은 조용히 실패하고(플랫폼에 따라 false를
/// 주거나 예외를 던진다) 웹 페이지가 받는다.
Future<bool> openVn(String contentId) async {
  if (contentId.isEmpty) return false;

  if (await _tryLaunch(Uri.parse('livay://play/$contentId'))) return true;

  if (appApiBaseUrl.isEmpty) return false;
  final base = appApiBaseUrl.replaceAll(RegExp(r'/+$'), '');
  return _tryLaunch(Uri.parse('$base/play/$contentId'));
}

/// 못 여는 것은 예외가 아니라 답이다 — 앱 미설치는 정상 상태이고, 그때
/// 예외가 화면까지 올라가면 "고장"으로 읽힌다.
Future<bool> _tryLaunch(Uri uri) async {
  try {
    return await vnLauncher(uri);
  } catch (_) {
    return false;
  }
}

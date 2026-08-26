import 'dart:async';
import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'public_games.dart' show universeApiBaseUrl;

/// Unity as a Library 호스트 (결정 26 — games는 네이티브 임베드, WebGL은 Studio 저작
/// 테스트 전용이다).
///
/// **채널 계약의 주인은 runtime 쪽 `Assets/Livay/GameBridge.cs`다.** 여기만 바꾸면
/// 조용히 어긋난다 — 이름과 페이로드는 저쪽과 같이 움직인다.
///
///   Flutter → Unity   UnitySendMessage("GameBridge", "LaunchGame", `<LaunchParams>`)
///                     UnitySendMessage("GameBridge", "QuitGame", "")
///   Unity → Flutter   {"type":"ready"|"error"|"quit","message":"..."}
///
/// Dart는 Unity를 직접 부르지 않는다. 네이티브(Android `UnityBridge`, iOS
/// `GameBridgePlugin`)가 그 사이를 잇고, 여기서는 그 네이티브만 본다.
enum GameHostEventType {
  /// 정의를 받아 판이 섰다. `message`는 게임 정의 id.
  ready,

  /// 뜨지 못했다. `message`가 사유다 — 서버가 준 것이면 그 문구 그대로다.
  error,

  /// 게임이 내려갔다.
  quit,

  /// 계약에 없는 type. 삼켜서 화면이 멈추는 것보다, 모른다고 말하는 편이 낫다.
  unknown,
}

class GameHostEvent {
  const GameHostEvent(this.type, this.message);

  final GameHostEventType type;
  final String message;

  /// 네이티브가 올려주는 것은 GameBridge가 만든 JSON 문자열 그대로다. 네이티브가
  /// 파싱해서 구조를 바꾸면 계약이 두 곳으로 갈리므로, 문자열째 올리고 여기서 푼다.
  factory GameHostEvent.fromJson(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final message = (map['message'] as String?) ?? '';
      return GameHostEvent(
        switch (map['type']) {
          'ready' => GameHostEventType.ready,
          'error' => GameHostEventType.error,
          'quit' => GameHostEventType.quit,
          _ => GameHostEventType.unknown,
        },
        message,
      );
    } catch (e) {
      // 여기 오면 GameBridge의 직렬화가 깨진 것이다(F3이 고친 자리). 삼키지 않는다.
      return GameHostEvent(GameHostEventType.unknown, 'bad event json: $raw');
    }
  }
}

/// Unity 임베드가 이 빌드에 들어 있지 않을 때 던진다. 임베드는 Unity가 export한
/// 산출물(Android `unityLibrary`, iOS `UnityFramework.framework`)을 필요로 하고,
/// 그게 없는 빌드도 정상적으로 존재한다 — 그런 빌드에서 게임을 누르면 "왜 안 되는지"가
/// 나와야지, 30초 기다렸다 타임아웃이 나면 안 된다.
/// 무엇 때문에 못 띄웠는가. **문구가 아니라 종류를 든다** — 문구를 들면 그것을
/// 만든 자리(서비스·네이티브)가 언어를 정하게 되고, 앱이 영어인데 한국어 문장이
/// 뜬다. 실측에서 그랬다.
enum GameHostFailure {
  /// unityLibrary가 없는 빌드. 게임을 뺀 배포본에서는 정상적인 상태다.
  hostMissing,

  /// 서버 주소가 비어 있다(--dart-define 누락). 개발 빌드의 실수이지, 사용자가
  /// 고칠 수 있는 것이 아니다 — 화면에는 hostMissing과 같은 말을 보인다.
  noServerUrl,

  /// 네이티브가 실행에 실패했다. 사유가 있으면 [GameHostUnavailable.detail]에 온다.
  launchFailed,
}

class GameHostUnavailable implements Exception {
  const GameHostUnavailable(this.failure, {this.detail});

  final GameHostFailure failure;

  /// 기계가 만든 사유(네이티브 예외 메시지 등). 사람이 읽을 문장은 화면이 만든다 —
  /// 이건 디버깅용이고, 있으면 화면이 부제로 덧붙인다.
  final String? detail;

  @override
  String toString() => 'GameHostUnavailable: $failure${detail == null ? '' : ' ($detail)'}';
}

class GameHost {
  GameHost._();

  static final GameHost instance = GameHost._();

  static const MethodChannel _method =
      MethodChannel('com.livay.universe/game_host');
  static const EventChannel _events =
      EventChannel('com.livay.universe/game_host_events');

  Stream<GameHostEvent>? _stream;

  /// Unity가 올려보내는 이벤트. 브로드캐스트다 — 화면과 로깅이 같이 들을 수 있어야
  /// 하고, 재구독이 새 EventChannel 연결을 만들면 네이티브 쪽 리스너가 갈린다.
  Stream<GameHostEvent> get events => _stream ??= _events
      .receiveBroadcastStream()
      .map((e) => GameHostEvent.fromJson(e as String))
      .asBroadcastStream();

  /// 이 빌드에 Unity가 들어 있는가. 네이티브가 답하지 못하면(채널 미구현 등) false다.
  Future<bool> get isAvailable async {
    try {
      return await _method.invokeMethod<bool>('isAvailable') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// 게임을 띄운다. 이미 떠 있으면 그 게임을 대체한다(GameBridge가 그렇게 한다).
  ///
  /// **토큰을 여기서 직접 실어 보내는 이유**: Unity는 자기 `UnityWebRequest`로 패키지를
  /// 받으므로 [ApiClient]의 Authorization 인터셉터를 타지 않는다. Dart가 안 실어주면
  /// 비공개 게임은 물론이고 공개 게임의 발행 판정도 서버에서 401로 끝난다.
  ///
  /// **baseUrl은 origin까지만 넘긴다.** 경로는 저쪽이 붙인다 —
  /// `GamePackage.Endpoint()`가 `{baseUrl}/api/v1/boardgames/{gameId}`를 만든다.
  /// 여기서 `/api/v1`을 붙여 보내면 경로가 두 번 들어간다.
  Future<void> launch(String gameId) async {
    if (universeApiBaseUrl.isEmpty) {
      // --dart-define을 빼고 빌드하면 목록은 빈 화면으로 끝나지만 게임은 그대로
      // Unity까지 내려가 "BaseUrl is not set"으로 죽는다. 여기서 끊는 편이 짧다.
      throw const GameHostUnavailable(GameHostFailure.noServerUrl,
          detail: 'LIVAY_UNIVERSE_API_URL is empty');
    }

    final user = FirebaseAuth.instance.currentUser;
    final token = user == null ? '' : (await user.getIdToken() ?? '');

    try {
      await _method.invokeMethod<void>('launch', <String, String>{
        'gameId': gameId,
        'baseUrl': universeApiBaseUrl,
        'authToken': token,
        // 관전 모드는 아직 없다. 계약에는 자리가 있으므로 빈 값으로 채운다.
        'viewer': '',
      });
    } on MissingPluginException {
      throw const GameHostUnavailable(GameHostFailure.hostMissing);
    } on PlatformException catch (e) {
      throw GameHostUnavailable(
        e.code == 'no_unity' ? GameHostFailure.hostMissing : GameHostFailure.launchFailed,
        detail: e.message,
      );
    }
  }

  /// 게임을 내린다. 떠 있지 않아도 호출은 안전하다.
  Future<void> quit() async {
    try {
      await _method.invokeMethod<void>('quit');
    } on MissingPluginException {
      // 뜬 적이 없으니 내릴 것도 없다.
    } on PlatformException {
      // 내리는 데 실패한 것을 화면이 할 수 있는 일이 없다. 이벤트로 quit이 오지
      // 않으면 화면 쪽 타임아웃이 받는다.
    }
  }
}

final gameHostProvider = Provider<GameHost>((ref) => GameHost.instance);

/// 임베드 여부는 앱 수명 동안 변하지 않는다 — 한 번 물어보고 캐시한다.
final gameHostAvailableProvider =
    FutureProvider<bool>((ref) => ref.read(gameHostProvider).isAvailable);

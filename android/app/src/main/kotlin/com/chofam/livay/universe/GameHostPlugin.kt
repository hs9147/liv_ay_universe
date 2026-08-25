package com.chofam.livay.universe

import android.app.Activity
import android.content.Intent
import android.util.Log
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

/**
 * Unity as a Library 호스트의 Android 쪽 (결정 26).
 *
 * Dart 계약은 `lib/services/game_host.dart`, Unity 계약은 runtime 저장소의
 * `Assets/Livay/GameBridge.cs`다. 이 클래스는 그 둘을 잇기만 한다 — 페이로드를
 * 해석하거나 사유를 다시 쓰지 않는다. 사유를 여기서 손대면 F2가 되살린 구분
 * (401·404·422)이 화면에 닿기 전에 뭉개진다.
 *
 * **Unity를 전부 리플렉션으로 부르는 이유**: unityLibrary는 546MB짜리 export 산출물이라
 * 커밋하지 않는다. 없는 빌드가 정상적으로 존재하고(아직 export 안 한 개발자, 게임을 뺀
 * 빌드), 직접 참조하면 그런 빌드는 컴파일조차 안 된다. 리플렉션이면 없을 때
 * `isAvailable=false`로 답하고 화면이 실행 버튼을 내린다.
 *
 * **커스텀 Activity를 만들지 않는 이유**: unityLibrary가 이미
 * `com.unity3d.player.UnityPlayerGameActivity`를 매니페스트에 등록한다. 그걸 그대로
 * 띄우고, 띄울 게임은 Intent extra로 실어 보낸다 — Unity 쪽 GameBridge가 시작할 때
 * 그 값을 읽는다. 우리 Activity를 끼우면 unityLibrary 유무에 따라 소스셋과 매니페스트가
 * 갈라지는데, 얻는 것이 없다.
 */
class GameHostPlugin(private val activity: Activity) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "com.livay.universe/game_host"
        const val EVENT_CHANNEL = "com.livay.universe/game_host_events"

        /** GameBridge.cs가 이 이름으로 읽는다. 양쪽이 같이 움직인다. */
        const val EXTRA_LAUNCH = "livay.launch"

        private const val UNITY_ACTIVITY = "com.unity3d.player.UnityPlayerGameActivity"
        private const val UNITY_PLAYER = "com.unity3d.player.UnityPlayer"
        private const val TAG = "GameHost"

        /** unityLibrary가 이 빌드에 들어 있는가. */
        fun unityPresent(): Boolean = unityClass(UNITY_PLAYER) != null

        private fun unityClass(name: String): Class<*>? = try {
            Class.forName(name)
        } catch (_: ClassNotFoundException) {
            null
        }
    }

    private var events: EventChannel.EventSink? = null

    // ---------------------------------------------------------------
    // Dart → 네이티브
    // ---------------------------------------------------------------

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "isAvailable" -> result.success(unityPresent())
            "launch" -> launch(call, result)
            "quit" -> {
                quit()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    private fun launch(call: MethodCall, result: MethodChannel.Result) {
        val unityActivity = unityClass(UNITY_ACTIVITY)
        if (unityActivity == null) {
            result.error("no_unity", "이 빌드에는 게임 실행 모듈이 없습니다.", null)
            return
        }

        // GameBridge.LaunchParams의 필드명 그대로다. 키를 바꾸면 저쪽에서 조용히
        // 빈 값이 되고, "gameId and baseUrl are required"로 돌아온다.
        val payload = JSONObject().apply {
            put("gameId", call.argument<String>("gameId") ?: "")
            put("baseUrl", call.argument<String>("baseUrl") ?: "")
            put("authToken", call.argument<String>("authToken") ?: "")
            put("viewer", call.argument<String>("viewer") ?: "")
        }.toString()

        // 이벤트 통로를 먼저 연다. GameBridge는 실패를 즉시 보내므로(F2), 나중에 열면
        // 그 사이에 온 error를 놓치고 화면이 30초 로딩으로 남는다.
        UnityBridgeRelay.attach(this)

        try {
            activity.startActivity(
                Intent(activity, unityActivity).putExtra(EXTRA_LAUNCH, payload)
            )
            result.success(null)
        } catch (e: Exception) {
            result.error("launch_failed", e.message ?: "게임을 띄우지 못했습니다.", null)
        }
    }

    /**
     * 게임을 내린다. GameBridge에 QuitGame을 보내고 Unity 화면을 닫는다.
     *
     * 둘 다 하는 이유: QuitGame만 보내면 판은 사라지지만 Unity Activity는 그대로 앞에
     * 남고, finish만 하면 Activity 뒤에서 NetworkBoot가 계속 돈다.
     */
    private fun quit() {
        val player = unityClass(UNITY_PLAYER) ?: return
        try {
            player.getMethod(
                "UnitySendMessage", String::class.java, String::class.java, String::class.java
            ).invoke(null, "GameBridge", "QuitGame", "")

            val current = player.getField("currentActivity").get(null) as? Activity
            current?.finish()
        } catch (e: Exception) {
            // 화면이 할 수 있는 일이 없다. quit 이벤트가 안 오면 Dart 쪽이 화면을 닫는다.
            Log.w(TAG, "quit 실패", e)
        }
    }

    // ---------------------------------------------------------------
    // 네이티브 → Dart
    // ---------------------------------------------------------------

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
        events = sink
    }

    override fun onCancel(arguments: Any?) {
        events = null
        UnityBridgeRelay.detach(this)
    }

    /**
     * Unity가 만든 JSON을 **문자열 그대로** 올린다. 여기서 풀어 Map으로 바꾸면 계약이
     * Dart와 Kotlin 두 곳에 생기고, 한쪽만 고치면 어긋난다.
     *
     * Unity 스레드에서 불린다 — EventSink는 메인 스레드에서만 안전하다.
     */
    fun emit(json: String) {
        activity.runOnUiThread { events?.success(json) }
    }
}

/**
 * Unity의 정적 콜백(`UnityBridge.setEventCallback`)과 플러그인 인스턴스 사이.
 *
 * Unity 쪽은 정적이라 인스턴스를 모른다. 그렇다고 플러그인이 정적 참조로 남으면
 * Activity가 재생성돼도 옛 인스턴스가 살아 이벤트가 죽은 화면으로 간다. 붙였다 떼는
 * 자리를 하나 둔다.
 */
object UnityBridgeRelay {
    private const val TAG = "GameHost"
    private var plugin: GameHostPlugin? = null
    private var wired = false

    fun attach(p: GameHostPlugin) {
        plugin = p
        if (wired || !GameHostPlugin.unityPresent()) return
        try {
            val bridge = Class.forName("com.livay.runtime.UnityBridge")
            val callbackType = Class.forName("com.livay.runtime.UnityBridge\$EventCallback")
            val proxy = java.lang.reflect.Proxy.newProxyInstance(
                callbackType.classLoader, arrayOf(callbackType)
            ) { _, method, args ->
                if (method.name == "onEvent" && !args.isNullOrEmpty()) {
                    plugin?.emit(args[0] as String)
                }
                null
            }
            bridge.getMethod("setEventCallback", callbackType).invoke(null, proxy)
            wired = true
        } catch (e: Exception) {
            // 여기서 실패하면 이벤트가 영영 오지 않고 화면은 30초 타임아웃으로 끝난다.
            // 게임 자체는 뜰 수 있으므로 던지지 않되, 사유는 남긴다.
            Log.e(TAG, "UnityBridge 연결 실패 — 이벤트가 오지 않습니다", e)
        }
    }

    fun detach(p: GameHostPlugin) {
        if (plugin === p) plugin = null
    }
}

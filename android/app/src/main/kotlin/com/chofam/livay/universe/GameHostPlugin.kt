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
        private val QUIT_EVENT = Regex("\"type\"\\s*:\\s*\"quit\"")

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
            // 사람이 읽을 문장은 Dart가 만든다 — 여기서 한국어를 넣으면 앱이
            // 영어인데 한국어가 뜬다. code로 말하고, message는 디버깅용이다.
            result.error("no_unity", "unityLibrary is not in this build", null)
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
            // **이미 떠 있는 게임에는 인텐트가 닿지 않는다.** UnityPlayerGameActivity는
            // launchMode=singleTask라(Unity가 export한 매니페스트가 정한다) 두 번째
            // startActivity는 onNewIntent만 부르고, GameBridge.Start()는 다시 돌지 않는다.
            // 실측에서 두 번째 Play가 검은 화면 그대로였다.
            //
            // 그래서 살아 있으면 메시지로 보낸다. GameBridge.LaunchGame이 그 경로를
            // 위해 public으로 열려 있다(GameBridge.cs 파일 주석).
            //
            // extra는 두 경우 모두 싣는다: 그 사이 Activity가 죽었으면 새로 뜨면서
            // Start()가 그것을 읽는다. 둘 다 일어나도 중복 실행은 없다 — 새로 뜬
            // 경우엔 currentActivity가 null이라 메시지를 보내지 않았을 것이다.
            val alive = liveUnityActivity()
            activity.startActivity(Intent(activity, unityActivity).putExtra(EXTRA_LAUNCH, payload))
            if (alive != null) sendToUnity("LaunchGame", payload)
            result.success(null)
        } catch (e: Exception) {
            result.error("launch_failed", e.message ?: "startActivity failed", null)
        }
    }

    /**
     * 게임을 내린다. GameBridge에 QuitGame을 보내고 Unity 화면을 닫는다.
     *
     * 둘 다 하는 이유: QuitGame만 보내면 판은 사라지지만 Unity Activity는 그대로 앞에
     * 남고, finish만 하면 Activity 뒤에서 NetworkBoot가 계속 돈다.
     */
    private fun quit() {
        try {
            sendToUnity("QuitGame", "")
            closeGameActivity()
        } catch (e: Exception) {
            // 화면이 할 수 있는 일이 없다. quit 이벤트가 안 오면 Dart 쪽이 화면을 닫는다.
            Log.w(TAG, "quit 실패", e)
        }
    }

    /**
     * 게임 화면을 내린다. **finish가 아니라 UnityPlayer.unload()다.**
     *
     * 실측(2026-08-27, 에뮬레이터): finish를 부르면
     * `UnityPlayerGameActivity.onDestroy()`가 `mUnityPlayer.destroy()`를 부르고,
     * 그것이 Unity 런타임을 통째로 내리면서 **프로세스를 죽인다**
     * (logcat `Unity: Quitting process`). UaaL에서 그 프로세스는 게임만이 아니라
     * Flutter 호스트까지 들어 있는 하나라, 게임에서 나오려던 백 키가 앱을 끄는
     * 버튼이 됐다. 런타임의 `Application.wantsToQuit`으로 거부해 봐도 소용이 없다 —
     * 종료를 시작한 것이 Unity가 아니라 우리이기 때문이다.
     *
     * `unload()`는 플레이어만 내리고 프로세스를 남긴다. 그리고 그 끝에서 Unity가
     * `onUnityPlayerUnloaded()`를 부르는데, 그 기본 구현이 `moveTaskToBack(true)`다 —
     * 게임 태스크가 뒤로 물러나고 호스트 태스크가 앞에 선다. 우리가 따로 돌려보낼
     * 일이 없다. **그 콜백은 처음부터 이 경로를 위해 있던 것이다.**
     *
     * 리플렉션인 이유는 이 파일이 unityLibrary 없는 빌드에서도 컴파일돼야 하기
     * 때문이다(클래스 주석 참조). 어느 단계든 실패하면 finish로 떨어진다 — 앱이
     * 죽더라도 게임에 갇히는 것보다는 낫다.
     *
     * **아직 남은 것 — 두 번째 나가기.** 실측(2026-08-27):
     *
     *   1회차 나가기: 이 메서드가 불리고(`closeGameActivity` 로그), unload가 돌고,
     *                프로세스가 산다. 규칙 화면으로 정상 복귀. 재실행도 된다.
     *   2회차 나가기: 이 메서드가 **아예 불리지 않는다**(로그 없음). 대신 런타임의
     *                `wantsToQuit`이 먼저 뜨고, false를 돌려줘도 35ms 뒤
     *                `Quitting process`가 찍히며 앱이 죽는다.
     *
     * 즉 2회차에는 quit 이벤트가 Unity에서 여기까지 오지 않는다. unload 뒤 다시 로드된
     * 런타임에서 이벤트 통로가 살아나지 않는 것으로 보이지만, `UnityBridgeRelay`의
     * 한 번만-연결 플래그를 걷어내도 증상이 그대로였다 — 원인은 아직 모른다.
     *
     * 고치기 전 상태보다는 낫다: 예전에는 **첫 번째** 백 키가 곧바로 앱을 죽였다.
     */
    private fun closeGameActivity() {
        val activity = liveUnityActivity()
        // **이 줄을 지우지 말 것.** 아래 남은 결함(두 번째 나가기)을 쫓을 때, 이벤트가
        // 여기까지 왔는지 아닌지가 갈림길이다. 로그가 없으면 unload를 의심하게 되는데
        // 실제로는 이벤트가 오지 않은 것이었다.
        Log.i(TAG, "closeGameActivity: activity=${activity?.javaClass?.simpleName ?: "null"}")
        if (activity == null) return
        try {
            val player = activity.javaClass
                .getMethod("getUnityPlayerConnection").invoke(activity)
                ?: throw IllegalStateException("getUnityPlayerConnection returned null")
            player.javaClass.getMethod("unload").invoke(player)
            Log.i(TAG, "unload 완료 — 프로세스는 남는다")
        } catch (e: Exception) {
            Log.w(TAG, "unload 실패 — finish로 떨어진다(프로세스가 같이 죽을 수 있다)", e)
            activity.finish()
        }
    }

    /// 지금 살아 있는 Unity Activity. 없으면(아직 안 떴거나 이미 끝났으면) null이다.
    private fun liveUnityActivity(): Activity? = try {
        unityClass(UNITY_PLAYER)?.getField("currentActivity")?.get(null) as? Activity
    } catch (e: Exception) {
        Log.w(TAG, "currentActivity 조회 실패", e)
        null
    }

    /// GameBridge의 메서드를 이름으로 부른다. 리플렉션인 이유는 unityLibrary가 없는
    /// 빌드에서도 이 파일이 컴파일돼야 하기 때문이다.
    private fun sendToUnity(method: String, arg: String) {
        val player = unityClass(UNITY_PLAYER) ?: return
        player.getMethod(
            "UnitySendMessage", String::class.java, String::class.java, String::class.java
        ).invoke(null, "GameBridge", method, arg)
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
        // **quit이면 Activity를 여기서 닫는다.** Dart도 이 이벤트를 받아 화면을 pop하지만,
        // 그때 Flutter는 Unity 화면 뒤에 있어 dispose가 곧바로 돌지 않는다 — 실측에서
        // quit 이벤트가 sink까지 갔는데도 Unity 화면이 그대로 남았다. 화면 정리는 Dart가,
        // Activity 종료는 네이티브가 한다.
        //
        // 여는 쪽(launch)이 네이티브였으니 닫는 쪽도 네이티브인 것이 짝이 맞다. 다만 이
        // 한 줄이 payload를 들여다보므로, 계약이 Kotlin에도 조금 생긴다 — type 하나까지다.
        // Unity 스레드에서 불린다 — Activity 조작도 EventSink도 메인 스레드여야 한다.
        activity.runOnUiThread {
            if (QUIT_EVENT.containsMatchIn(json)) closeGameActivity()
            events?.success(json)
        }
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

    /**
     * 붙일 때마다 **매번** 콜백을 다시 건다.
     *
     * 예전에는 `wired` 플래그로 한 번만 걸었다. 그런데 게임을 내릴 때 부르는
     * `UnityPlayer.unload()`가 Unity 런타임을 내리면서 `UnityBridge`의 정적 콜백까지
     * 지운다. 다음 실행에서 플래그가 이미 true라 다시 걸지 않았고, 그때부터 Unity가
     * 올리는 이벤트가 아무 데도 닿지 않았다.
     *
     * 증상이 엉뚱한 곳에서 나왔다(실측 2026-08-27): 두 번째로 게임에서 나갈 때
     * quit 이벤트가 Kotlin에 오지 않아 `closeGameActivity`가 아예 불리지 않았고,
     * unload 대신 Unity 자신의 종료가 진행돼 **앱 프로세스가 죽었다.** 첫 번째
     * 나가기는 멀쩡했으므로 unload 자체를 의심하기 쉬웠다.
     *
     * 다시 거는 것은 싸고 멱등하다 — 아낄 이유가 없던 플래그였다.
     */
    fun attach(p: GameHostPlugin) {
        plugin = p
        if (!GameHostPlugin.unityPresent()) return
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

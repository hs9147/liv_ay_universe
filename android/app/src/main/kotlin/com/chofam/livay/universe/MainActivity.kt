package com.chofam.livay.universe

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // 게임 실행 통로 (결정 26). 채널 이름은 lib/services/game_host.dart와 같이 움직인다.
        val host = GameHostPlugin(this)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, GameHostPlugin.METHOD_CHANNEL)
            .setMethodCallHandler(host)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, GameHostPlugin.EVENT_CHANNEL)
            .setStreamHandler(host)
    }
}

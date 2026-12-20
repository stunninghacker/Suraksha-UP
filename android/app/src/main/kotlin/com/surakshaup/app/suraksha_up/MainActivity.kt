package com.surakshaup.app.suraksha_up

import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        HindiVoice.init(this)

        // Floating shield overlay control (Feature 1).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "suraksha/shield")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "canDrawOverlays" ->
                        result.success(Settings.canDrawOverlays(this))
                    "requestOverlayPermission" -> {
                        startActivity(
                            Intent(
                                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                                Uri.parse("package:$packageName"),
                            ))
                        result.success(null)
                    }
                    "startShield" -> {
                        ShieldOverlayService.start(this)
                        result.success(null)
                    }
                    "stopShield" -> {
                        ShieldOverlayService.stop(this)
                        result.success(null)
                    }
                    "showAlert" -> {
                        ShieldOverlayService.alert(
                            this,
                            level = call.argument<String>("level") ?: "green",
                            headline = call.argument<String>("hindiHeadline") ?: "",
                            action = call.argument<String>("hindiAction") ?: "",
                            speak = call.argument<Boolean>("speak") ?: false,
                        )
                        result.success(null)
                    }
                    "speakHindi" -> {
                        HindiVoice.speak(call.argument<String>("text") ?: "")
                        result.success(null)
                    }
                    "dial1930" -> {
                        startActivity(
                            Intent(Intent.ACTION_DIAL, Uri.parse("tel:1930")))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Notification stream (Feature 2). The listener service posts
        // into NotificationBridge; Dart subscribes here.
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "suraksha/notifications")
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    NotificationBridge.sink = events
                }
                override fun onCancel(arguments: Any?) {
                    NotificationBridge.sink = null
                }
            })
    }
}

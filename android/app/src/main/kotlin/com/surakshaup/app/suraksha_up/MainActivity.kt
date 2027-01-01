package com.surakshaup.app.suraksha_up

import android.Manifest
import android.app.ActivityManager
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Intent
import android.content.ActivityNotFoundException
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.PersistableBundle
import android.os.StatFs
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var shieldChannel: MethodChannel? = null
    private var recognizer: SpeechRecognizer? = null
    private var speechResult: MethodChannel.Result? = null
    private var micPermissionResult: MethodChannel.Result? = null
    private var foreground = false
    private var resumeSpeech = false
    private var triedStandardFallback = false

    private fun listen(result: MethodChannel.Result) {
        if (!foreground) {
            result.error("foreground_required", null, null)
            return
        }
        if (speechResult != null) {
            result.error("busy", null, null)
            return
        }
        val hasOnDevice = Build.VERSION.SDK_INT >= 31 && SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
        val hasAnyRecognizer = hasOnDevice || SpeechRecognizer.isRecognitionAvailable(this)
        if (!hasAnyRecognizer) {
            result.error("speech_unavailable", null, null)
            return
        }
        speechResult = result
        triedStandardFallback = false
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 1930)
        } else startListening()
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val granted = grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED
        if (requestCode == 1932) {
            val r = micPermissionResult
            micPermissionResult = null
            r?.success(granted)
            if (granted && ShieldOverlayService.wakeEnabled(this)) {
                ShieldOverlayService.setWakeWordEnabled(this, true)
            }
            return
        }
        if (requestCode != 1930 || speechResult == null) return
        if (granted) {
            if (foreground) startListening() else resumeSpeech = true
        } else finishListening(error = "microphone_denied")
    }

    private fun startListening(forceStandard: Boolean = false) {
        // Pause wake-word recognizer so it never contends for the microphone.
        if (ShieldOverlayService.wakeEnabled(this)) {
            ShieldOverlayService.setWakeWordEnabled(this, false)
        }
        val useOnDevice = !forceStandard &&
            Build.VERSION.SDK_INT >= 31 &&
            SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
        try {
            val speech = if (useOnDevice) {
                SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            } else {
                triedStandardFallback = true
                SpeechRecognizer.createSpeechRecognizer(this)
            }
            recognizer = speech
            speech.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = Unit
                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() = Unit
                override fun onError(error: Int) {
                    if (useOnDevice && !triedStandardFallback && SpeechRecognizer.isRecognitionAvailable(this@MainActivity)) {
                        triedStandardFallback = true
                        recognizer?.destroy()
                        recognizer = null
                        startListening(forceStandard = true)
                        return
                    }
                    finishListening(error = "speech_$error")
                }
                override fun onResults(results: Bundle?) = finishListening(
                    results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull())
                override fun onPartialResults(partialResults: Bundle?) = Unit
                override fun onEvent(eventType: Int, params: Bundle?) = Unit
            })
            speech.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, ShieldLanguage.voiceLocale(this@MainActivity))
                if (useOnDevice) putExtra(RecognizerIntent.EXTRA_PREFER_OFFLINE, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            })
        } catch (_: RuntimeException) {
            if (useOnDevice && !triedStandardFallback && SpeechRecognizer.isRecognitionAvailable(this)) {
                triedStandardFallback = true
                startListening(forceStandard = true)
            } else {
                finishListening(error = "speech_unavailable")
            }
        }
    }

    private fun finishListening(text: String? = null, error: String? = null) {
        val result = speechResult
        speechResult = null
        resumeSpeech = false
        val current = recognizer
        recognizer = null
        current?.destroy()
        if (ShieldOverlayService.wakeEnabled(this)) {
            ShieldOverlayService.setWakeWordEnabled(this, true)
        }
        if (error == null) result?.success(text) else result?.error(error, null, null)
    }

    override fun onStop() {
        finishListening()
        super.onStop()
    }

    override fun onResume() {
        super.onResume()
        foreground = true
        if (resumeSpeech && speechResult != null) {
            resumeSpeech = false
            startListening()
        }
        if (intent?.getBooleanExtra(VOICE_GUIDE, false) == true) {
            shieldChannel?.invokeMethod("avatarRequested", null)
        }
    }

    override fun onPause() {
        foreground = false
        if (recognizer != null) finishListening()
        ShieldOverlayService.setListening(this, false)
        HindiVoice.stopGuide()
        super.onPause()
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (foreground && intent.getBooleanExtra(VOICE_GUIDE, false)) {
            shieldChannel?.invokeMethod("avatarRequested", null)
        }
    }

    override fun onDestroy() {
        finishListening()
        shieldChannel = null
        super.onDestroy()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        HindiVoice.init(this)

        // Floating shield overlay control (Feature 1).
        val channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "suraksha/shield")
        shieldChannel = channel
        channel.setMethodCallHandler { call, result ->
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
                    "speak" -> {
                        HindiVoice.speak(call.argument<String>("text") ?: "",
                            call.argument<String>("locale") ?: ShieldLanguage.voiceLocale(this))
                        result.success(null)
                    }
                    "speakGuide" -> {
                        if (!foreground) result.success(false)
                        else HindiVoice.speak(call.argument<String>("text").orEmpty(),
                            ShieldLanguage.voiceLocale(this@MainActivity)) { result.success(it) }
                    }
                    "stopGuideSpeech" -> { HindiVoice.stopGuide(); result.success(null) }
                    "setListening" -> {
                        ShieldOverlayService.setListening(
                            this@MainActivity,
                            call.argument<Boolean>("listening") ?: false,
                        )
                        result.success(null)
                    }
                    "takeAvatarRequest" -> {
                        val requested = intent?.getBooleanExtra(VOICE_GUIDE, false) == true
                        if (requested) intent?.removeExtra(VOICE_GUIDE)
                        result.success(requested)
                    }
                    "takeVoiceCommand" -> {
                        val cmd = intent?.getStringExtra(VOICE_COMMAND)
                        if (cmd != null) intent?.removeExtra(VOICE_COMMAND)
                        result.success(cmd)
                    }
                    "setBotName" -> {
                        ShieldOverlayService.setBotName(this@MainActivity, call.argument<String>("name") ?: "Suraksha")
                        result.success(null)
                    }
                    "setOverlayState" -> {
                        ShieldOverlayService.setState(this@MainActivity, call.argument<String>("state") ?: "normal")
                        result.success(null)
                    }
                    "setWakeWordEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        if (enabled && checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                            micPermissionResult = result
                            requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), 1932)
                        } else {
                            ShieldOverlayService.setWakeWordEnabled(this@MainActivity, enabled)
                            result.success(true)
                        }
                    }
                    "setAvatarMotion" -> {
                        val move = call.argument<String>("move") ?: "float"
                        val speed = call.argument<Number>("speed")?.toFloat() ?: 1f
                        val travel = call.argument<Number>("travel")?.toFloat() ?: .5f
                        ShieldMascot.saveMotion(this@MainActivity, move, speed, travel)
                        result.success(null)
                    }
                    "setLanguage" -> {
                        ShieldLanguage.set(this, call.argument<String>("code") ?: "hi")
                        result.success(null)
                    }
                    "isVisible" -> result.success(ShieldOverlayService.visible)
                    "deviceCapacity" -> {
                        val memory = ActivityManager.MemoryInfo()
                        getSystemService(ActivityManager::class.java).getMemoryInfo(memory)
                        result.success(mapOf("ramGb" to (memory.totalMem / 1_000_000_000).toInt(),
                            "freeMb" to (StatFs(filesDir.path).availableBytes / 1_000_000)
                                .coerceAtMost(Int.MAX_VALUE.toLong()).toInt()))
                    }
                    "listenOnce" -> listen(result)
                    "cancelListening" -> { finishListening(); result.success(null) }
                    "openNotificationSettings" -> launch(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS), result)
                    "requestAlertPermission" -> {
                        if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1931)
                        }
                        result.success(null)
                    }
                    "openReport" -> launch(Intent(Intent.ACTION_VIEW,
                        Uri.parse("https://cybercrime.gov.in/Webform/Crime_AuthoLogin.aspx"))
                        .addCategory(Intent.CATEGORY_BROWSABLE), result)
                    "copyComplaint" -> {
                        val text = call.argument<String>("text").orEmpty().take(9000)
                        if (text.isBlank()) result.error("empty_draft", null, null)
                        else {
                            val clip = ClipData.newPlainText("Cybercrime complaint draft", text)
                            clip.description.extras = PersistableBundle().apply {
                                putBoolean("android.content.extra.IS_SENSITIVE", true)
                            }
                            getSystemService(ClipboardManager::class.java).setPrimaryClip(clip)
                            result.success(null)
                        }
                    }
                    "composeFamilyMessage" -> {
                        val phone = call.argument<String>("phone").orEmpty()
                        if (!Regex("\\+?[0-9]{10,15}").matches(phone)) {
                            result.error("invalid_phone", null, null)
                        } else launch(Intent(Intent.ACTION_SENDTO, Uri.fromParts("smsto", phone, null)).apply {
                            putExtra("sms_body", call.argument<String>("text").orEmpty())
                        }, result)
                    }
                    "dial1930" -> {
                        launch(Intent(Intent.ACTION_DIAL, Uri.parse("tel:1930")), result)
                    }
                    "dialContact" -> {
                        val number = call.argument<String>("number").orEmpty()
                        if (Regex("[0-9]{3,12}").matches(number)) {
                            launch(Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", number, null)), result)
                        } else result.error("invalid_phone", null, null)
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

    private fun launch(intent: Intent, result: MethodChannel.Result) {
        try {
            startActivity(intent)
            result.success(null)
        } catch (_: ActivityNotFoundException) {
            result.error("unavailable", null, null)
        }
    }

    companion object {
        const val VOICE_GUIDE = "com.surakshaup.app.OPEN_VOICE_GUIDE"
        const val VOICE_COMMAND = "com.surakshaup.app.VOICE_COMMAND"
    }
}

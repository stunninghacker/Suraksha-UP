package com.surakshaup.app.suraksha_up

import android.Manifest
import android.animation.ValueAnimator
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.view.Gravity
import android.view.InputDevice
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.TextView
import androidx.core.app.ServiceCompat
import kotlin.math.hypot

/**
 * Floating shield companion overlay (Feature 1).
 *
 * Draws a transparent, free-floating animated mascot directly over other apps
 * using WindowManager TYPE_APPLICATION_OVERLAY.
 *
 * Idle corner-docking: when unused in normal ("green") state for ~4.5 seconds,
 * the mascot smoothly dims to low opacity (0.42) and tucks partially into the
 * nearest screen edge so it stays unobtrusive while remaining easy to tap.
 * Any tap, drag, wake-word, listening, working, or alert wakes it back out.
 */
class ShieldOverlayService : Service() {

    private lateinit var windowManager: WindowManager
    private var bubble: ShieldMascot? = null
    private var bubbleParams: WindowManager.LayoutParams? = null
    private var trash: TextView? = null
    private var dismissedView: ShieldMascot? = null
    private var lastHoverGreeting = -20000L
    private var level: String = "green"
    private var agentState: String = "normal" // normal | listening | working | speaking | greeting
    private var headline: String = ""
    private var action: String = ""
    private var isDockedIdle = false

    private val mainHandler = Handler(Looper.getMainLooper())
    private var wakeRecognizer: SpeechRecognizer? = null
    private var wakeActive = false

    private val idleDockRunnable = Runnable {
        if (level == "green" && agentState == "normal" && !wakeActive) {
            dockToCorner()
        }
    }

    private val wakeRestartRunnable = Runnable {
        if (wakeEnabled(this) && bubble != null) {
            startWakeListening()
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        HindiVoice.init(this)
        startForegroundWithTypes()
        if (Settings.canDrawOverlays(this) && bubbleEnabled()) showBubble()
        if (wakeEnabled(this)) startWakeListening()
    }

    private fun startForegroundWithTypes() {
        val notif = buildServiceNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            val hasMic = checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED
            val types = if (hasMic) {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE or ServiceInfo.FOREGROUND_SERVICE_TYPE_MICROPHONE
            } else {
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
            }
            ServiceCompat.startForeground(this, NOTIF_ID, notif, types)
        } else {
            startForeground(NOTIF_ID, notif)
        }
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_ALERT -> {
                level = intent.getStringExtra(EXTRA_LEVEL) ?: "green"
                headline = intent.getStringExtra(EXTRA_HEADLINE) ?: ""
                action = intent.getStringExtra(EXTRA_ACTION) ?: ""
                val speak = intent.getBooleanExtra(EXTRA_SPEAK, false)
                if (Settings.canDrawOverlays(this) && bubbleEnabled()) {
                    if (bubble == null) showBubble() else paintBubble()
                }
                if (level != "green") {
                    undockFromCorner()
                    showFallbackNotification()
                    vibrate()
                }
                if (speak && level != "green") {
                    HindiVoice.speak("$headline. $action", ShieldLanguage.voiceLocale(this))
                }
            }
            ACTION_SHOW -> {
                if (bubble == null && Settings.canDrawOverlays(this)) showBubble()
                undockFromCorner()
                scheduleIdleDock()
            }
            ACTION_STATE -> {
                agentState = intent.getStringExtra(EXTRA_STATE) ?: "normal"
                if (agentState != "normal") undockFromCorner() else scheduleIdleDock()
                paintBubble()
            }
            ACTION_VOICE_LEVEL -> {
                bubble?.voiceLevel = intent.getFloatExtra(EXTRA_VOICE_LEVEL, 0f)
            }
            ACTION_WAKE_WORD -> {
                val enabled = intent.getBooleanExtra(EXTRA_WAKE_ENABLED, false)
                startForegroundWithTypes()
                if (enabled) startWakeListening() else stopWakeListening()
            }
        }
        return START_STICKY
    }

    override fun onDestroy() {
        mainHandler.removeCallbacksAndMessages(null)
        stopWakeListening()
        bubble?.animate()?.cancel()
        removeView(bubble); bubble = null; bubbleParams = null; visible = false
        dismissedView?.animate()?.cancel()
        removeView(dismissedView); dismissedView = null
        removeView(trash); trash = null
        super.onDestroy()
    }

    // --- Bubble -------------------------------------------------------

    private fun showBubble() {
        val tv = ShieldMascot(this).apply {
            isFocusable = true
            setOnClickListener {
                undockFromCorner()
                openApp()
            }
            setOnHoverListener { _, event ->
                val now = SystemClock.elapsedRealtime()
                if (event.actionMasked == MotionEvent.ACTION_HOVER_ENTER &&
                    event.isFromSource(InputDevice.SOURCE_MOUSE) && now - lastHoverGreeting > 20000) {
                    lastHoverGreeting = now
                    undockFromCorner()
                    scheduleIdleDock()
                    HindiVoice.speak(
                        copy("Tap to talk to Suraksha.", "सुरक्षा से बात करने के लिए छुएँ।",
                            "Suraksha se baat karne ke liye tap karein."),
                        ShieldLanguage.voiceLocale(this@ShieldOverlayService),
                    )
                }
                false
            }
        }
        bubble = tv
        val params = overlayParams(width = dp(76), height = dp(76)).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(10); y = dp(160)
            flags = flags or WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS
        }
        bubbleParams = params
        paintBubble()
        makeDraggable(tv, params)
        if (attach(tv, params)) {
            visible = true
            scheduleIdleDock()
        } else {
            bubble = null
            bubbleParams = null
        }
    }

    private fun paintBubble() {
        val tv = bubble ?: return
        val displayState = when {
            level == "red" || level == "yellow" -> level
            agentState != "normal" -> agentState
            else -> "green"
        }
        tv.signal = displayState
        tv.contentDescription = when (displayState) {
            "listening" -> copy("Companion: listening", "साथी: सुन रही हूँ", "Saathi: sun rahi hoon")
            "working" -> copy("Companion: working", "साथी: काम कर रही है", "Saathi: kaam kar rahi hai")
            "speaking" -> copy("Companion: speaking", "साथी: बोल रही है", "Saathi: bol rahi hai")
            "greeting" -> copy("Companion: awake", "साथी: जाग गई", "Saathi: jaag gayi")
            "red" -> copy("Shield: possible scam", "ढाल: धोखे की आशंका", "Shield: dhokhe ki aashanka")
            "yellow" -> copy("Shield: caution", "ढाल: सावधान", "Shield: saavdhan")
            else -> copy("Talk to ${botName(this)}", "${botName(this)} से बात करें", "${botName(this)} se baat karein")
        }
        if (displayState != "green" && ValueAnimator.areAnimatorsEnabled()) {
            tv.animate().scaleX(1.08f).scaleY(1.08f).setDuration(140).withEndAction {
                tv.animate().scaleX(1f).scaleY(1f).setDuration(160).start()
            }.start()
        }
    }

    // --- Idle corner-docking & low opacity ----------------------------

    private fun scheduleIdleDock() {
        mainHandler.removeCallbacks(idleDockRunnable)
        if (level == "green" && agentState == "normal" && !wakeActive) {
            mainHandler.postDelayed(idleDockRunnable, 4500L)
        }
    }

    private fun dockToCorner() {
        val tv = bubble ?: return
        val params = bubbleParams ?: return
        if (isDockedIdle) return
        isDockedIdle = true
        tv.animate().alpha(0.42f).scaleX(0.86f).scaleY(0.86f).setDuration(320).start()
        val tuckedX = -dp(30) // peek out from the edge ("visible a little bit")
        animateParamsX(params.x, tuckedX)
    }

    private fun undockFromCorner() {
        mainHandler.removeCallbacks(idleDockRunnable)
        val tv = bubble ?: return
        val params = bubbleParams ?: return
        tv.animate().alpha(1.0f).scaleX(1.0f).scaleY(1.0f).setDuration(180).start()
        if (isDockedIdle || params.x < dp(6)) {
            isDockedIdle = false
            animateParamsX(params.x, dp(10))
        }
    }

    private fun animateParamsX(fromX: Int, toX: Int) {
        val tv = bubble ?: return
        val params = bubbleParams ?: return
        if (!ValueAnimator.areAnimatorsEnabled() || fromX == toX) {
            params.x = toX
            runCatching { windowManager.updateViewLayout(tv, params) }
            return
        }
        ValueAnimator.ofInt(fromX, toX).apply {
            duration = 240
            addUpdateListener {
                val v = bubble ?: return@addUpdateListener
                val p = bubbleParams ?: return@addUpdateListener
                p.x = it.animatedValue as Int
                runCatching { windowManager.updateViewLayout(v, p) }
            }
            start()
        }
    }

    // --- Optional hands-free wake-word listener -----------------------

    private fun startWakeListening() {
        if (wakeActive || !wakeEnabled(this)) return
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) return
        mainHandler.removeCallbacks(wakeRestartRunnable)
        wakeActive = true

        // Prefer 100% offline Vosk wake-word spotting (works reliably in a background Service).
        VoskSpeechEngine.ensureReady(this) { voskOk ->
            if (!wakeActive) return@ensureReady
            if (voskOk) {
                VoskSpeechEngine.startWakeLoop(
                    context = this,
                    botName = { botName(this) },
                    onWake = { cmd -> handleWakePhrase(cmd ?: "") },
                )
            } else {
                startAndroidSpeechWakeLoop()
            }
        }
    }

    private fun startAndroidSpeechWakeLoop() {
        if (!SpeechRecognizer.isRecognitionAvailable(this)) {
            wakeActive = false
            return
        }
        runCatching {
            val sr = if (Build.VERSION.SDK_INT >= 31 && SpeechRecognizer.isOnDeviceRecognitionAvailable(this)) {
                SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            } else {
                SpeechRecognizer.createSpeechRecognizer(this)
            }
            wakeRecognizer = sr
            sr.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) = Unit
                override fun onBeginningOfSpeech() = Unit
                override fun onRmsChanged(rmsdB: Float) = Unit
                override fun onBufferReceived(buffer: ByteArray?) = Unit
                override fun onEndOfSpeech() = Unit
                override fun onEvent(eventType: Int, params: Bundle?) = Unit
                override fun onPartialResults(partialResults: Bundle?) {
                    val text = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
                    if (!text.isNullOrBlank() && VoskSpeechEngine.matchesWake(text, botName(this@ShieldOverlayService))) {
                        handleWakePhrase(text)
                    }
                }
                override fun onResults(results: Bundle?) {
                    val text = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)?.firstOrNull()
                    wakeActive = false
                    wakeRecognizer?.destroy()
                    wakeRecognizer = null
                    if (!text.isNullOrBlank() && VoskSpeechEngine.matchesWake(text, botName(this@ShieldOverlayService))) {
                        handleWakePhrase(text)
                    } else if (wakeEnabled(this@ShieldOverlayService)) {
                        mainHandler.postDelayed(wakeRestartRunnable, 600L)
                    }
                }
                override fun onError(error: Int) {
                    wakeActive = false
                    wakeRecognizer?.destroy()
                    wakeRecognizer = null
                    if (wakeEnabled(this@ShieldOverlayService)) {
                        val delay = if (error == SpeechRecognizer.ERROR_RECOGNIZER_BUSY) 1500L else 1000L
                        mainHandler.postDelayed(wakeRestartRunnable, delay)
                    }
                }
            })
            sr.startListening(Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_CALLING_PACKAGE, packageName)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, ShieldLanguage.voiceLocale(this@ShieldOverlayService))
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            })
        }.onFailure {
            wakeActive = false
            wakeRecognizer?.destroy()
            wakeRecognizer = null
        }
    }

    private fun stopWakeListening() {
        mainHandler.removeCallbacks(wakeRestartRunnable)
        wakeActive = false
        VoskSpeechEngine.stop()
        wakeRecognizer?.destroy()
        wakeRecognizer = null
    }

    private fun handleWakePhrase(spoken: String) {
        stopWakeListening()
        undockFromCorner()
        agentState = "greeting"
        paintBubble()
        val name = botName(this)
        val remainder = spoken.replace(Regex(Regex.escape(name), RegexOption.IGNORE_CASE), "").trim()
        openApp(voiceCommand = remainder.ifBlank { null })
        mainHandler.postDelayed({
            if (wakeEnabled(this)) startWakeListening()
        }, 4000L)
    }

    // --- Fallback: notification + voice -------------------------------

    private fun showFallbackNotification() {
        val nm = getSystemService(NotificationManager::class.java)
        ensureChannel(nm)
        val open = PendingIntent.getActivity(
            this, 1,
            Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            PendingIntent.FLAG_IMMUTABLE,
        )
        val notif = Notification.Builder(this, CHANNEL_ALERTS)
            .setSmallIcon(android.R.drawable.ic_dialog_alert)
            .setContentTitle(if (headline.isEmpty()) "Suraksha UP" else headline)
            .setContentText(action)
            .setStyle(Notification.BigTextStyle().bigText("$headline\n$action"))
            .setCategory(Notification.CATEGORY_ALARM)
            .setContentIntent(open)
            .setAutoCancel(true)
            .build()
        nm.notify(NOTIF_ALERT_ID, notif)
    }

    private fun buildServiceNotification(): Notification {
        val nm = getSystemService(NotificationManager::class.java)
        ensureChannel(nm)
        return Notification.Builder(this, CHANNEL_SERVICE)
            .setSmallIcon(android.R.drawable.ic_lock_lock)
            .setContentTitle("Suraksha UP")
            .setContentText(copy("On-device companion active", "फ़ोन पर सुरक्षा साथी चालू", "Phone par Suraksha Saathi chalu"))
            .setOngoing(true)
            .build()
    }

    private fun ensureChannel(nm: NotificationManager) {
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_SERVICE, "Suraksha shield", NotificationManager.IMPORTANCE_LOW))
        nm.createNotificationChannel(
            NotificationChannel(CHANNEL_ALERTS, "Suraksha warnings", NotificationManager.IMPORTANCE_HIGH))
    }

    // --- Helpers --------------------------------------------------------

    private fun openApp(voiceCommand: String? = null) {
        val guide = Intent(this, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            .putExtra(MainActivity.VOICE_GUIDE, true)
        if (!voiceCommand.isNullOrBlank()) {
            guide.putExtra(MainActivity.VOICE_COMMAND, voiceCommand)
        }
        try {
            startActivity(guide)
        } catch (_: SecurityException) {
            HindiVoice.speak(
                copy("Open Suraksha to talk.", "बात करने के लिए सुरक्षा खोलें।", "Baat karne ke liye Suraksha kholein."),
                ShieldLanguage.voiceLocale(this),
            )
        }
    }

    private fun vibrate() {
        val pattern = when (level) {
            "red" -> longArrayOf(0, 400, 150, 400, 150, 400)
            "yellow" -> longArrayOf(0, 200)
            else -> return
        }
        val vibrator: Vibrator = if (Build.VERSION.SDK_INT >= 31) {
            (getSystemService(VIBRATOR_MANAGER_SERVICE) as VibratorManager).defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            getSystemService(VIBRATOR_SERVICE) as Vibrator
        }
        vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
    }

    private fun copy(en: String, hi: String, roman: String) = ShieldLanguage.text(this, en, hi, roman)

    private fun bubbleEnabled() = getSharedPreferences("suraksha_native", MODE_PRIVATE)
        .getBoolean("overlay_visible", false)

    private fun dismissBubble() {
        getSharedPreferences("suraksha_native", MODE_PRIVATE).edit()
            .putBoolean("overlay_visible", false).apply()
        visible = false
        clearTrash()
        val view = bubble ?: return
        bubble = null
        bubbleParams = null
        view.isEnabled = false
        if (ValueAnimator.areAnimatorsEnabled()) {
            dismissedView?.animate()?.cancel()
            removeView(dismissedView)
            dismissedView = view
            view.animate().alpha(0f).scaleX(.2f).scaleY(.2f).setDuration(180)
                .withEndAction {
                    removeView(view)
                    if (dismissedView === view) dismissedView = null
                }.start()
        } else removeView(view)
    }

    private fun showTrash() {
        if (trash != null) return
        val target = TextView(this).apply {
            text = copy("Remove", "हटाएँ", "Hatayein")
            gravity = Gravity.CENTER
            textSize = 16f
            setTextColor(Color.WHITE)
            setPadding(dp(4), dp(9), dp(4), dp(8))
            compoundDrawablePadding = dp(3)
            val icon = getDrawable(android.R.drawable.ic_menu_delete)?.mutate()
            icon?.setBounds(0, 0, dp(26), dp(26))
            icon?.setTint(Color.WHITE)
            setCompoundDrawables(null, icon, null, null)
            background = GradientDrawable().apply {
                setColor(0xff60261e.toInt())
                cornerRadius = dp(24).toFloat()
            }
        }
        trash = target
        val params = overlayParams(dp(108), dp(70)).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            y = dp(28)
            flags = flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
        }
        if (!attach(target, params)) {
            trash = null
            return
        }
        if (ValueAnimator.areAnimatorsEnabled()) {
            target.translationY = dp(16).toFloat()
            target.alpha = 0f
            target.animate().translationY(0f).alpha(1f).setDuration(160).start()
        }
    }

    private fun clearTrash() {
        trash?.animate()?.cancel()
        removeView(trash)
        trash = null
    }

    private fun isOverTrash(x: Float, y: Float): Boolean {
        val target = trash ?: return false
        val point = IntArray(2)
        target.getLocationOnScreen(point)
        val padding = dp(18)
        return target.width > 0 && x >= point[0] - padding && x <= point[0] + target.width + padding &&
            y >= point[1] - padding && y <= point[1] + target.height + padding
    }

    private fun overlayParams(width: Int, height: Int) =
        WindowManager.LayoutParams(
            width, height,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        )

    private fun makeDraggable(view: View, params: WindowManager.LayoutParams) {
        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        var dragging = false
        var hovering = false
        val slop = ViewConfiguration.get(this).scaledTouchSlop
        view.setOnTouchListener { v, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    undockFromCorner()
                    startX = params.x; startY = params.y
                    touchX = e.rawX; touchY = e.rawY
                    dragging = false; hovering = false
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = e.rawX - touchX
                    val dy = e.rawY - touchY
                    if (!dragging && hypot(dx, dy) >= slop) {
                        dragging = true
                        showTrash()
                    }
                    if (!dragging) return@setOnTouchListener true
                    val metrics = resources.displayMetrics
                    params.x = (startX - dx.toInt()).coerceIn(0, (metrics.widthPixels - v.width).coerceAtLeast(0))
                    params.y = (startY + dy.toInt()).coerceIn(0, (metrics.heightPixels - v.height - dp(24)).coerceAtLeast(0))
                    windowManager.updateViewLayout(v, params)
                    val over = isOverTrash(e.rawX, e.rawY)
                    if (over != hovering) {
                        hovering = over
                        val scale = if (over) 1.1f else 1f
                        trash?.scaleX = scale
                        trash?.scaleY = scale
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!dragging) v.performClick()
                    else if (isOverTrash(e.rawX, e.rawY)) dismissBubble()
                    else scheduleIdleDock()
                    clearTrash()
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    clearTrash()
                    scheduleIdleDock()
                    true
                }
                else -> false
            }
        }
    }

    private fun removeView(v: View?) {
        if (v != null) runCatching { windowManager.removeView(v) }
    }

    private fun attach(view: View, params: WindowManager.LayoutParams): Boolean = try {
        windowManager.addView(view, params)
        true
    } catch (_: WindowManager.BadTokenException) {
        false
    } catch (_: SecurityException) {
        false
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    companion object {
        const val ACTION_ALERT = "suraksha.ALERT"
        private const val ACTION_SHOW = "suraksha.SHOW"
        private const val ACTION_STATE = "suraksha.STATE"
        private const val ACTION_VOICE_LEVEL = "suraksha.VOICE_LEVEL"
        private const val ACTION_WAKE_WORD = "suraksha.WAKE_WORD"
        private const val EXTRA_STATE = "state"
        private const val EXTRA_VOICE_LEVEL = "voice_level"
        private const val EXTRA_WAKE_ENABLED = "wake_enabled"
        @Volatile var visible = false
            private set
        const val EXTRA_LEVEL = "level"
        const val EXTRA_HEADLINE = "headline"
        const val EXTRA_ACTION = "action"
        const val EXTRA_SPEAK = "speak"
        private const val CHANNEL_SERVICE = "suraksha_service"
        private const val CHANNEL_ALERTS = "suraksha_alerts"
        private const val NOTIF_ID = 1930
        private const val NOTIF_ALERT_ID = 1931

        fun botName(context: Context): String =
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE)
                .getString("bot_name", "Suraksha")?.takeIf { it.isNotBlank() } ?: "Suraksha"

        fun setBotName(context: Context, name: String) {
            val clean = name.trim().take(24).ifEmpty { "Suraksha" }
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE).edit()
                .putString("bot_name", clean).apply()
        }

        fun wakeEnabled(context: Context): Boolean =
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE)
                .getBoolean("wake_word_enabled", false)

        fun setWakeWordEnabled(context: Context, enabled: Boolean) {
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE).edit()
                .putBoolean("wake_word_enabled", enabled).apply()
            if (visible) {
                val i = Intent(context, ShieldOverlayService::class.java)
                    .setAction(ACTION_WAKE_WORD)
                    .putExtra(EXTRA_WAKE_ENABLED, enabled)
                runCatching { context.startService(i) }
            }
        }

        fun start(context: Context) {
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE).edit()
                .putBoolean("overlay_visible", true).apply()
            context.startForegroundService(
                Intent(context, ShieldOverlayService::class.java).setAction(ACTION_SHOW))
        }

        fun alert(
            context: Context,
            level: String,
            headline: String,
            action: String,
            speak: Boolean,
        ) {
            val i = Intent(context, ShieldOverlayService::class.java).apply {
                this.action = ACTION_ALERT
                putExtra(EXTRA_LEVEL, level)
                putExtra(EXTRA_HEADLINE, headline)
                putExtra(EXTRA_ACTION, action)
                putExtra(EXTRA_SPEAK, speak)
            }
            try {
                context.startForegroundService(i)
            } catch (_: IllegalStateException) {
                val manager = context.getSystemService(NotificationManager::class.java)
                manager.createNotificationChannel(NotificationChannel(
                    CHANNEL_ALERTS, "Suraksha warnings", NotificationManager.IMPORTANCE_HIGH))
                val open = PendingIntent.getActivity(context, 1,
                    Intent(context, MainActivity::class.java), PendingIntent.FLAG_IMMUTABLE)
                manager.notify(NOTIF_ALERT_ID, Notification.Builder(context, CHANNEL_ALERTS)
                    .setSmallIcon(android.R.drawable.ic_dialog_alert)
                    .setContentTitle(headline).setContentText(action).setContentIntent(open)
                    .setAutoCancel(true).build())
                if (speak) {
                    HindiVoice.init(context)
                    HindiVoice.speak("$headline. $action", ShieldLanguage.voiceLocale(context))
                }
            }
        }

        fun setState(context: Context, state: String) {
            if (!visible) return
            val i = Intent(context, ShieldOverlayService::class.java)
                .setAction(ACTION_STATE)
                .putExtra(EXTRA_STATE, state)
            runCatching { context.startService(i) }
        }

        fun setListening(context: Context, isListening: Boolean) {
            setState(context, if (isListening) "listening" else "normal")
        }

        fun setVoiceLevel(context: Context, level: Float) {
            if (!visible) return
            val i = Intent(context, ShieldOverlayService::class.java)
                .setAction(ACTION_VOICE_LEVEL)
                .putExtra(EXTRA_VOICE_LEVEL, level.coerceIn(0f, 1f))
            runCatching { context.startService(i) }
        }

        fun stop(context: Context) {
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE).edit()
                .putBoolean("overlay_visible", false).apply()
            context.stopService(Intent(context, ShieldOverlayService::class.java))
        }
    }
}

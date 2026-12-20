package com.surakshaup.app.suraksha_up

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.animation.ValueAnimator
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.GradientDrawable
import android.net.Uri
import android.os.Build
import android.os.IBinder
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.provider.Settings
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.hypot

/**
 * Floating shield overlay (Feature 1).
 *
 * A native view drawn with WindowManager TYPE_APPLICATION_OVERLAY so it
 * floats over other apps and survives the Flutter UI being backgrounded.
 * Solid colours, shield identity, Hindi-first, large touch targets —
 * matching lib/suraksha/shield_widget.dart.
 *
 * Fallback: if overlay permission is missing, alerts are delivered as a
 * high-priority notification + Hindi TTS instead (see showFallback).
 * Some banking apps block overlays on their own screens; the
 * notification/voice path is the safety net there. See NOTES.md.
 */
class ShieldOverlayService : Service() {

    private lateinit var windowManager: WindowManager
    private var bubble: ShieldMascot? = null
    private var trash: TextView? = null
    private var dismissedView: ShieldMascot? = null
    private var panel: LinearLayout? = null
    private var level: String = "green"
    private var headline: String = ""
    private var action: String = ""

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        windowManager = getSystemService(WINDOW_SERVICE) as WindowManager
        HindiVoice.init(this)
        startForeground(NOTIF_ID, buildServiceNotification())
        if (Settings.canDrawOverlays(this) && bubbleEnabled()) showBubble()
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
                    showFallbackNotification()
                }
                if (speak && level != "green") {
                    HindiVoice.speak("$headline. $action", ShieldLanguage.voiceLocale(this))
                    vibrate()
                }
            }
            ACTION_SHOW -> if (bubble == null && Settings.canDrawOverlays(this)) showBubble()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        bubble?.animate()?.cancel()
        removeView(bubble); bubble = null; visible = false
        dismissedView?.animate()?.cancel()
        removeView(dismissedView); dismissedView = null
        removeView(panel); panel = null
        removeView(trash); trash = null
        super.onDestroy()
    }

    // --- Bubble -------------------------------------------------------

    private fun showBubble() {
        val tv = ShieldMascot(this).apply {
            isFocusable = true
            elevation = dp(4).toFloat()
            setOnClickListener { if (panel == null) showPanel() else hidePanel() }
        }
        bubble = tv
        paintBubble()
        val params = overlayParams(width = dp(64), height = dp(64)).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(8); y = dp(160)
        }
        makeDraggable(tv, params)
        if (attach(tv, params)) visible = true else bubble = null
    }

    private fun paintBubble() {
        val tv = bubble ?: return
        tv.signal = level
        tv.contentDescription = when (level) {
            "red" -> copy("Shield: possible scam", "ढाल: धोखे की आशंका", "Shield: dhokhe ki aashanka")
            "yellow" -> copy("Shield: caution", "ढाल: सावधान", "Shield: saavdhan")
            else -> copy("Shield controls", "ढाल के विकल्प", "Shield ke options")
        }
        if (level != "green" && ValueAnimator.areAnimatorsEnabled()) {
            tv.animate().scaleX(1.1f).scaleY(1.1f).setDuration(140).withEndAction {
                tv.animate().scaleX(1f).scaleY(1f).setDuration(160).start()
            }.start()
        }
    }

    // --- Expanded panel ----------------------------------------------

    private fun showPanel() {
        hidePanel()
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            background = GradientDrawable().apply {
                setColor(Color.parseColor("#F6FBF6"))
                cornerRadius = dp(24).toFloat()
            }
            setPadding(dp(16), dp(16), dp(16), dp(16))
        }
        // Saffron accent rule.
        root.addView(View(this).apply {
            setBackgroundColor(Color.parseColor("#E87722"))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(5))
        })
        root.addView(TextView(this).apply {
            text = copy("Keep the shield on screen?", "ढाल स्क्रीन पर रखें?", "Shield screen par rakhein?")
            textSize = 24f
            setTextColor(Color.parseColor("#1A1A14"))
            setPadding(0, dp(12), 0, dp(4))
        })
        if (action.isNotEmpty()) {
            root.addView(TextView(this).apply {
                text = "$headline\n$action"
                textSize = 19f
                setTextColor(Color.parseColor("#1A1A14"))
                setPadding(0, 0, 0, dp(12))
            })
        }
        root.addView(Button(this).apply {
            text = copy("Call 1930", "1930 पर कॉल करें", "1930 par call karein")
            textSize = 20f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#B3261E"))
            minHeight = dp(64)
            setOnClickListener { dial1930() }
        })
        root.addView(Button(this).apply {
            text = copy("Open Suraksha UP", "सुरक्षा UP खोलें", "Suraksha UP kholein")
            textSize = 20f
            setTextColor(Color.parseColor("#14532D"))
            minHeight = dp(64)
            setOnClickListener { hidePanel(); openApp() }
        })
        root.addView(Button(this).apply {
            text = copy("Keep on screen", "स्क्रीन पर रखें", "Screen par rakhein")
            textSize = 17f
            minHeight = dp(56)
            setOnClickListener { hidePanel() }
        })
        root.addView(Button(this).apply {
            text = copy("Hide floating shield", "तैरती ढाल छिपाएँ", "Floating shield chhupayein")
            textSize = 17f
            minHeight = dp(56)
            setOnClickListener { dismissBubble() }
        })
        panel = root
        val params = overlayParams(
            width = minOf(resources.displayMetrics.widthPixels - dp(24), dp(440)),
            height = WindowManager.LayoutParams.WRAP_CONTENT,
        ).apply {
            gravity = Gravity.BOTTOM or Gravity.CENTER_HORIZONTAL
            x = 0; y = dp(24)
        }
        if (!attach(root, params)) panel = null
    }

    private fun hidePanel() {
        removeView(panel); panel = null
    }

    // --- Fallback: notification + voice -------------------------------

    private fun showFallbackNotification() {
        val nm = getSystemService(NotificationManager::class.java)
        ensureChannel(nm)
        val open = PendingIntent.getActivity(
            this, 1,
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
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
            .setContentText(copy("On-device shield service", "फ़ोन पर चल रही ढाल", "Phone par chal rahi shield"))
            .setOngoing(true)
            .build()
    }

    private fun ensureChannel(nm: NotificationManager) {
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_SERVICE, "Suraksha shield",
                NotificationManager.IMPORTANCE_LOW))
        nm.createNotificationChannel(
            NotificationChannel(
                CHANNEL_ALERTS, "Suraksha warnings",
                NotificationManager.IMPORTANCE_HIGH))
    }

    // --- Helpers --------------------------------------------------------

    private fun dial1930() {
        startActivity(
            Intent(Intent.ACTION_DIAL, Uri.parse("tel:1930"))
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private fun openApp() {
        startActivity(
            Intent(this, MainActivity::class.java)
                .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
    }

    private fun vibrate() {
        val pattern = when (level) {
            "red" -> longArrayOf(0, 400, 150, 400, 150, 400)
            "yellow" -> longArrayOf(0, 200)
            else -> return
        }
        val vibrator: Vibrator = if (Build.VERSION.SDK_INT >= 31) {
            (getSystemService(VIBRATOR_MANAGER_SERVICE) as VibratorManager)
                .defaultVibrator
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
        hidePanel()
        clearTrash()
        val view = bubble ?: return
        bubble = null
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
                        hidePanel()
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
                    clearTrash()
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    clearTrash()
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
                // Android may block a foreground-service launch from the background.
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

        fun stop(context: Context) {
            context.getSharedPreferences("suraksha_native", Context.MODE_PRIVATE).edit()
                .putBoolean("overlay_visible", false).apply()
            context.stopService(Intent(context, ShieldOverlayService::class.java))
        }
    }
}

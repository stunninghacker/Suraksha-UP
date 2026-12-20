package com.surakshaup.app.suraksha_up

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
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
import android.view.WindowManager
import android.widget.Button
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs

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
    private var bubble: TextView? = null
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
        if (Settings.canDrawOverlays(this)) showBubble()
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        when (intent?.action) {
            ACTION_ALERT -> {
                level = intent.getStringExtra(EXTRA_LEVEL) ?: "green"
                headline = intent.getStringExtra(EXTRA_HEADLINE) ?: ""
                action = intent.getStringExtra(EXTRA_ACTION) ?: ""
                val speak = intent.getBooleanExtra(EXTRA_SPEAK, false)
                if (Settings.canDrawOverlays(this)) {
                    if (bubble == null) showBubble() else paintBubble()
                    if (level != "green") showPanel()
                } else {
                    showFallbackNotification()
                }
                if (speak && level != "green") {
                    HindiVoice.speak("$headline. $action")
                    vibrate()
                }
            }
            ACTION_STOP -> stopSelf()
        }
        return START_STICKY
    }

    override fun onDestroy() {
        removeView(bubble); bubble = null
        removeView(panel); panel = null
        super.onDestroy()
    }

    // --- Bubble -------------------------------------------------------

    private fun showBubble() {
        val tv = TextView(this).apply {
            gravity = Gravity.CENTER
            textSize = 15f
            setTextColor(Color.WHITE)
            setOnClickListener { if (panel == null) showPanel() else hidePanel() }
        }
        bubble = tv
        paintBubble()
        val params = overlayParams(width = dp(84), height = dp(84)).apply {
            gravity = Gravity.TOP or Gravity.END
            x = dp(8); y = dp(160)
        }
        makeDraggable(tv, params)
        windowManager.addView(tv, params)
    }

    private fun paintBubble() {
        val tv = bubble ?: return
        tv.text = when (level) {
            "red" -> "🛡\nखतरा"
            "yellow" -> "🛡\nसावधान"
            else -> "🛡\nसुरक्षित"
        }
        tv.background = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            // Qualified: unqualified `level` here is Drawable.level (Int),
            // which shadows this service's String level and breaks compile.
            setColor(colorFor(this@ShieldOverlayService.level))
            setStroke(dp(3), Color.WHITE)
        }
    }

    // --- Expanded panel ----------------------------------------------

    private fun showPanel() {
        hidePanel()
        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#FAF6EE"))
            setPadding(dp(16), dp(16), dp(16), dp(16))
        }
        // Saffron accent rule.
        root.addView(View(this).apply {
            setBackgroundColor(Color.parseColor("#E87722"))
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT, dp(5))
        })
        root.addView(TextView(this).apply {
            text = if (level == "green") "आप सुरक्षित हैं" else headline
            textSize = 24f
            setTextColor(Color.parseColor("#1A1A14"))
            setPadding(0, dp(12), 0, dp(4))
        })
        if (action.isNotEmpty()) {
            root.addView(TextView(this).apply {
                text = action
                textSize = 19f
                setTextColor(Color.parseColor("#1A1A14"))
                setPadding(0, 0, 0, dp(12))
            })
        }
        root.addView(Button(this).apply {
            text = "1930 पर कॉल करें"
            textSize = 20f
            setTextColor(Color.WHITE)
            setBackgroundColor(Color.parseColor("#B3261E"))
            minHeight = dp(64)
            setOnClickListener { dial1930() }
        })
        root.addView(Button(this).apply {
            text = "परिवार को बताएं"
            textSize = 20f
            setTextColor(Color.parseColor("#14532D"))
            minHeight = dp(64)
            setOnClickListener {
                // Family alert wiring lands with Feature 6; for now open
                // the app so the user reaches the family screen.
                openApp()
            }
        })
        root.addView(Button(this).apply {
            text = "बंद करें"
            textSize = 17f
            minHeight = dp(56)
            setOnClickListener { hidePanel() }
        })
        panel = root
        val params = overlayParams(
            width = WindowManager.LayoutParams.MATCH_PARENT,
            height = WindowManager.LayoutParams.WRAP_CONTENT,
        ).apply {
            gravity = Gravity.BOTTOM
            x = 0; y = dp(24)
        }
        windowManager.addView(root, params)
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
            .setContentTitle(if (headline.isEmpty()) "सुरक्षा UP" else headline)
            .setContentText(action)
            .setStyle(Notification.BigTextStyle().bigText("$headline\n$action"))
            .setPriority(Notification.PRIORITY_HIGH)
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
            .setContentTitle("सुरक्षा UP चालू है")
            .setContentText("ढाल आपकी सुरक्षा कर रही है")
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

    private fun colorFor(l: String): Int = when (l) {
        "red" -> Color.parseColor("#B3261E")
        "yellow" -> Color.parseColor("#B7791F")
        else -> Color.parseColor("#1E7A34")
    }

    private fun overlayParams(width: Int, height: Int) =
        WindowManager.LayoutParams(
            width, height,
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE,
            PixelFormat.TRANSLUCENT,
        )

    private fun makeDraggable(view: View, params: WindowManager.LayoutParams) {
        var startX = 0; var startY = 0
        var touchX = 0f; var touchY = 0f
        view.setOnTouchListener { v, e ->
            when (e.action) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x; startY = params.y
                    touchX = e.rawX; touchY = e.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    params.x = startX - (e.rawX - touchX).toInt()
                    params.y = startY + (e.rawY - touchY).toInt()
                    windowManager.updateViewLayout(v, params)
                    true
                }
                MotionEvent.ACTION_UP -> {
                    // Treat near-stationary touch as a tap.
                    if (abs(e.rawX - touchX) < 12 && abs(e.rawY - touchY) < 12) {
                        v.performClick()
                    }
                    true
                }
                else -> false
            }
        }
    }

    private fun removeView(v: View?) {
        if (v != null) runCatching { windowManager.removeView(v) }
    }

    private fun dp(v: Int): Int = (v * resources.displayMetrics.density).toInt()

    companion object {
        const val ACTION_ALERT = "suraksha.ALERT"
        const val ACTION_STOP = "suraksha.STOP"
        const val EXTRA_LEVEL = "level"
        const val EXTRA_HEADLINE = "headline"
        const val EXTRA_ACTION = "action"
        const val EXTRA_SPEAK = "speak"
        private const val CHANNEL_SERVICE = "suraksha_service"
        private const val CHANNEL_ALERTS = "suraksha_alerts"
        private const val NOTIF_ID = 1930
        private const val NOTIF_ALERT_ID = 1931

        fun start(context: Context) {
            context.startForegroundService(
                Intent(context, ShieldOverlayService::class.java))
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
            context.startForegroundService(i)
        }

        fun stop(context: Context) {
            context.startService(
                Intent(context, ShieldOverlayService::class.java)
                    .setAction(ACTION_STOP))
        }
    }
}

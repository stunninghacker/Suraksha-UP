package com.surakshaup.app.suraksha_up

import android.app.Notification
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import android.telephony.TelephonyManager

/**
 * Feature 2 — notification guard (native side).
 *
 * Forwards each notification to Dart (NotificationBridge) where the
 * full ScamEngine scores it. Notification text is processed in memory
 * only: never stored, never logged, never transmitted. There is no
 * INTERNET permission in this app at all.
 *
 * If the Flutter engine is dead (app swiped away), a small native
 * keyword fallback still raises the shield for the clearest traps
 * (digital arrest, OTP demand, APK, screen-share). This is a safety
 * net, not a second rule engine — full scoring resumes in Dart.
 *
 * Call state: we check TelephonyManager call state only. Call audio
 * is never accessed; Android does not allow it and we do not try.
 */
class SurakshaNotificationListener : NotificationListenerService() {

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        val status = sbn ?: return
        if (status.packageName == packageName) return // our own notifications
        val extras = status.notification?.extras ?: return
        val title = extras.getCharSequence(Notification.EXTRA_TITLE)
            ?.toString() ?: ""
        val text = extras.getCharSequence(Notification.EXTRA_TEXT)
            ?.toString() ?: ""
        val bigText = extras.getCharSequence(Notification.EXTRA_BIG_TEXT)
            ?.toString() ?: ""
        val body = if (bigText.length > text.length) bigText else text
        if (title.isBlank() && body.isBlank()) return

        val duringCall = isCallActive()

        if (NotificationBridge.sink != null) {
            NotificationBridge.post(
                mapOf(
                    "packageName" to status.packageName,
                    "sender" to title,
                    "title" to title,
                    "body" to body,
                    "duringCall" to duringCall,
                    "atMillis" to status.postTime,
                ))
        } else {
            nativeFallback(title, body, duringCall)
        }
    }

    private fun isCallActive(): Boolean {
        return try {
            val tm = getSystemService(TelephonyManager::class.java)
            @Suppress("DEPRECATION")
            tm.callState != TelephonyManager.CALL_STATE_IDLE
        } catch (e: SecurityException) {
            false
        }
    }

    /** Clearest-trap keywords only. Mirrors the Dart red rules loosely. */
    private fun nativeFallback(title: String, body: String, duringCall: Boolean) {
        val t = "$title $body".lowercase()
        val arrest = "digital arrest" in t || "डिजिटल अरेस्ट" in t ||
            "गिरफ्तार" in t || "वारंट" in t || "arrest warrant" in t ||
            "मनी लॉन्ड्रिंग" in t
        val remote = "anydesk" in t || "एनीडेस्क" in t ||
            "teamviewer" in t || "टीमव्यूअर" in t ||
            "screen share" in t || "स्क्रीन शेयर" in t
        val hasAdvisory = "never share" in t || "do not share" in t ||
            "don't share" in t ||
            Regex("""(^|[\s,।.!?;:])(मत|न)\s+(बता|दें|दे|साझा|शेयर)""").containsMatchIn(t) ||
            "साझा न कर" in t || "शेयर न कर" in t
        val otpKeyword = "otp" in t || "ओटीपी" in t
        val otpAsk = "share" in t || "batao" in t || "बताओ" in t ||
            "बताएं" in t || "बताएँ" in t || "send" in t || "भेज" in t
        val otpDemand = !hasAdvisory && otpKeyword && otpAsk
        val threatOrPayment = "खाता बंद" in t || "खाता ब्लॉक" in t ||
            "पैसे भेज" in t || "पैसे ट्रांसफर" in t ||
            ("बिजली" in t && ("काट" in t || "बंद" in t)) ||
            ("चालान" in t && ("भर" in t || "जमा" in t || "भुगतान" in t))
        val apk = ".apk" in t
        val level = when {
            arrest || remote || (duringCall && (otpDemand || apk || threatOrPayment)) -> "red"
            otpDemand || apk || threatOrPayment -> "yellow"
            else -> return
        }
        ShieldOverlayService.alert(
            this,
            level = level,
            headline = if (level == "red")
                ShieldLanguage.text(this, "Possible scam", "धोखे की आशंका", "Dhokhe ki aashanka")
            else ShieldLanguage.text(this, "Use caution", "सावधान रहें", "Saavdhan rahein"),
            action = ShieldLanguage.text(this,
                "Do not share OTPs, PINs or money. Hang up and talk to someone you trust.",
                "OTP, PIN या पैसे न दें। कॉल बंद करके किसी भरोसेमंद व्यक्ति से बात करें।",
                "OTP, PIN ya paise na dein. Call kaat kar kisi bharosemand vyakti se baat karein."),
            speak = true,
        )
    }
}

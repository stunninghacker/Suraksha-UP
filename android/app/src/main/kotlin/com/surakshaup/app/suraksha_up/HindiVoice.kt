package com.surakshaup.app.suraksha_up

import android.content.Context
import android.speech.tts.TextToSpeech
import java.util.Locale

/**
 * On-device Hindi text-to-speech (hi-IN).
 *
 * Warnings are spoken because the primary user may not read. TTS runs
 * on the phone's built-in engine; no network, no account. If the Hindi
 * voice pack is missing we fall back to the default locale rather than
 * staying silent — a warning in the wrong accent beats no warning.
 */
object HindiVoice {
    private var tts: TextToSpeech? = null
    private var ready = false
    private var pending: String? = null

    fun init(context: Context) {
        if (tts != null) return
        tts = TextToSpeech(context.applicationContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                val result = tts?.setLanguage(Locale("hi", "IN"))
                if (result == TextToSpeech.LANG_MISSING_DATA ||
                    result == TextToSpeech.LANG_NOT_SUPPORTED
                ) {
                    tts?.language = Locale.getDefault()
                }
                tts?.setSpeechRate(0.92f) // slightly slow: elderly listeners
                ready = true
                pending?.let { speak(it) }
                pending = null
            }
        }
    }

    fun speak(text: String) {
        if (text.isBlank()) return
        if (!ready) {
            pending = text
            return
        }
        tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "suraksha-warning")
    }

    fun shutdown() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        ready = false
    }
}

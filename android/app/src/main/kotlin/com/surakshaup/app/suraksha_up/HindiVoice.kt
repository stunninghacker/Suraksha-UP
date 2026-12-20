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
    private var pending: Pair<String, String>? = null
    private var failed = false

    fun init(context: Context) {
        if (tts != null) return
        failed = false
        tts = TextToSpeech(context.applicationContext) { status ->
            if (status == TextToSpeech.SUCCESS) {
                tts?.setSpeechRate(0.92f) // slightly slow: elderly listeners
                ready = true
                pending?.let { (text, tag) -> speak(text, tag) }
            } else failed = true
            pending = null
        }
    }

    fun speak(text: String, tag: String = "hi-IN") {
        if (text.isBlank() || failed) return
        if (!ready) {
            pending = text to tag
            return
        }
        val engine = tts ?: return
        val requested = Locale.forLanguageTag(tag)
        val voices = engine.voices.orEmpty().filter {
            !it.isNetworkConnectionRequired && TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features
        }
        val voice = voices.firstOrNull { it.locale == requested }
            ?: voices.firstOrNull { it.locale.language == requested.language }
            ?: voices.firstOrNull { it.locale.language == Locale.getDefault().language }
            ?: voices.firstOrNull() ?: return
        if (engine.setVoice(voice) == TextToSpeech.SUCCESS) {
            engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "suraksha-warning")
        }
    }

    fun shutdown() {
        tts?.stop()
        tts?.shutdown()
        tts = null
        ready = false
        pending = null
    }
}

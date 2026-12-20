package com.surakshaup.app.suraksha_up

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import java.util.Locale

/** Offline voice playback shared by the warning service and the foreground guide. */
object HindiVoice {
    private data class Request(val text: String, val tag: String, val finished: ((Boolean) -> Unit)?)

    private val main = Handler(Looper.getMainLooper())
    private var tts: TextToSpeech? = null
    private var ready = false
    private var failed = false
    private var pending: Request? = null
    private var active: Pair<String, (Boolean) -> Unit>? = null
    private var sequence = 0L

    fun init(context: Context) {
        if (tts != null) return
        tts = TextToSpeech(context.applicationContext) { status ->
            main.post {
                val request = pending
                pending = null
                val engine = tts
                if (status == TextToSpeech.SUCCESS && engine != null) {
                    engine.setSpeechRate(.92f)
                    engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(id: String?) = Unit
                        override fun onDone(id: String?) { main.post { settle(id, true) } }
                        @Deprecated("Android compatibility callback")
                        override fun onError(id: String?) { main.post { settle(id, false) } }
                        override fun onStop(id: String?, interrupted: Boolean) {
                            main.post { settle(id, false) }
                        }
                    })
                    ready = true
                    request?.let(::play)
                } else {
                    failed = true
                    request?.finished?.invoke(false)
                }
            }
        }
    }

    fun speak(text: String, tag: String = "hi-IN", finished: ((Boolean) -> Unit)? = null) {
        if (text.isBlank() || failed) {
            finished?.invoke(false)
            return
        }
        val request = Request(text.take(TextToSpeech.getMaxSpeechInputLength()), tag, finished)
        if (!ready) {
            pending?.finished?.invoke(false)
            pending = request
        } else play(request)
    }

    private fun play(request: Request) {
        val engine = tts
        val requested = Locale.forLanguageTag(request.tag)
        val voices = engine?.voices.orEmpty().filter {
            !it.isNetworkConnectionRequired && TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED !in it.features
        }
        val voice = voices.firstOrNull { it.locale == requested }
            ?: voices.firstOrNull { it.locale.language == requested.language }
            ?: voices.firstOrNull { it.locale.language == Locale.getDefault().language }
            ?: voices.firstOrNull()
        if (engine == null || voice == null || engine.setVoice(voice) != TextToSpeech.SUCCESS) {
            request.finished?.invoke(false)
            return
        }
        settle(active?.first, false)
        val id = "suraksha-${++sequence}"
        request.finished?.let { active = id to it }
        if (engine.speak(request.text, TextToSpeech.QUEUE_FLUSH, null, id) != TextToSpeech.SUCCESS) {
            settle(id, false)
        }
    }

    private fun settle(id: String?, success: Boolean) {
        val current = active ?: return
        if (current.first != id) return
        active = null
        current.second(success)
    }

    fun stopGuide() {
        if (pending?.finished != null) {
            val request = pending
            pending = null
            request?.finished?.invoke(false)
        }
        if (active != null) {
            val id = active?.first
            settle(id, false)
            tts?.stop()
        }
    }
}

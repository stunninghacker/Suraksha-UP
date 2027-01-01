package com.surakshaup.app.suraksha_up

import android.content.Context
import android.os.Handler
import android.os.Looper
import org.json.JSONObject
import org.vosk.Model
import org.vosk.Recognizer
import org.vosk.android.RecognitionListener
import org.vosk.android.SpeechService
import org.vosk.android.StorageService
import java.io.IOException
import java.util.concurrent.Executors

/**
 * 100% offline quantized speech recognition & wake-word engine powered by Vosk.
 *
 * Uses raw AudioRecord via Vosk's SpeechService so it works reliably on every
 * Android phone — even when OEMs restrict background SpeechRecognizer or lack
 * Google's offline speech pack. If no Vosk model asset is bundled (e.g. a bare
 * debug build), [init] completes with ready=false and callers fall back cleanly.
 */
object VoskSpeechEngine {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    @Volatile
    var isReady = false
        private set

    private var loading = false
    private var model: Model? = null
    private var speechService: SpeechService? = null
    private var activeMode: String = "idle" // idle | wake | once
    private val readyWaiters = mutableListOf<(Boolean) -> Unit>()

    private fun hasBundledAsset(context: Context): Boolean = try {
        val entries = context.assets.list("vosk-model")
        entries != null && entries.isNotEmpty()
    } catch (_: IOException) {
        false
    }

    fun ensureReady(context: Context, callback: (Boolean) -> Unit) {
        if (isReady && model != null) {
            callback(true)
            return
        }
        if (!hasBundledAsset(context)) {
            callback(false)
            return
        }
        synchronized(this) {
            readyWaiters.add(callback)
            if (loading) return
            loading = true
        }
        val appContext = context.applicationContext
        ioExecutor.execute {
            StorageService.unpack(
                appContext,
                "vosk-model",
                "vosk-model",
                { unpackedModel ->
                    model = unpackedModel
                    isReady = true
                    notifyWaiters(true)
                },
                { _ ->
                    isReady = false
                    notifyWaiters(false)
                },
            )
        }
    }

    private fun notifyWaiters(ok: Boolean) {
        val waiters: List<(Boolean) -> Unit>
        synchronized(this) {
            loading = false
            waiters = readyWaiters.toList()
            readyWaiters.clear()
        }
        mainHandler.post {
            waiters.forEach { it(ok) }
        }
    }

    /** Starts continuous offline wake-word spotting for [botName]. */
    fun startWakeLoop(
        context: Context,
        botName: () -> String,
        onWake: (String?) -> Unit,
    ) {
        ensureReady(context) { ok ->
            if (!ok || model == null) return@ensureReady
            if (activeMode == "once") return@ensureReady
            stop()
            activeMode = "wake"
            runCatching {
                val rec = Recognizer(model, 16000.0f)
                val service = SpeechService(rec, 16000.0f)
                speechService = service
                var wokeThisUtterance = false
                service.startListening(object : RecognitionListener {
                    override fun onPartialResult(hypothesis: String?) {
                        if (wokeThisUtterance || activeMode != "wake") return
                        val partial = extractField(hypothesis, "partial")
                        if (matchesWake(partial, botName())) {
                            wokeThisUtterance = true
                            val cmd = stripWakeWord(partial, botName())
                            mainHandler.post {
                                stop()
                                onWake(cmd)
                            }
                        }
                    }

                    override fun onResult(hypothesis: String?) {
                        if (wokeThisUtterance || activeMode != "wake") {
                            wokeThisUtterance = false
                            return
                        }
                        val text = extractField(hypothesis, "text")
                        if (matchesWake(text, botName())) {
                            val cmd = stripWakeWord(text, botName())
                            mainHandler.post {
                                stop()
                                onWake(cmd)
                            }
                        }
                    }

                    override fun onFinalResult(hypothesis: String?) = Unit
                    override fun onError(exception: Exception?) {
                        mainHandler.post { stop() }
                    }

                    override fun onTimeout() {
                        mainHandler.post { stop() }
                    }
                })
            }.onFailure {
                activeMode = "idle"
                speechService = null
            }
        }
    }

    /** Single-utterance offline STT with timeout. */
    fun listenOnce(
        context: Context,
        timeoutMs: Long = 12000L,
        onResult: (String?) -> Unit,
        onError: (String) -> Unit,
    ) {
        ensureReady(context) { ok ->
            if (!ok || model == null) {
                onError("vosk_unavailable")
                return@ensureReady
            }
            stop()
            activeMode = "once"
            var settled = false
            var latestPartial = ""

            fun settle(text: String?, err: String?) {
                if (settled) return
                settled = true
                stop()
                mainHandler.post {
                    if (err != null) onError(err) else onResult(text)
                }
            }

            mainHandler.postDelayed({
                if (!settled && activeMode == "once") {
                    settle(latestPartial.ifBlank { null }, null)
                }
            }, timeoutMs)

            runCatching {
                val rec = Recognizer(model, 16000.0f)
                val service = SpeechService(rec, 16000.0f)
                speechService = service
                service.startListening(object : RecognitionListener {
                    override fun onPartialResult(hypothesis: String?) {
                        val p = extractField(hypothesis, "partial")
                        if (p.isNotBlank()) latestPartial = p
                    }

                    override fun onResult(hypothesis: String?) {
                        val text = extractField(hypothesis, "text")
                        if (text.isNotBlank()) {
                            settle(text, null)
                        }
                    }

                    override fun onFinalResult(hypothesis: String?) {
                        val text = extractField(hypothesis, "text").ifBlank { latestPartial }
                        settle(text.ifBlank { null }, null)
                    }

                    override fun onError(exception: Exception?) {
                        settle(null, exception?.message ?: "vosk_error")
                    }

                    override fun onTimeout() {
                        settle(latestPartial.ifBlank { null }, null)
                    }
                }, timeoutMs.toInt())
            }.onFailure {
                settle(null, it.message ?: "vosk_start_failed")
            }
        }
    }

    fun stop() {
        activeMode = "idle"
        val current = speechService
        speechService = null
        runCatching {
            current?.stop()
            current?.shutdown()
        }
    }

    private fun extractField(json: String?, key: String): String {
        if (json.isNullOrBlank()) return ""
        return runCatching { JSONObject(json).optString(key, "").trim() }.getOrDefault("")
    }

    fun matchesWake(spoken: String, botName: String): Boolean {
        val target = botName.trim().lowercase()
        if (target.isEmpty() || spoken.isBlank()) return false
        val low = spoken.lowercase()
        if (target in low) return true
        return when (target) {
            "suraksha" -> "सुरक्षा" in low || "suraksha" in low || "suraksh" in low || "sura" in low
            "saathi" -> "साथी" in low || "saathi" in low || "sathi" in low
            "raksha" -> "रक्षा" in low || "raksha" in low
            "kavach" -> "कवच" in low || "kavach" in low
            else -> false
        }
    }

    private fun stripWakeWord(spoken: String, botName: String): String? {
        val clean = spoken.replace(Regex(Regex.escape(botName.trim()), RegexOption.IGNORE_CASE), "")
            .trim(' ', ',', '.', '!')
        return clean.ifBlank { null }
    }
}

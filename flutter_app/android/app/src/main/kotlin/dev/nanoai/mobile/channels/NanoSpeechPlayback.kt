package dev.nanoai.mobile.channels

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.util.Log
import io.flutter.plugin.common.MethodChannel

/** Posee la cola TTS. Android confirma el último bloque antes de devolver el turno a Dart. */
internal class NanoSpeechPlayback(private val context: Context) {
    private data class Request(
        val chunks: List<String>,
        val result: MethodChannel.Result,
        val awaitEnd: Boolean,
        val onlineVoice: Boolean,
        var onlineSelected: Boolean = false,
        var started: Boolean = false,
        val remaining: MutableSet<String> = mutableSetOf(),
    )

    private val main = Handler(Looper.getMainLooper())
    private val voice = NanoSpanishSpeechVoice(context)
    private val packages = listOf("com.google.android.tts", "com.android.tts", null)
    private var engine: TextToSpeech? = null
    private var request: Request? = null
    private var ready = false
    private var closed = false
    private var utterance = 0L

    val isSpeaking: Boolean get() = engine?.isSpeaking == true

    /** El modo heredado confirma admisión; el modo conversación confirma fin de audio. */
    fun speak(text: String, awaitEnd: Boolean, onlineVoice: Boolean, result: MethodChannel.Result) {
        val chunks = NanoSpokenText.chunks(NanoSpokenText.clean(text))
        if (closed || chunks.isEmpty()) {
            result.success(false)
            return
        }
        stop()
        request = Request(chunks, result, awaitEnd, onlineVoice)
        when {
            ready -> play()
            engine == null -> initialize(0)
        }
    }

    /** Separa la inicialización asíncrona de una locución que puede cancelarse. */
    private fun initialize(index: Int) {
        if (index >= packages.size) {
            finish(false)
            return
        }
        try {
            engine = TextToSpeech(context, { status ->
                main.post {
                    if (closed) return@post
                    val initialized = engine ?: return@post
                    if (status == TextToSpeech.SUCCESS) {
                        runCatching { voice.configure(initialized) }
                        initialized.setOnUtteranceProgressListener(progress)
                        ready = true
                        play()
                    } else {
                        initialized.shutdown()
                        engine = null
                        if (request != null) initialize(index + 1)
                    }
                }
            }, packages[index])
        } catch (_: RuntimeException) {
            engine = null
            initialize(index + 1)
        }
    }

    /** Registra cada bloque antes de encolarlo; un error invalida toda la locución. */
    private fun play(allowOnline: Boolean = request?.onlineVoice == true) {
        val active = request ?: return
        val tts = engine ?: return
        val selected = voice.select(tts, allowOnline)
        if (selected == null) {
            finish(false)
            return
        }
        active.onlineSelected = selected
        Log.d("NanoSpeech", "ttsVoiceOnline=$selected quality=${tts.voice?.quality}")
        for ((index, chunk) in active.chunks.withIndex()) {
            val id = "nano_tts_${++utterance}"
            if (active.awaitEnd) active.remaining.add(id)
            val mode = if (index == 0) TextToSpeech.QUEUE_FLUSH else TextToSpeech.QUEUE_ADD
            val accepted = runCatching { tts.speak(chunk, mode, null, id) }
                .getOrDefault(TextToSpeech.ERROR)
            if (accepted == TextToSpeech.ERROR) {
                if (index != 0 || !retryLocally(active)) stop()
                return
            }
        }
        if (!active.awaitEnd) finish(true)
    }

    private val progress = object : UtteranceProgressListener() {
        override fun onStart(id: String?) {
            main.post {
                val active = request ?: return@post
                if (id != null && id in active.remaining) active.started = true
            }
        }
        override fun onDone(id: String?) { complete(id, true) }
        @Deprecated("Android conserva esta firma abstracta.")
        override fun onError(id: String?) { complete(id, false) }
        override fun onError(id: String?, errorCode: Int) { complete(id, false) }
        override fun onStop(id: String?, interrupted: Boolean) { complete(id, false) }
    }

    /** Los callbacks tardíos de un audio cancelado no pueden completar otro. */
    private fun complete(id: String?, ok: Boolean) {
        main.post {
            val active = request ?: return@post
            if (id == null || !active.remaining.remove(id)) return@post
            if (!ok) {
                if (!retryLocally(active)) stop()
            }
            else if (active.remaining.isEmpty()) finish(true)
        }
    }

    /** Si la red falla antes de hablar, reintenta una vez con voz del teléfono. */
    private fun retryLocally(active: Request): Boolean {
        if (!active.onlineSelected || active.started) return false
        active.onlineSelected = false
        active.remaining.clear()
        engine?.stop()
        play(allowOnline = false)
        return true
    }

    private fun finish(ok: Boolean) {
        val active = request ?: return
        request = null
        if (active.awaitEnd) Log.d("NanoSpeech", "ttsCompleted=$ok")
        active.result.success(ok)
    }

    /** Detener la lectura no cancela el reconocedor ni la grabación de otros flujos. */
    fun stop() {
        finish(false)
        if (ready) engine?.stop()
    }

    fun close() {
        closed = true
        stop()
        engine?.shutdown()
        engine = null
        ready = false
    }
}

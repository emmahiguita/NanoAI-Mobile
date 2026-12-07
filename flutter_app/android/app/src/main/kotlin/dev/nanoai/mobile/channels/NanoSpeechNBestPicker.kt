package dev.nanoai.mobile.channels

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognitionService
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import java.text.Normalizer

/**
 * Configurador de intención STT y selector contextual N-Best para Android.
 *
 * QUÉ HACE:
 * Ordena los servicios de reconocimiento priorizando `com.google.android.tts` sobre `AiAi`
 * (que falla con `code=13` en español en Android 14–16), inyecta pistas `EXTRA_BIASING_STRINGS`
 * y selecciona la mejor hipótesis N-Best rescatando parciales más completos.
 *
 * CÓMO FUNCIONA:
 * Evita poner `null` antes de `GoogleTTSRecognitionService` porque en ROMs modernas `null`
 * delega en `AiAiSpeechRecognitionService` desperdiciando ~380ms al inicio del habla.
 *
 * POR QUÉ EXISTE:
 * Elimina el recorte de la primera sílaba ("Hola", "Abre") y mejora nombres propios (< 140 líneas).
 */
internal object NanoSpeechNBestPicker {
    fun buildIntent(
        language: String,
        biasingStrings: List<String>,
        completeSilenceMs: Int,
        possibleSilenceMs: Int,
    ): Intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
        putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
        putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
        putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_COMPLETE_SILENCE_LENGTH_MILLIS, completeSilenceMs)
        putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_POSSIBLY_COMPLETE_SILENCE_LENGTH_MILLIS, possibleSilenceMs)
        putExtra(RecognizerIntent.EXTRA_SPEECH_INPUT_MINIMUM_LENGTH_MILLIS, 1500)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && biasingStrings.isNotEmpty()) {
            putStringArrayListExtra(RecognizerIntent.EXTRA_BIASING_STRINGS, ArrayList(biasingStrings.take(50)))
        }
    }

    fun pickBest(hypotheses: List<String>, biasingStrings: List<String>): String {
        val clean = hypotheses.map { it.trim() }.filter { it.isNotEmpty() }
        if (clean.isEmpty()) return ""
        if (clean.size == 1 || biasingStrings.isEmpty()) return clean.first()
        val vocab = biasingStrings.map(::normalize).filter { it.length >= 3 }.distinct()
        var bestText = clean.first()
        var bestScore = -1
        for ((index, candidate) in clean.withIndex()) {
            val norm = normalize(candidate)
            var score = (5 - index).coerceAtLeast(1)
            for (phrase in vocab) {
                if (norm.contains(phrase)) score += 12
            }
            if (score > bestScore) {
                bestScore = score
                bestText = candidate
            }
        }
        return bestText
    }

    /** Prioriza `GoogleTTSRecognitionService` explícito para evitar `code=13` de `AiAi` al iniciar. */
    fun orderedServices(
        context: Context,
        language: String,
        preferred: Pair<String, ComponentName?>?,
        ttsPackage: String = "com.google.android.tts",
    ): List<ComponentName?> {
        val infos = context.packageManager.queryIntentServices(Intent(RecognitionService.SERVICE_INTERFACE), 0)
            .mapNotNull { it.serviceInfo }
        fun toComponents(list: List<ServiceInfo>) = list.map { ComponentName(it.packageName, it.name) }
        val googleTts = toComponents(infos.filter { it.packageName == ttsPackage })
        val googleSearch = toComponents(infos.filter { it.packageName == "com.google.android.googlequicksearchbox" })
        val others = toComponents(
            infos.filter {
                it.packageName != ttsPackage &&
                    it.packageName != "com.google.android.googlequicksearchbox" &&
                    it.packageName != "com.google.android.as"
            },
        )
        val aiai = toComponents(infos.filter { it.packageName == "com.google.android.as" })
        val all = (googleTts + googleSearch + others + listOf<ComponentName?>(null) + aiai).distinct()
        return if (preferred != null && preferred.first == language && preferred.second in all) {
            listOf(preferred.second) + all.filter { it != preferred.second }
        } else {
            all
        }
    }

    private fun normalize(raw: String): String {
        val noMarks = Normalizer.normalize(raw, Normalizer.Form.NFD)
            .replace(Regex("\\p{InCombiningDiacriticalMarks}+"), "")
        return noMarks.lowercase().replace(Regex("[^a-z0-9\\s]"), " ").replace(Regex("\\s+"), " ").trim()
    }

    /** Construye un [RecognitionListener] con rescate de parciales y energía RMS normalizada. */
    fun createListener(
        biasing: List<String>,
        onPartial: (String) -> Unit,
        onRms: (Double) -> Unit,
        onFinal: (String) -> Unit,
        onError: (Int, String) -> Unit,
    ): RecognitionListener = object : RecognitionListener {
        private var bestPartial = ""

        override fun onResults(results: Bundle?) {
            val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION).orEmpty()
            val picked = pickBest(matches, biasing).trim()
            val text = if (bestPartial.length > picked.length + 6) bestPartial else picked.ifBlank { bestPartial }
            onFinal(text)
        }

        override fun onPartialResults(partialResults: Bundle?) {
            val partial = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                ?.firstOrNull()?.trim().orEmpty()
            if (partial.isNotEmpty()) {
                bestPartial = partial
                onPartial(bestPartial)
            }
        }

        override fun onError(error: Int) = onError(error, bestPartial)
        override fun onRmsChanged(rmsdB: Float) = onRms(((rmsdB + 2f) / 12f).coerceIn(0f, 1f).toDouble())
        override fun onReadyForSpeech(params: Bundle?) {}
        override fun onBeginningOfSpeech() {}
        override fun onBufferReceived(buffer: ByteArray?) {}
        override fun onEndOfSpeech() {}
        override fun onEvent(eventType: Int, params: Bundle?) {}
    }
}

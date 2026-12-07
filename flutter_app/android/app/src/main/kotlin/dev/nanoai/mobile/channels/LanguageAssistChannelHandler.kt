package dev.nanoai.mobile.channels

import android.content.Context
import android.icu.text.BreakIterator
import android.icu.text.Normalizer2
import android.icu.util.ULocale
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.PowerManager
import android.util.Log
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Expone el canal `com.nanoai/language_assist` para usar Android como
 * coprocesador lingüístico ligero (normalización ICU NFKC, corrector ortográfico,
 * detección de idioma, hints conversacionales y estado térmico).
 *
 * CÓMO FUNCIONA: Resuelve directamente consultas síncronas baratas (`capabilities`,
 * `thermalStatus`, `normalize`) y delega las operaciones asíncronas a
 * [LanguageAssistSpellChecker] y [LanguageAssistTextClassifier].
 *
 * POR QUÉ EXISTE: Mantiene el contrato del canal compacto (`< 200` líneas) con ciclo
 * de vida determinista centralizado en [close].
 */
class LanguageAssistChannelHandler(
    private val context: Context,
) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/language_assist"
        private const val TAG = "NanoLangAssist"
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val spellChecker = LanguageAssistSpellChecker(context, mainHandler)
    private val textClassifier = LanguageAssistTextClassifier(context, mainHandler)

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "capabilities" -> result.success(capabilities())
            "thermalStatus" -> result.success(thermalStatus())
            "normalize" -> result.success(normalize(call.argument<String>("text").orEmpty()))
            "spellCheck" -> spellChecker.check(call.argument<String>("text").orEmpty(), result)
            "detectLanguage" ->
                textClassifier.detectLanguage(call.argument<String>("text").orEmpty(), result)
            "conversationActions" ->
                textClassifier.conversationActions(call.argument<String>("text").orEmpty(), result)
            "close" -> {
                close()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    /** Informa las capacidades lingüísticas y térmicas disponibles en la API actual. */
    private fun capabilities(): Map<String, Any?> = mapOf(
        "icu" to true,
        "spellChecker" to spellChecker.isEnabled(),
        "spellCheckerSpanish" to (spellChecker.spanishLocale() != null),
        "languageDetect" to (Build.VERSION.SDK_INT >= 34),
        "conversationActions" to (Build.VERSION.SDK_INT >= 30),
        "thermalApi" to (Build.VERSION.SDK_INT >= 29),
    )

    /** Normaliza a NFKC y cuenta palabras/frases sin mutar el texto original del llamador. */
    private fun normalize(text: String): Map<String, Any?> {
        val normalized = try {
            Normalizer2.getNFKCInstance().normalize(text)
        } catch (_: Exception) {
            text
        }
        var wordCount = 0
        var sentenceCount = 0
        try {
            val esLocale = ULocale.forLanguageTag("es")
            wordCount = countNonEmptySegments(BreakIterator.getWordInstance(esLocale), normalized)
            sentenceCount = countNonEmptySegments(BreakIterator.getSentenceInstance(esLocale), normalized)
        } catch (_: Exception) {
            wordCount = 0
            sentenceCount = 0
        }
        return mapOf(
            "normalized" to normalized,
            "wordCount" to wordCount,
            "sentenceCount" to sentenceCount,
        )
    }

    private fun countNonEmptySegments(iterator: BreakIterator, text: String): Int {
        iterator.setText(text)
        var count = 0
        var start = iterator.first()
        var end = iterator.next()
        while (end != BreakIterator.DONE) {
            if (text.substring(start, end).any { it.isLetterOrDigit() }) count++
            start = end
            end = iterator.next()
        }
        return count
    }

    /** Lee el estado térmico de [PowerManager] (API 29+); devuelve `-1` si no está disponible. */
    private fun thermalStatus(): Int {
        if (Build.VERSION.SDK_INT < 29) return -1
        return try {
            val pm = context.getSystemService(Context.POWER_SERVICE) as PowerManager
            pm.currentThermalStatus
        } catch (_: Exception) {
            -1
        }
    }

    /** Libera la sesión de corrector, el executor de clasificación y callbacks pendientes. */
    fun close() {
        Log.d(TAG, "close — sesión de corrector y executor liberados")
        spellChecker.close()
        mainHandler.removeCallbacksAndMessages(null)
        textClassifier.close()
    }
}

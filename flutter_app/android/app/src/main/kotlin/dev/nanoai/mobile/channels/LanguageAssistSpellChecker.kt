package dev.nanoai.mobile.channels

import android.content.Context
import android.os.Handler
import android.view.textservice.SentenceSuggestionsInfo
import android.view.textservice.SpellCheckerSession
import android.view.textservice.SuggestionsInfo
import android.view.textservice.TextInfo
import android.view.textservice.TextServicesManager
import io.flutter.plugin.common.MethodChannel
import java.util.Locale

/**
 * QUÉ HACE: Administra una sesión reutilizable de [SpellCheckerSession] de Android
 * para emitir sugerencias ortográficas con timeout acotado sin mutar el texto original.
 *
 * CÓMO FUNCIONA: Verifica disponibilidad del corrector del sistema, reutiliza una
 * única sesión con validación por `cookie` para descartar respuestas tardías y libera
 * callbacks/sesión en [close].
 *
 * POR QUÉ EXISTE: Aísla el protocolo asíncrono del corrector ortográfico OEM fuera de
 * [LanguageAssistChannelHandler] para evitar sesiones duplicadas y mantener SRP.
 */
internal class LanguageAssistSpellChecker(
    private val context: Context,
    private val mainHandler: Handler,
) {
    private companion object {
        const val SPELL_TIMEOUT_MS = 600L
        const val SPELL_MAX_SUGGESTIONS = 2
    }

    private var spellSession: SpellCheckerSession? = null
    private var spellCookie = 0
    private var pendingSpell: ((Map<String, Any?>) -> Unit)? = null

    /** Indica si el corrector del sistema está habilitado en el dispositivo. */
    fun isEnabled(): Boolean {
        val tsm = context.getSystemService(Context.TEXT_SERVICES_MANAGER_SERVICE)
            as? TextServicesManager
        return try {
            tsm?.isSpellCheckerEnabled == true
        } catch (_: Exception) {
            false
        }
    }

    /** Busca un subtipo de corrector en español (`es*`) habilitado por el sistema. */
    fun spanishLocale(): Locale? {
        val tsm = context.getSystemService(Context.TEXT_SERVICES_MANAGER_SERVICE)
            as? TextServicesManager ?: return null
        return try {
            val infos = tsm.enabledSpellCheckerInfos ?: return null
            for (info in infos) {
                for (i in 0 until info.subtypeCount) {
                    val locale = info.getSubtypeAt(i).locale
                    if (locale.startsWith("es")) return Locale.forLanguageTag(locale)
                }
            }
            null
        } catch (_: Exception) {
            null
        }
    }

    /** Solicita sugerencias de frase con degradación honesta ante timeout o error OEM. */
    fun check(text: String, result: MethodChannel.Result) {
        if (text.isBlank()) {
            result.success(emptyList<Any>())
            return
        }
        val tsm = context.getSystemService(Context.TEXT_SERVICES_MANAGER_SERVICE)
            as? TextServicesManager
        if (tsm == null || !tsm.isSpellCheckerEnabled) {
            result.error("spell_disabled", "corrector del sistema deshabilitado", null)
            return
        }
        if (pendingSpell != null) {
            result.error("spell_busy", "corrector ocupado", null)
            return
        }

        val created = if (spellSession == null) {
            try {
                tsm.newSpellCheckerSession(null, spanishLocale(), spellListener, true)
            } catch (_: Exception) {
                null
            }
        } else {
            null
        }
        val session = spellSession ?: created
        if (session == null) {
            result.error("spell_unavailable", "sin sesión de corrector", null)
            return
        }
        spellSession = session

        val cookie = ++spellCookie
        var resolved = false
        val timeoutRunnable = Runnable {
            if (!resolved) {
                resolved = true
                pendingSpell = null
                spellSession?.close()
                spellSession = null
                result.error("spell_timeout", "corrector no contestó", null)
            }
        }
        pendingSpell = { payload ->
            if (!resolved) {
                resolved = true
                mainHandler.removeCallbacks(timeoutRunnable)
                result.success(payload)
            }
        }
        mainHandler.postDelayed(timeoutRunnable, SPELL_TIMEOUT_MS)
        try {
            session.getSentenceSuggestions(
                arrayOf(TextInfo(text, cookie, cookie)),
                SPELL_MAX_SUGGESTIONS,
            )
        } catch (_: Exception) {
            if (!resolved) {
                resolved = true
                pendingSpell = null
                mainHandler.removeCallbacks(timeoutRunnable)
                result.error("spell_error", "corrector falló", null)
            }
        }
    }

    /** Cierra la sesión activa y limpia referencias pendientes. Idempotente. */
    fun close() {
        spellSession?.close()
        spellSession = null
        pendingSpell = null
    }

    private val spellListener = object : SpellCheckerSession.SpellCheckerSessionListener {
        override fun onGetSuggestions(results: Array<out SuggestionsInfo>?) {
            // Solo se solicitan sugerencias a nivel de frase.
        }

        override fun onGetSentenceSuggestions(results: Array<out SentenceSuggestionsInfo>?) {
            val first = results?.firstOrNull()
            if (first != null && first.suggestionsCount > 0 &&
                first.getSuggestionsInfoAt(0)?.cookie != spellCookie
            ) {
                return
            }
            val pending = pendingSpell ?: return
            pendingSpell = null
            val words = mutableListOf<Map<String, Any?>>()
            first?.let { sentence ->
                for (i in 0 until sentence.suggestionsCount) {
                    val info = sentence.getSuggestionsInfoAt(i)
                    if (info != null && info.suggestionsCount > 0) {
                        val suggestions = (0 until info.suggestionsCount)
                            .map { info.getSuggestionAt(it) }
                            .filter { it.isNotBlank() }
                        words.add(
                            mapOf(
                                "start" to sentence.getOffsetAt(i),
                                "length" to sentence.getLengthAt(i),
                                "suggestions" to suggestions,
                            ),
                        )
                    }
                }
            }
            pending(mapOf("words" to words))
        }
    }
}

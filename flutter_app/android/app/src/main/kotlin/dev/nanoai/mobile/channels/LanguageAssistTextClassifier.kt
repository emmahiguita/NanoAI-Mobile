package dev.nanoai.mobile.channels

import android.content.Context
import android.os.Build
import android.os.Handler
import android.view.textclassifier.ConversationAction
import android.view.textclassifier.ConversationActions
import android.view.textclassifier.TextClassificationManager
import android.view.textclassifier.TextClassifier
import android.view.textclassifier.TextLanguage
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.Callable
import java.util.concurrent.FutureTask
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/**
 * QUÉ HACE: Ejecuta clasificación lingüística nativa de Android (`detectLanguage` y
 * `suggestConversationActions`) con timeout estricto y degradación segura (fail-open).
 *
 * CÓMO FUNCIONA: Encapsula un [ThreadPoolExecutor] de 1 hilo con cola acotada (8) y
 * resuelve siempre el [MethodChannel.Result] en el hilo principal mediante [mainHandler],
 * cancelando la tarea si supera [CLASSIFIER_TIMEOUT_MS].
 *
 * POR QUÉ EXISTE: Aísla las llamadas potencialmente bloqueantes de [TextClassifier]
 * fuera de [LanguageAssistChannelHandler] garantizando limpieza determinista en [close].
 */
internal class LanguageAssistTextClassifier(
    private val context: Context,
    private val mainHandler: Handler,
) {
    private companion object {
        const val CLASSIFIER_TIMEOUT_MS = 1200L
    }

    private val executor = ThreadPoolExecutor(
        1,
        1,
        0L,
        TimeUnit.MILLISECONDS,
        ArrayBlockingQueue(8),
    )

    /** Detecta el idioma dominante y su confianza usando API 34+ (`TextLanguage`). */
    fun detectLanguage(text: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 34 || text.isBlank()) {
            result.success(null)
            return
        }
        val classifier = resolveClassifier() ?: run {
            result.success(null)
            return
        }
        runWithTimeout<Map<String, Any?>?>(result, null) {
            try {
                val response = classifier.detectLanguage(
                    TextLanguage.Request.Builder(text).build(),
                )
                if (response.localeHypothesisCount <= 0) {
                    null
                } else {
                    val locale = response.getLocale(0)
                    if (locale == null || locale.toLanguageTag().isBlank()) {
                        null
                    } else {
                        mapOf(
                            "language" to locale.language,
                            "locale" to locale.toLanguageTag(),
                            "confidence" to response.getConfidenceScore(locale),
                        )
                    }
                }
            } catch (_: Exception) {
                null
            }
        }
    }

    /** Obtiene sugerencias conversacionales como hints (API 30+), nunca como envío directo. */
    fun conversationActions(text: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < 30 || text.isBlank()) {
            result.success(emptyList<Any>())
            return
        }
        val classifier = resolveClassifier() ?: run {
            result.success(emptyList<Any>())
            return
        }
        runWithTimeout<List<Map<String, Any?>>>(result, emptyList()) {
            try {
                val message = ConversationActions.Message.Builder(
                    ConversationActions.Message.PERSON_USER_SELF,
                ).setText(text).build()
                val request = ConversationActions.Request.Builder(listOf(message))
                    .setTypeConfig(
                        TextClassifier.EntityConfig.createWithExplicitEntityList(
                            listOf(
                                ConversationAction.TYPE_TEXT_REPLY,
                                ConversationAction.TYPE_CALL_PHONE,
                                ConversationAction.TYPE_OPEN_URL,
                                ConversationAction.TYPE_CREATE_REMINDER,
                                ConversationAction.TYPE_VIEW_MAP,
                            ),
                        ),
                    )
                    .build()
                classifier.suggestConversationActions(request).conversationActions.map {
                    mapOf(
                        "type" to it.type,
                        "textReply" to it.textReply,
                        "confidence" to it.confidenceScore,
                    )
                }
            } catch (_: Exception) {
                emptyList()
            }
        }
    }

    /** Detiene inmediatamente el executor interno. Idempotente. */
    fun close() {
        executor.shutdownNow()
    }

    private fun resolveClassifier(): TextClassifier? = try {
        (context.getSystemService(Context.TEXT_CLASSIFICATION_SERVICE)
            as TextClassificationManager).textClassifier
    } catch (_: Exception) {
        null
    }

    private fun <T> runWithTimeout(
        result: MethodChannel.Result,
        fallback: T,
        operation: () -> T,
    ) {
        var resolved = false
        lateinit var timeout: Runnable
        val task = object : FutureTask<T>(Callable { operation() }) {
            override fun done() {
                val value = try {
                    get()
                } catch (_: Exception) {
                    fallback
                }
                mainHandler.post {
                    if (!resolved) {
                        resolved = true
                        mainHandler.removeCallbacks(timeout)
                        result.success(value)
                    }
                }
            }
        }
        timeout = Runnable {
            if (!resolved) {
                resolved = true
                task.cancel(true)
                executor.purge()
                result.success(fallback)
            }
        }
        mainHandler.postDelayed(timeout, CLASSIFIER_TIMEOUT_MS)
        try {
            executor.execute(task)
        } catch (_: RejectedExecutionException) {
            mainHandler.removeCallbacks(timeout)
            resolved = true
            result.success(fallback)
        }
    }
}

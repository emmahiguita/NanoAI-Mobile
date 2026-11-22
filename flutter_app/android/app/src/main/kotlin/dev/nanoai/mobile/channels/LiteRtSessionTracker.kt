package dev.nanoai.mobile.channels

import android.os.SystemClock
import com.google.ai.edge.litertlm.BenchmarkInfo
import com.google.ai.edge.litertlm.Conversation
import dev.nanoai.mobile.telemetry.LiteRtTelemetry

/**
 * LiteRtSessionTracker — Trazabilidad y telemetría de sesiones e inferencia LiteRT-LM.
 *
 * QUÉ: Determina razones de rechazo/aceptación de KV-cache y reporta eventos a LiteRtTelemetry.
 * CÓMO: Monotonic nanosecond timing y recolección de BenchmarkInfo nativo de C++.
 * SEGURIDAD: Métricas puras; nunca expone texto ni tokens del usuario.
 */
object LiteRtSessionTracker {

    fun determineReuseDecision(
        existing: Conversation?,
        savedKey: String?,
        newKey: String?,
        savedSystem: String?,
        newSystem: String?,
        historyCanReuse: Boolean,
        forceReset: Boolean,
    ): Pair<Boolean, String> {
        if (existing == null) return false to "initial_turn"
        if (forceReset) return false to "force_reset"
        if (newKey != null && savedKey != newKey) return false to "session_id_changed"
        if (savedSystem != newSystem) return false to "system_prompt_changed"
        if (!historyCanReuse) return false to "history_mismatch"
        return true to "reused"
    }

    fun onReuseAccepted(sessionId: String?, backend: String?) {
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.CONVERSATION_REUSE,
            sessionId = sessionId,
            backendConfirmed = backend,
        )
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.HISTORY_REUSE_ACCEPTED,
            sessionId = sessionId,
        )
    }

    fun onSessionRebuilt(sessionId: String?, reason: String, backend: String?) {
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.HISTORY_REUSE_REJECTED,
            sessionId = sessionId,
            reason = reason,
        )
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.CONVERSATION_CLOSE,
            sessionId = sessionId,
            reason = reason,
        )
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.CONVERSATION_CREATE,
            sessionId = sessionId,
            backendRequested = backend,
        )
    }

    fun onInferenceStart(sessionId: String?, executionId: String?, backend: String?) {
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.INFERENCE_START,
            sessionId = sessionId,
            executionId = executionId,
            backendConfirmed = backend,
        )
    }

    fun onFirstToken(sessionId: String?, executionId: String?, elapsedNanos: Long) {
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.FIRST_TOKEN,
            sessionId = sessionId,
            executionId = executionId,
            durationNanos = elapsedNanos,
        )
    }

    fun onInferenceEnd(
        sessionId: String?,
        executionId: String?,
        durationNanos: Long,
        benchmark: BenchmarkInfo?,
        metrics: Map<String, Any?>,
    ) {
        val benchmarkMap = benchmark?.let {
            mapOf(
                "ttftSec" to it.timeToFirstTokenInSecond,
                "prefillTps" to it.lastPrefillTokensPerSecond,
                "prefillCount" to it.lastPrefillTokenCount,
                "decodeTps" to it.lastDecodeTokensPerSecond,
                "decodeCount" to it.lastDecodeTokenCount,
            )
        }
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.INFERENCE_END,
            sessionId = sessionId,
            executionId = executionId,
            durationNanos = durationNanos,
            metrics = metrics + (benchmarkMap ?: emptyMap()),
        )
    }

    fun onInferenceCancelled(sessionId: String?, executionId: String?) {
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.INFERENCE_CANCELLED,
            sessionId = sessionId,
            executionId = executionId,
        )
    }

    fun onInferenceError(sessionId: String?, executionId: String?, error: Throwable?) {
        LiteRtTelemetry.record(
            type = LiteRtTelemetry.EventType.INFERENCE_ERROR,
            sessionId = sessionId,
            executionId = executionId,
            reason = error?.message ?: "error_desconocido",
        )
    }
}

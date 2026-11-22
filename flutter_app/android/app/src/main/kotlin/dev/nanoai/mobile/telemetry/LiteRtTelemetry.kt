package dev.nanoai.mobile.telemetry

import android.os.SystemClock
import java.util.ArrayDeque
import java.util.concurrent.atomic.AtomicInteger

/**
 * LiteRtTelemetry — Registro universal de telemetría de inferencia y ciclo de vida.
 *
 * QUÉ: Registra eventos de inicialización, creación/reutilización de sesiones y latencia en nanosegundos.
 * CÓMO: Ring buffer thread-safe en memoria y contadores atómicos con timestamps monotónicos reales.
 * SEGURIDAD: Nunca registra texto de prompts, mensajes de usuario ni datos privados.
 */
object LiteRtTelemetry {
    enum class EventType {
        ENGINE_INITIALIZE_START,
        ENGINE_INITIALIZE_END,
        ENGINE_CLOSE,
        CONVERSATION_CREATE,
        CONVERSATION_REUSE,
        CONVERSATION_CLOSE,
        HISTORY_REUSE_ACCEPTED,
        HISTORY_REUSE_REJECTED,
        PROMPT_CONFIG_CHANGED,
        INFERENCE_START,
        FIRST_TOKEN,
        INFERENCE_END,
        INFERENCE_CANCELLED,
        INFERENCE_ERROR,
    }

    data class Event(
        val type: EventType,
        val timestampNanos: Long = SystemClock.elapsedRealtimeNanos(),
        val sessionId: String? = null,
        val executionId: String? = null,
        val engine: String = "litert-lm",
        val engineVersion: String = "0.17.1",
        val backendRequested: String? = null,
        val backendConfirmed: String? = null,
        val reason: String? = null,
        val durationNanos: Long? = null,
        val metrics: Map<String, Any?>? = null,
    ) {
        fun toMap(): Map<String, Any?> = mapOf(
            "type" to type.name,
            "timestampNanos" to timestampNanos,
            "sessionId" to sessionId,
            "executionId" to executionId,
            "engine" to engine,
            "engineVersion" to engineVersion,
            "backendRequested" to backendRequested,
            "backendConfirmed" to backendConfirmed,
            "reason" to reason,
            "durationNanos" to durationNanos,
            "metrics" to metrics,
        )
    }

    @Volatile var enabled: Boolean = true
    private const val MAX_RING_BUFFER_SIZE = 250
    private val bufferLock = Any()
    private val ringBuffer = ArrayDeque<Event>(MAX_RING_BUFFER_SIZE)

    val createdCount = AtomicInteger(0)
    val reusedCount = AtomicInteger(0)
    val closedCount = AtomicInteger(0)
    val inferenceCount = AtomicInteger(0)
    val errorCount = AtomicInteger(0)

    fun record(
        type: EventType,
        sessionId: String? = null,
        executionId: String? = null,
        backendRequested: String? = null,
        backendConfirmed: String? = null,
        reason: String? = null,
        durationNanos: Long? = null,
        metrics: Map<String, Any?>? = null,
    ) {
        if (!enabled) return
        when (type) {
            EventType.CONVERSATION_CREATE -> createdCount.incrementAndGet()
            EventType.CONVERSATION_REUSE -> reusedCount.incrementAndGet()
            EventType.CONVERSATION_CLOSE -> closedCount.incrementAndGet()
            EventType.INFERENCE_START -> inferenceCount.incrementAndGet()
            EventType.INFERENCE_ERROR -> errorCount.incrementAndGet()
            else -> {}
        }
        val event = Event(
            type = type,
            sessionId = sessionId,
            executionId = executionId,
            backendRequested = backendRequested,
            backendConfirmed = backendConfirmed,
            reason = reason,
            durationNanos = durationNanos,
            metrics = metrics,
        )
        synchronized(bufferLock) {
            if (ringBuffer.size >= MAX_RING_BUFFER_SIZE) {
                ringBuffer.removeFirst()
            }
            ringBuffer.addLast(event)
        }
    }

    fun getSummary(): Map<String, Any?> = mapOf(
        "enabled" to enabled,
        "engine" to "litert-lm",
        "engineVersion" to "0.17.1",
        "createdCount" to createdCount.get(),
        "reusedCount" to reusedCount.get(),
        "closedCount" to closedCount.get(),
        "inferenceCount" to inferenceCount.get(),
        "errorCount" to errorCount.get(),
        "recordedEvents" to synchronized(bufferLock) { ringBuffer.size },
    )

    fun getRecentEvents(limit: Int = 50): List<Map<String, Any?>> = synchronized(bufferLock) {
        ringBuffer.toList().takeLast(limit.coerceIn(1, MAX_RING_BUFFER_SIZE)).map { it.toMap() }
    }

    fun clear() {
        createdCount.set(0)
        reusedCount.set(0)
        closedCount.set(0)
        inferenceCount.set(0)
        errorCount.set(0)
        synchronized(bufferLock) {
            ringBuffer.clear()
        }
    }
}

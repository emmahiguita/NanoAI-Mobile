package dev.nanoai.mobile.channels

import android.os.SystemClock
import android.util.Log
import com.google.ai.edge.litertlm.*
import kotlinx.coroutines.*

/**
 * Ejecutor de turnos conversacionales sobre LiteRT-LM con preservación real de KV-cache.
 * QUÉ: Mantiene viva la sesión nativa Conversation y reporta telemetría de inferencia.
 * CÓMO: Normaliza prompts y extrae métricas de BenchmarkInfo y latencia monotónica.
 */
@OptIn(ExperimentalApi::class)
class LiteRtGeneration(private val owner: LiteRtEngineOwner) {
    internal data class Turn(val role: String, val content: String)

    companion object {
        internal fun canonicalUserContent(raw: String): String = LiteRtHistoryNormalizer.canonicalUserContent(raw)
        internal fun canonicalAssistantContent(raw: String): String = LiteRtHistoryNormalizer.canonicalAssistantContent(raw)
        internal fun canonicalTurn(turn: Turn): Turn = LiteRtHistoryNormalizer.canonicalTurn(turn)
        internal fun canReuseHistory(expected: List<Turn>, incoming: List<Turn>, forceReset: Boolean = false): Boolean =
            LiteRtHistoryNormalizer.canReuseHistory(expected, incoming, forceReset)
    }

    private val lifecycleLock = Any()
    private var conversation: Conversation? = null
    private var conversationKey: String? = null
    private var conversationSystem: String? = null
    private var expectedHistory: List<Turn> = emptyList()
    @Volatile private var active: Conversation? = null
    @Volatile private var activeCancelled = false
    @Volatile var requestId: String? = null; private set
    @Volatile var metrics: Map<String, Any?> = emptyMap(); private set

    suspend fun generate(
        args: Map<*, *>,
        emit: (Map<String, Any?>) -> Unit,
        onStarted: () -> Unit = {},
    ): Map<String, Any?> {
        val engine = checkNotNull(owner.engine) { "LiteRT no está inicializado" }
        val id = args["requestId"] as? String ?: error("Falta requestId")
        val prompt = (args["prompt"] as? String)?.takeIf { it.isNotBlank() } ?: error("Falta prompt")
        val incomingHistory = LiteRtHistoryNormalizer.parseHistory(args["history"])
        val system = (args["context"] as? String)?.takeIf { it.isNotBlank() }
        val temperature = ((args["temperature"] as? Number)?.toDouble() ?: 0.3).coerceAtLeast(0.0)
        val topP = ((args["topP"] as? Number)?.toDouble() ?: 0.95).coerceIn(0.0, 1.0)
        val maxTokens = ((args["maxTokens"] as? Number)?.toInt() ?: 512).coerceIn(1, 4096)
        val forceReset = args["resetSession"] as? Boolean ?: false
        val budget = LiteRtContextBudget.fit(owner.modelPath, system, prompt, incomingHistory.map { it.role to it.content }, maxTokens)
        val history = budget.history.map { Turn(it.first, it.second) }
        val key = (args["sessionId"] as? String)?.takeIf { it.isNotBlank() }?.let { "$it|$temperature|$topP|$maxTokens" }
        val (current, reused) = obtainConversation(engine, key, history, system, temperature, topP, maxTokens, forceReset)
        synchronized(lifecycleLock) {
            active = current
            activeCancelled = false
            requestId = id
        }
        val startNanos = SystemClock.elapsedRealtimeNanos()
        LiteRtSessionTracker.onInferenceStart(key, id, owner.backend)
        var firstTokenMs: Long? = null
        val text = StringBuilder()
        var completed = false
        try {
            onStarted()
            check(!activeCancelled) { "LiteRT cancelado antes del prefill" }
            coroutineScope {
                val heartbeat = launch {
                    while (isActive) {
                        delay(5000)
                        emit(mapOf("requestId" to id, "content" to "", "stop" to false, "phase" to "generating"))
                    }
                }
                try {
                    val batchBuffer = StringBuilder()
                    var lastFlushMs = SystemClock.elapsedRealtime()
                    current.sendMessageAsync(prompt).collect { message ->
                        val chunk = message.toString()
                        if (chunk.isNotEmpty()) {
                            val now = SystemClock.elapsedRealtime()
                            if (firstTokenMs == null) {
                                val elapsedNanos = SystemClock.elapsedRealtimeNanos() - startNanos
                                firstTokenMs = elapsedNanos / 1_000_000L
                                LiteRtSessionTracker.onFirstToken(key, id, elapsedNanos)
                                text.append(chunk)
                                emit(mapOf("requestId" to id, "content" to chunk, "stop" to false))
                                lastFlushMs = now
                            } else {
                                text.append(chunk)
                                batchBuffer.append(chunk)
                                if (now - lastFlushMs >= 35L || batchBuffer.length >= 24) {
                                    val flushContent = batchBuffer.toString()
                                    batchBuffer.clear()
                                    lastFlushMs = now
                                    emit(mapOf("requestId" to id, "content" to flushContent, "stop" to false))
                                }
                            }
                        }
                    }
                    if (batchBuffer.isNotEmpty()) {
                        emit(mapOf("requestId" to id, "content" to batchBuffer.toString(), "stop" to false))
                        batchBuffer.clear()
                    }
                } finally { heartbeat.cancelAndJoin() }
            }
            check(!activeCancelled && text.isNotBlank()) { "LiteRT sin salida válida" }
            val totalNanos = SystemClock.elapsedRealtimeNanos() - startNanos
            val benchmark = runCatching { current.getBenchmarkInfo() }.getOrNull()
            metrics = mapOf(
                "ttftMs" to firstTokenMs,
                "tokensPerSec" to benchmark?.lastDecodeTokensPerSecond,
                "totalTokens" to benchmark?.lastDecodeTokenCount,
                "durationMs" to (totalNanos / 1_000_000L),
                "activeBackend" to owner.backend,
                "conversationReused" to reused,
                "sessionRebuilt" to !reused,
                "kvTokensAfter" to runCatching { current.getTokenCount() }.getOrNull(),
            ) + budget.metrics
            LiteRtSessionTracker.onInferenceEnd(key, id, totalNanos, benchmark, metrics)
            synchronized(lifecycleLock) {
                if (!activeCancelled && conversation === current && key != null) {
                    expectedHistory = history.map(::canonicalTurn) +
                        Turn("user", canonicalUserContent(prompt)) +
                        Turn("assistant", canonicalAssistantContent(text.toString()))
                    completed = true
                    active = null
                    requestId = null
                }
            }
            Log.i("LiteRtChannel", "completed id=$id reused=$reused durationMs=${metrics["durationMs"]}")
            emit(metrics + mapOf("requestId" to id, "content" to "", "stop" to true))
            return metrics + mapOf("text" to text.toString())
        } catch (error: Throwable) {
            if (activeCancelled) LiteRtSessionTracker.onInferenceCancelled(key, id)
            else LiteRtSessionTracker.onInferenceError(key, id, error)
            throw error
        } finally {
            synchronized(lifecycleLock) {
                if (active === current) active = null
                if (requestId == id) requestId = null
                if (!completed) closeConversationLocked(current)
            }
        }
    }

    private fun obtainConversation(
        engine: Engine, key: String?, history: List<Turn>, system: String?,
        temperature: Double, topP: Double, maxTokens: Int, forceReset: Boolean,
    ): Pair<Conversation, Boolean> = synchronized(lifecycleLock) {
        val existing = conversation
        val historyCanReuse = canReuseHistory(expectedHistory, history, forceReset)
        val (canReuse, reason) = LiteRtSessionTracker.determineReuseDecision(
            existing, conversationKey, key, conversationSystem, system, historyCanReuse, forceReset
        )
        if (canReuse && existing != null) {
            LiteRtSessionTracker.onReuseAccepted(key, owner.backend)
            return@synchronized existing to true
        }
        LiteRtSessionTracker.onSessionRebuilt(key, reason, owner.backend)
        closeConversationLocked()
        val cleanHistory = history.map(::canonicalTurn)
        val config = LiteRtHistoryNormalizer.createConfig(
            owner.modelPath, system, cleanHistory, temperature, topP, maxTokens,
        )
        val created = engine.createConversation(config)
        conversation = created
        conversationKey = key
        conversationSystem = system
        expectedHistory = cleanHistory
        created to false
    }

    fun cancel(id: String? = null): Boolean = synchronized(lifecycleLock) {
        if (id != null && id != requestId) return false
        val current = active ?: return false
        activeCancelled = true
        current.cancelProcess()
        closeConversationLocked(current)
        true
    }

    fun close() = synchronized(lifecycleLock) {
        active?.let { runCatching { it.cancelProcess() } }
        closeConversationLocked()
        active = null
        requestId = null
    }

    private fun closeConversationLocked(target: Conversation? = conversation) {
        if (target == null) return
        if (conversation === target) {
            conversation = null
            conversationKey = null
            conversationSystem = null
            expectedHistory = emptyList()
        }
        runCatching { target.close() }
    }
}

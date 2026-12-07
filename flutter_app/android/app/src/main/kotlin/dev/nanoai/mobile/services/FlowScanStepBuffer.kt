package dev.nanoai.mobile.services

import android.view.accessibility.AccessibilityEvent

/**
 * QUÉ HACE: Mantiene en memoria acotada la sesión activa del Modo Escaneo QA y coalesce eventos repetitivos.
 * CÓMO FUNCIONA: Salida O(1) cuando [isRecording] es `false`. Agrupa ráfagas de `write` sobre el mismo editor,
 *                aplica debounce al `scroll` y recicla siempre el `AccessibilityNodeInfo` consultado.
 * POR QUÉ EXISTE: Gestiona el estado de grabación sin tocar `AgentAccessibilityBridge.kt` (protegido en 198 líneas).
 */
internal object FlowScanStepBuffer {
    private const val MAX_STEPS = 80
    private const val SCROLL_DEBOUNCE_MS = 650L
    private const val SCREEN_DEBOUNCE_MS = 1200L
    private const val FOCUS_DEDUP_MS = 700L

    private val lock = Any()

    @Volatile
    var isRecording: Boolean = false
        private set

    private var hasPendingSession = false
    private var targetPackage = ""
    private var startedAtMs = 0L
    private var endedAtMs = 0L
    private var lastScrollAtMs = 0L
    private var lastScreenAtMs = 0L
    private var lastScreenKey = ""
    private var lastTapAtMs = 0L
    private var pendingWrite: FlowScanEventMapper.ExtractedStep? = null
    private val steps = mutableListOf<Map<String, Any?>>()
    private var onCountChanged: ((Int) -> Unit)? = null

    /** Inicia una nueva sesión limpia apuntando a [pkg]. */
    fun start(pkg: String, listener: ((Int) -> Unit)? = null) {
        synchronized(lock) {
            steps.clear()
            pendingWrite = null
            targetPackage = pkg.trim()
            startedAtMs = System.currentTimeMillis()
            endedAtMs = 0L
            lastScrollAtMs = 0L
            lastScreenAtMs = 0L
            lastScreenKey = ""
            lastTapAtMs = 0L
            hasPendingSession = true
            onCountChanged = listener
            isRecording = true
        }
        listener?.invoke(0)
    }

    /** Sella la grabación conservando los pasos para que Flutter los reclame al volver al frente. */
    fun sealSession() {
        val total = synchronized(lock) {
            if (!isRecording) return
            flushPendingWriteLocked()
            isRecording = false
            endedAtMs = System.currentTimeMillis()
            steps.size
        }
        onCountChanged?.invoke(total)
    }

    /** Descarta cualquier sesión activa al desconectarse el servicio o fallar el arranque. */
    fun abort() {
        synchronized(lock) {
            isRecording = false
            hasPendingSession = false
            pendingWrite = null
            steps.clear()
            onCountChanged = null
        }
    }

    /** Estado ligero para sincronizar el HUD flotante y `FlowScanLabScreen`. */
    fun status(hudVisible: Boolean): Map<String, Any> = synchronized(lock) {
        val count = steps.size + if (pendingWrite != null) 1 else 0
        mapOf(
            "recording" to isRecording,
            "hasCompletedSession" to (!isRecording && hasPendingSession && count > 0),
            "targetPackage" to targetPackage,
            "stepCount" to count,
            "hudVisible" to hudVisible,
        )
    }

    /** Consume y limpia la sesión grabada devolviendo el lote listo para `ScannedFlowSuite`. */
    fun stopAndConsume(): Map<String, Any?> = synchronized(lock) {
        flushPendingWriteLocked()
        isRecording = false
        if (endedAtMs == 0L) endedAtMs = System.currentTimeMillis()
        val payload = mapOf(
            "targetPackage" to targetPackage,
            "startedAtMs" to startedAtMs,
            "endedAtMs" to endedAtMs,
            "steps" to steps.toList(),
        )
        hasPendingSession = false
        steps.clear()
        onCountChanged = null
        payload
    }

    /** Inserta un checkpoint explícito con muestras de texto visible de la pantalla actual. */
    fun addManualCheckpoint(activePackage: String, visibleSamples: List<String>): Int {
        val count = synchronized(lock) {
            if (!isRecording || steps.size >= MAX_STEPS) return steps.size
            flushPendingWriteLocked()
            val safeSamples = visibleSamples.map(AccessibilitySecurityGuard::redactSensitiveText)
                .filter { it.isNotBlank() }.take(3)
            steps.add(
                mapOf(
                    "action" to "checkpoint",
                    "package" to activePackage,
                    "text" to (safeSamples.firstOrNull() ?: ""),
                    "samples" to safeSamples,
                    "timestampMs" to System.currentTimeMillis(),
                ),
            )
            steps.size
        }
        onCountChanged?.invoke(count)
        return count
    }

    /** Procesa eventos de interacción y transiciones de pantalla solo mientras [isRecording] está activo. */
    fun onAccessibilityEvent(event: AccessibilityEvent) {
        if (!isRecording) return
        val extracted = FlowScanEventMapper.extractFromEvent(event) ?: return
        val count = synchronized(lock) {
            if (!isRecording || steps.size >= MAX_STEPS) return
            appendExtractedLocked(extracted)
            steps.size + if (pendingWrite != null) 1 else 0
        }
        onCountChanged?.invoke(count)
    }

    private fun appendExtractedLocked(extracted: FlowScanEventMapper.ExtractedStep) {
        val now = System.currentTimeMillis()
        when (extracted.action) {
            "write" -> {
                if (pendingWrite != null && pendingWrite!!.targetKey != extracted.targetKey) {
                    flushPendingWriteLocked()
                }
                if (steps.lastOrNull()?.let { it["action"] == "tap" && it["targetKey"] == extracted.targetKey } == true) {
                    steps.removeAt(steps.lastIndex)
                }
                pendingWrite = extracted
            }
            "scroll" -> {
                if (now - lastScrollAtMs < SCROLL_DEBOUNCE_MS) return
                lastScrollAtMs = now
                flushPendingWriteLocked()
                steps.add(extracted.payload.toMap())
            }
            "screen" -> {
                if (extracted.targetKey == lastScreenKey || now - lastScreenAtMs < SCREEN_DEBOUNCE_MS) return
                lastScreenAtMs = now
                lastScreenKey = extracted.targetKey
                flushPendingWriteLocked()
                steps.add(extracted.payload.toMap())
            }
            "tap" -> {
                if (now - lastTapAtMs < FOCUS_DEDUP_MS && steps.lastOrNull()?.get("targetKey") == extracted.targetKey) return
                lastTapAtMs = now
                flushPendingWriteLocked()
                steps.add(extracted.payload.toMap())
            }
            else -> {
                flushPendingWriteLocked()
                steps.add(extracted.payload.toMap())
            }
        }
    }

    private fun flushPendingWriteLocked() {
        val pending = pendingWrite ?: return
        pendingWrite = null
        if (steps.size < MAX_STEPS) steps.add(pending.payload.toMap())
    }
}

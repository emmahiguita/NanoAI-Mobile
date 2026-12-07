package dev.nanoai.mobile.runtime

import dev.nanoai.mobile.mnn.MnnNative
import io.flutter.plugin.common.MethodCall
import kotlinx.coroutines.sync.withLock
import java.io.File
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: Dueño único del runtime nativo MNN JNI compartido entre la UI y el servicio
 * de automatización sin pantalla.
 *
 * CÓMO FUNCIONA: Administra leases por consumidor, barrera común [LocalModelGate] frente
 * a LiteRT, delegación de payloads a [MnnGenerationPayload] y expiración ociosa en
 * [MnnIdleMemoryGuard].
 *
 * POR QUÉ EXISTE: Evita cargas duplicadas y retención de gigabytes ociosos en segundo
 * plano sin enfriar turnos consecutivos (`< 200` líneas).
 */
object MnnRuntimeSupervisor {
    private class Request(val client: Any, val cancelled: AtomicBoolean = AtomicBoolean(false))

    private val clients = ConcurrentHashMap.newKeySet<Any>()
    private val requests = ConcurrentHashMap<String, Request>()
    @Volatile private var loadedPath: String? = null
    @Volatile private var activeId: String? = null
    private var nativeTouched = false
    private var conversationSession: String? = null

    private val idleGuard = MnnIdleMemoryGuard(
        canUnload = { loadedPath != null && requests.isEmpty() && activeId == null },
        releaseLocked = {
            closeLocked()
            LocalModelGate.releaseLocked("mnn")
        },
    )

    /** Reporta si el modelo sigue cargado y [client] conserva su lease activo. */
    fun status(client: Any): Map<String, Any?> = mapOf(
        "loaded" to (loadedPath != null && client in clients),
        "modelPath" to loadedPath,
    )

    /** Registra síncronamente un requestId para permitir cancelación antes del despacho IO. */
    fun admit(client: Any, id: String) {
        check(requests.putIfAbsent(id, Request(client)) == null) { "requestId MNN repetido" }
    }

    /** Despacha `load`, `generate`, `trimMemory` o `release` sobre el runtime MNN. */
    suspend fun handle(client: Any, call: MethodCall, emit: (String, String) -> Unit): Any =
        when (call.method) {
            "load" -> {
                val path = File(call.argument<String>("modelPath") ?: error("Falta modelPath")).canonicalPath
                LocalModelGate.cancelForReplacement("mnn", path)
                LocalModelGate.mutex.withLock { loadLocked(client, path) }
            }
            "generate" -> generate(client, call, emit)
            "trimMemory" -> idleGuard.trimIfLowMemory()
            else -> release(client)
        }

    private fun loadLocked(client: Any, path: String): Boolean {
        check(File(path, "llm_config.json").isFile || File(path, "config.json").isFile) {
            "Falta la configuración del paquete MNN"
        }
        idleGuard.cancelScheduled()
        InferenceThermalGuard.checkAdmission()
        LocalModelGate.claimLocked("mnn", path, ::closeLocked, ::cancelAll)
        if (loadedPath != path) {
            closeLocked()
            NativeMemoryGuard.checkModelAdmission(path, "mnn")
            try {
                nativeTouched = true
                check(MnnNative.load(path)) { "MNN no pudo cargar el paquete" }
                loadedPath = path
            } catch (error: Throwable) {
                closeLocked()
                LocalModelGate.releaseLocked("mnn")
                throw error
            }
        }
        clients.add(client)
        idleGuard.touchAndSchedule()
        return true
    }

    private suspend fun generate(
        client: Any,
        call: MethodCall,
        emit: (String, String) -> Unit,
    ): Map<String, Any> {
        val id = call.argument<String>("requestId") ?: error("Falta requestId")
        val request = requests[id] ?: error("MNN request no admitido")
        check(request.client === client) { "MNN request de otro consumidor" }
        try {
            return LocalModelGate.mutex.withLock {
                check(!request.cancelled.get()) { "MNN request cancelado antes de iniciar" }
                check(loadedPath != null && client in clients) { "MNN descargado: vuelve a asegurar el motor" }
                idleGuard.cancelScheduled()
                activeId = id
                try {
                    MnnNative.prepareGeneration()
                    val session = call.argument<String>("sessionId")?.takeIf { it.isNotBlank() }
                    if (session == null || session != conversationSession) MnnNative.resetConversation()
                    conversationSession = session
                    check(!request.cancelled.get()) { "MNN request cancelado" }
                    InferenceThermalGuard.protect({ cancel(id, client) }) {
                        val rawJson = MnnNative.generate(
                            call.argument<String>("system") ?: "",
                            MnnGenerationPayload.encodeHistory(call.argument<List<*>>("history")),
                            call.argument<String>("prompt") ?: error("Falta prompt"),
                            MnnGenerationPayload.maxTokens(call),
                            MnnGenerationPayload.temperature(call),
                            MnnGenerationPayload.topP(call),
                        ) { token -> if (!request.cancelled.get()) emit(id, token) }
                        check(!request.cancelled.get()) { "MNN generación cancelada" }
                        MnnGenerationPayload.parseMetrics(rawJson)
                    }
                } finally {
                    activeId = null
                    if (loadedPath != null) idleGuard.touchAndSchedule()
                }
            }
        } finally {
            requests.remove(id, request)
        }
    }

    /** Cancela atómicamente una o todas las solicitudes activas de [client] sin tomar mutex. */
    fun cancel(id: String?, client: Any): Boolean {
        var cancelled = false
        for ((key, request) in requests) {
            if (request.client === client && (id == null || id == key)) {
                request.cancelled.set(true)
                if (activeId == key) MnnNative.cancel()
                cancelled = true
            }
        }
        return cancelled
    }

    private fun cancelAll() {
        requests.values.forEach { it.cancelled.set(true) }
        if (activeId != null) MnnNative.cancel()
    }

    /** Descarga pesos MNN si está ocioso (invocado por `onTrimMemory`). */
    suspend fun unloadIfIdle(): Boolean = idleGuard.unloadIfIdle()

    /** Libera el lease de [client] y descarga el modelo si no quedan consumidores. */
    suspend fun release(client: Any): Boolean {
        cancel(null, client)
        return LocalModelGate.mutex.withLock {
            clients.remove(client)
            for ((id, request) in requests) if (request.client === client) requests.remove(id, request)
            if (clients.isEmpty()) {
                closeLocked()
                LocalModelGate.releaseLocked("mnn")
            }
            true
        }
    }

    private fun closeLocked() {
        idleGuard.cancelScheduled()
        if (nativeTouched) check(MnnNative.unload()) { "MNN no confirmó la liberación" }
        nativeTouched = false
        conversationSession = null
        loadedPath = null
        clients.clear()
    }
}

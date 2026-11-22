package dev.nanoai.mobile

import android.content.Context
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/**
 * Supervisa el ciclo de vida del proceso local `nanortime` (motor de inferencia C++/llama.cpp).
 *
 * Mantiene el estado observable ([EngineState]), el `lock` de sincronización de generación/PID
 * y el `ioScope`. Delega extracción a [EngineBinaryAssetLocator], red a [EngineHttpProbeClient],
 * señales a [EngineProcessControl], espera de arranque a [EngineHealthWaiter] y secuencia de
 * inicio a [EngineStartPipeline].
 */
class EngineSupervisor(
    private val context: Context,
    private val appFilesDir: File,
    private val pathPolicy: SecurePathPolicy,
    private val workerClientProvider: () -> WorkerClient?,
) {
    /** Estados observables del motor local. */
    sealed class EngineState {
        object Idle : EngineState()
        data class Starting(val port: Int) : EngineState()
        data class Ready(val pid: Int, val port: Int) : EngineState()
        data class Failed(val reason: String) : EngineState()
    }

    private data class EngineHandle(
        val pid: Int,
        val port: Int,
        val modelPath: String?,
        var generation: Long,
    )

    private val lock = Any()
    private val ioScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)

    @Volatile private var handle: EngineHandle? = null
    @Volatile private var generation: Long = 0
    @Volatile private var shuttingDown = false

    /** Extrae en segundo plano los binarios nativos (`nanortime` y `cactus`). */
    fun ensureExtracted(onResult: (Result<File>) -> Unit) {
        ioScope.launch {
            val result = runCatching {
                runCatching {
                    CactusBinaryAssetLocator.extractCactusBlocking(context, appFilesDir, pathPolicy)
                }
                EngineBinaryAssetLocator.extractEngineBlocking(context, appFilesDir, pathPolicy)
            }
            withContext(Dispatchers.Main) { onResult(result) }
        }
    }

    /** Comprueba si el proceso [pid] continúa vivo en el worker o en `/proc`. */
    fun isPidAlive(pid: Int): Boolean = EngineProcessControl.isPidAlive(workerClientProvider, pid)

    /** Devuelve una instantánea rápida del estado sin bloquear en red. */
    fun currentState(): EngineState {
        val h = synchronized(lock) { handle } ?: return EngineState.Idle
        return if (isPidAlive(h.pid)) EngineState.Ready(h.pid, h.port) else EngineState.Idle
    }

    /** Verifica estado real comprobando tanto el PID como `GET /health`. */
    suspend fun verifiedState(): EngineState = withContext(Dispatchers.IO) {
        val h = synchronized(lock) { handle } ?: return@withContext EngineState.Idle
        if (!isPidAlive(h.pid)) {
            synchronized(lock) { if (handle?.pid == h.pid) handle = null }
            return@withContext EngineState.Idle
        }
        val body = EngineHttpProbeClient.probeHealth(
            h.port,
            EngineHttpProbeClient.HEALTH_TIMEOUT_MS,
        )
        if (body != null) EngineState.Ready(h.pid, h.port) else EngineState.Starting(h.port)
    }

    /** Mata el motor activo para pruebas manuales de recuperación (no usar en producción). */
    fun debugKillEngine(): Boolean {
        val h = synchronized(lock) { handle } ?: return false
        EngineProcessControl.sendSignal(h.pid, SIGKILL)
        return true
    }

    /**
     * Inicia `nanortime` en [port] (o reutiliza la instancia sana si coincide el modelo).
     */
    fun start(port: Int, modelPath: String?, onState: (EngineState) -> Unit) {
        if (shuttingDown) {
            onState(EngineState.Failed("shutting down"))
            return
        }
        ioScope.launch {
            val existing = synchronized(lock) { handle }
            if (existing != null && isPidAlive(existing.pid)) {
                if (existing.port == port && existing.modelPath == modelPath &&
                    EngineHttpProbeClient.probeHealth(port, EngineHttpProbeClient.HEALTH_TIMEOUT_MS) != null
                ) {
                    withContext(Dispatchers.Main) { onState(EngineState.Ready(existing.pid, port)) }
                    return@launch
                }
                EngineProcessControl.terminateGracefully(existing.pid, ::isPidAlive)
                synchronized(lock) { if (handle?.pid == existing.pid) handle = null }
            }
            val myGen = synchronized(lock) { ++generation }
            val finalState = EngineStartPipeline.executeStart(
                context = context,
                appFilesDir = appFilesDir,
                pathPolicy = pathPolicy,
                workerClientProvider = workerClientProvider,
                port = port,
                modelPath = modelPath,
                myGen = myGen,
                isPidAlive = ::isPidAlive,
                isCancelled = { shuttingDown || synchronized(lock) { generation != myGen } },
                registerHandle = { pid ->
                    synchronized(lock) {
                        if (generation != myGen || shuttingDown) false
                        else {
                            handle = EngineHandle(pid, port, modelPath, myGen)
                            true
                        }
                    }
                },
                clearHandleIfPid = { pid ->
                    synchronized(lock) { if (handle?.pid == pid) handle = null }
                },
                onStarting = { withContext(Dispatchers.Main) { onState(EngineState.Starting(port)) } },
            )
            if (finalState is EngineState.Ready) {
                ioScope.launch {
                    EngineHttpProbeClient.adjustContextIfNeeded(
                        pid = finalState.pid,
                        port = finalState.port,
                        isCurrentGen = { synchronized(lock) { generation == myGen && !shuttingDown } },
                        isPidAlive = ::isPidAlive,
                    )
                }
            }
            withContext(Dispatchers.Main) { onState(finalState) }
        }
    }

    /** Expone la sonda `/health` para verificaciones externas síncronas. */
    fun probeHealth(port: Int, timeoutMs: Int): String? =
        EngineHttpProbeClient.probeHealth(port, timeoutMs)

    /** Detiene de forma ordenada el proceso activo y notifica en el hilo principal. */
    fun stop(onDone: (Boolean) -> Unit) {
        ioScope.launch {
            val h = synchronized(lock) {
                ++generation
                val current = handle
                handle = null
                current
            }
            val killed = if (h != null) EngineProcessControl.terminateGracefully(h.pid, ::isPidAlive) else true
            withContext(Dispatchers.Main) { onDone(killed) }
        }
    }

    /** Limpia recursos al destruir la app; lee y limpia `handle` bajo `lock` sin carreras. */
    fun shutdown() {
        shuttingDown = true
        val h = synchronized(lock) {
            ++generation
            val current = handle
            handle = null
            current
        }
        if (h != null) EngineProcessControl.sendSignal(h.pid, SIGTERM)
        ioScope.cancel()
    }

    companion object {
        const val ENGINE_PORT_DEFAULT = 8080
        private const val SIGTERM = 15
        private const val SIGKILL = 9
    }
}

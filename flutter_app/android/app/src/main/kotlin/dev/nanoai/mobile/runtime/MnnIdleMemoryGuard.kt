package dev.nanoai.mobile.runtime

import android.os.SystemClock
import android.util.Log
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.Job
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.sync.withLock

/**
 * QUÉ HACE: Administra la descarga preventiva por inactividad y presión de memoria
 * del runtime nativo MNN para evitar retener gigabytes de pesos en segundo plano.
 *
 * CÓMO FUNCIONA: Programa una corrutina acotada en [idleScope] mediante
 * [NativeMemoryGuard.launchAdaptiveIdleUnload] y valida bajo [LocalModelGate.mutex]
 * que no existan solicitudes ni inferencias activas antes de liberar MNN.
 *
 * POR QUÉ EXISTE: Separa la política de expiración ociosa y `trimMemory` de la
 * orquestación de cargas e inferencias en [MnnRuntimeSupervisor] (`< 200` líneas).
 */
internal class MnnIdleMemoryGuard(
    private val canUnload: () -> Boolean,
    private val releaseLocked: () -> Unit,
) {
    private val idleScope = CoroutineScope(SupervisorJob() + Dispatchers.IO)
    @Volatile private var lastActivityAt = 0L
    private var unloadJob: Job? = null

    /** Registra actividad reciente y reprograma el temporizador adaptativo de descarga. */
    fun touchAndSchedule() {
        lastActivityAt = SystemClock.elapsedRealtime()
        cancelScheduled()
        unloadJob = NativeMemoryGuard.launchAdaptiveIdleUnload(idleScope, 90_000L, { lastActivityAt }) { limitMs ->
            var released = false
            LocalModelGate.mutex.withLock {
                if (canUnload() && SystemClock.elapsedRealtime() - lastActivityAt >= limitMs) {
                    unloadJob = null
                    releaseLocked()
                    released = true
                }
            }
            if (released) Log.i("NanoMnnMemory", "MNN liberado por inactividad")
        }
    }

    /** Cancela el temporizador de descarga ociosa pendiente. */
    fun cancelScheduled() {
        unloadJob?.cancel()
        unloadJob = null
    }

    /** Libera pesos ociosos si la RAM disponible cae por debajo de 1 GiB antes de abrir otra app. */
    suspend fun trimIfLowMemory(): Boolean = LocalModelGate.mutex.withLock {
        if (!canUnload()) return@withLock false
        val availableKb = MnnGenerationPayload.readAvailableMemKb() ?: return@withLock false
        if (availableKb >= 1024L * 1024L) return@withLock false
        releaseLocked()
        Log.i("NanoMnnMemory", "idle runtime released before external dispatch; availableKb=$availableKb")
        true
    }

    /** Descarga pesos MNN si no hay solicitudes activas (invocado por `onTrimMemory`). */
    suspend fun unloadIfIdle(): Boolean = LocalModelGate.mutex.withLock {
        if (!canUnload()) return@withLock false
        releaseLocked()
        true
    }
}

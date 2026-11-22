package dev.nanoai.mobile

import android.content.Context
import android.util.Log
import kotlinx.coroutines.delay
import java.io.File

/**
 * Ejecuta la secuencia completa de arranque de `nanortime`: reutilización o cierre de
 * instancia previa, extracción del binario, verificación de puerto, intento primario y fallback.
 *
 * Responsabilidad única (SRP): desacoplar el flujo de inicio del manejo de estado y coroutines
 * en [EngineSupervisor].
 */
internal object EngineStartPipeline {

    private const val TAG = "EngineStartPipeline"

    /**
     * Orquesta el arranque y devuelve el estado final ([EngineSupervisor.EngineState.Ready] o `Failed`).
     */
    suspend fun executeStart(
        context: Context,
        appFilesDir: File,
        pathPolicy: SecurePathPolicy,
        workerClientProvider: () -> WorkerClient?,
        port: Int,
        modelPath: String?,
        myGen: Long,
        isPidAlive: (Int) -> Boolean,
        isCancelled: () -> Boolean,
        registerHandle: (pid: Int) -> Boolean,
        clearHandleIfPid: (pid: Int) -> Unit,
        onStarting: suspend () -> Unit,
    ): EngineSupervisor.EngineState {
        onStarting()
        val binary = runCatching {
            EngineBinaryAssetLocator.extractEngineBlocking(context, appFilesDir, pathPolicy)
        }.getOrElse { t ->
            return EngineSupervisor.EngineState.Failed("extract failed: ${t.message}")
        }
        val worker = workerClientProvider()
            ?: return EngineSupervisor.EngineState.Failed("WorkerService no conectado")

        if (!EngineHttpProbeClient.isPortAvailable(port)) {
            Log.w(TAG, "Puerto $port ocupado antes de iniciar; esperando liberación")
            delay(500)
        }

        var finalState = EngineHealthWaiter.launchAndAwaitHealth(
            context, appFilesDir, worker, binary, port, modelPath,
            fallbackMode = false, isPidAlive, isCancelled, registerHandle, clearHandleIfPid,
        )
        if (finalState is EngineSupervisor.EngineState.Failed && !modelPath.isNullOrBlank()) {
            Log.w(TAG, "Primary engine start failed (${finalState.reason}); retrying fallback mode")
            finalState = EngineHealthWaiter.launchAndAwaitHealth(
                context, appFilesDir, worker, binary, port, modelPath,
                fallbackMode = true, isPidAlive, isCancelled, registerHandle, clearHandleIfPid,
            )
        }
        return finalState
    }
}

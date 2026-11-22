package dev.nanoai.mobile

import android.content.Context
import kotlinx.coroutines.delay
import java.io.File

/**
 * Ejecuta el lanzamiento del proceso `nanortime` en `WorkerClient` y espera
 * de forma cooperativa la respuesta HTTP `GET /health`.
 *
 * Responsabilidad única (SRP): aislar la máquina de espera de arranque, detección
 * temprana de caída de PID, cancelación por cambio de generación y diagnóstico de logs.
 */
internal object EngineHealthWaiter {

    private const val HEALTH_POLL_MS = 250L
    private const val HEALTH_MAX_WAIT_MS = 60_000L
    private const val SIGTERM = 15

    /**
     * Lanza el binario en [worker] y sondea `/health` hasta obtener estado `Ready` o `Failed`.
     *
     * @param registerHandle Registra el PID activo bajo el `lock` del supervisor; devuelve `false`
     *   si la generación ya fue cancelada o el supervisor está apagándose.
     * @param clearHandleIfPid Limpia la referencia activa si el proceso muere o expira el timeout.
     * @param isCancelled Indica si otra operación invalidó esta generación.
     */
    suspend fun launchAndAwaitHealth(
        context: Context,
        appFilesDir: File,
        worker: WorkerClient,
        binary: File,
        port: Int,
        modelPath: String?,
        fallbackMode: Boolean,
        isPidAlive: (Int) -> Boolean,
        isCancelled: () -> Boolean,
        registerHandle: (pid: Int) -> Boolean,
        clearHandleIfPid: (pid: Int) -> Unit,
    ): EngineSupervisor.EngineState {
        val (argv, envp) = EngineProcessControl.buildLaunchSpec(
            context, appFilesDir, binary, port, modelPath, fallbackMode
        ) ?: return EngineSupervisor.EngineState.Failed("nativeLibraryDir ausente")

        val pid = try {
            worker.spawnDetached(
                binaryPath = binary.absolutePath,
                argv = argv,
                envp = envp,
                taskId = "nanortime-${System.currentTimeMillis()}",
            )
        } catch (t: Throwable) {
            return EngineSupervisor.EngineState.Failed("spawnEngine lanzó excepción: ${t.message}")
        }
        if (pid <= 0) {
            return EngineSupervisor.EngineState.Failed("spawnEngine devolvió PID inválido ($pid)")
        }
        if (!registerHandle(pid)) {
            EngineProcessControl.sendSignal(pid, SIGTERM)
            return EngineSupervisor.EngineState.Failed("cancelled")
        }

        val deadline = System.currentTimeMillis() + HEALTH_MAX_WAIT_MS
        while (System.currentTimeMillis() < deadline) {
            if (isCancelled()) {
                EngineProcessControl.terminateGracefully(pid, isPidAlive)
                return EngineSupervisor.EngineState.Failed("cancelled")
            }
            if (!isPidAlive(pid)) {
                clearHandleIfPid(pid)
                return EngineSupervisor.EngineState.Failed(
                    "nanortime terminó durante el arranque (PID $pid)${formatLogsSuffix(appFilesDir)}"
                )
            }
            if (EngineHttpProbeClient.probeHealth(port, EngineHttpProbeClient.HEALTH_TIMEOUT_MS) != null) {
                return EngineSupervisor.EngineState.Ready(pid, port)
            }
            delay(HEALTH_POLL_MS)
        }

        EngineProcessControl.terminateGracefully(pid, isPidAlive)
        clearHandleIfPid(pid)
        return EngineSupervisor.EngineState.Failed(
            "nanortime /health timeout tras ${HEALTH_MAX_WAIT_MS}ms en puerto $port${formatLogsSuffix(appFilesDir)}"
        )
    }

    /** Adjunta las últimas líneas de `nanortime_err.txt` si existen para facilitar el diagnóstico. */
    private fun formatLogsSuffix(appFilesDir: File): String {
        val logs = EngineProcessControl.readEngineErrorLogs(appFilesDir)
        return if (logs.isNotEmpty()) " Logs: $logs" else ""
    }
}

package dev.nanoai.mobile

import android.content.Context
import android.os.Build
import android.os.Process
import android.util.Log
import kotlinx.coroutines.delay
import java.io.File

/**
 * Utilidades de control de proceso, señales POSIX y construcción del comando de lanzamiento
 * para el binario nativo `nanortime`.
 *
 * Responsabilidad única (SRP): encapsular la interacción con PIDs, señales (`SIGTERM`/`SIGKILL`),
 * lectura de logs de error y armado de `argv`/`envp` según modo normal o fallback.
 */
internal object EngineProcessControl {

    private const val TAG = "EngineProcessControl"
    private const val SIGTERM = 15
    private const val SIGKILL = 9
    private const val TERM_GRACE_MS = 3_000L
    private const val KILL_POLL_MS = 100L

    /**
     * Comprueba si [pid] sigue activo consultando primero al `WorkerClient` y luego `/proc/<pid>`.
     */
    fun isPidAlive(workerClientProvider: () -> WorkerClient?, pid: Int): Boolean {
        if (pid <= 0) return false
        val worker = workerClientProvider()
        if (worker != null) {
            try {
                return worker.isPidAlive(pid)
            } catch (_: Throwable) {
                // Caer a inspección local en /proc si el canal IPC falla.
            }
        }
        return File("/proc/$pid").exists()
    }

    /**
     * Envía una señal POSIX al proceso; en API < 33 usa `Process.killProcess`.
     */
    fun sendSignal(pid: Int, signal: Int) {
        if (Build.VERSION.SDK_INT >= 33) {
            try {
                Process.sendSignal(pid, signal)
                return
            } catch (t: Throwable) {
                Log.w(TAG, "Process.sendSignal($pid, $signal) failed: ${t.message}")
            }
        }
        if (signal == SIGTERM || signal == SIGKILL) {
            Process.killProcess(pid)
        }
    }

    /**
     * Termina un proceso de forma ordenada (`SIGTERM`) y fuerza `SIGKILL` tras el periodo de gracia.
     */
    suspend fun terminateGracefully(pid: Int, isAlive: (Int) -> Boolean): Boolean {
        if (!isAlive(pid)) return true
        sendSignal(pid, SIGTERM)
        val deadline = System.currentTimeMillis() + TERM_GRACE_MS
        while (System.currentTimeMillis() < deadline) {
            if (!isAlive(pid)) return true
            delay(KILL_POLL_MS)
        }
        sendSignal(pid, SIGKILL)
        repeat(10) {
            if (!isAlive(pid)) return true
            delay(KILL_POLL_MS)
        }
        return !isAlive(pid)
    }

    /**
     * Calcula hilos óptimos evitando saturar núcleos pequeños en SoCs big.LITTLE.
     */
    fun determineOptimalThreads(): Int {
        val totalCores = Runtime.getRuntime().availableProcessors()
        return if (totalCores >= 6) {
            (totalCores / 2).coerceIn(2, 4)
        } else {
            totalCores.coerceIn(1, 4)
        }
    }

    /**
     * Lee las últimas líneas de diagnóstico escritas por `nanortime` en `nanortime_err.txt`.
     */
    fun readEngineErrorLogs(appFilesDir: File): String {
        return try {
            val errFile = File(appFilesDir, "nano/usr/tmp/nanortime_err.txt")
            if (errFile.exists() && errFile.length() > 0) {
                val content = errFile.readText().trim()
                if (content.length > 500) content.take(500) + "..." else content
            } else ""
        } catch (error: Throwable) {
            Log.w(TAG, "readEngineErrorLogs failed: ${error.message}")
            ""
        }
    }

    /**
     * Construye `(argv, envp)` para lanzar `nanortime` en modo servidor HTTP+SSE (`--server`).
     *
     * Conecta [EngineHealthWaiter] con el binario Rust `nanortime-cli` vía [WorkerClient.spawnDetached].
     * Usa únicamente flags reales del `Cli` de `nanortime-cli` (`--server`, `--bind`, `--port`,
     * `--model`, `--threads`, `--verbose`, `--no-model`) y evita flags de `llama-server`
     * inexistentes (`--host`, `--ctx-size`, `--no-mmap`) que abortarían el arranque en `clap`.
     */
    fun buildLaunchSpec(
        context: Context,
        appFilesDir: File,
        binary: File,
        port: Int,
        modelPath: String?,
        fallbackMode: Boolean,
    ): Pair<List<String>, List<String>>? {
        val nanoDir = File(appFilesDir, "nano")
        val tmpDir = File(nanoDir, "usr/tmp").apply { mkdirs() }
        val homeDir = File(nanoDir, "home").apply { mkdirs() }
        val nativeLibDir = File(context.applicationInfo.nativeLibraryDir)
        if (!nativeLibDir.exists()) return null

        val argv = mutableListOf(
            binary.absolutePath,
            "--server",
            "--bind", "127.0.0.1",
            "--port", port.toString(),
        )
        val modelFile = modelPath?.takeIf { it.isNotBlank() }?.let(::File)
        if (modelFile != null && modelFile.exists() && modelFile.isFile) {
            argv.add("--model")
            argv.add(modelFile.absolutePath)
            argv.add("--threads")
            if (fallbackMode) {
                argv.add("2")
                argv.add("--verbose")
            } else {
                val threads = dev.nanoai.mobile.runtime.HardwareTuningProfile.optimalGgufThreads(context)
                argv.add(threads.toString())
                // Solo precarga al page cache si hay > 4.5 GB RAM; en gama baja evita thrashing.
                if (dev.nanoai.mobile.runtime.NativeMemoryGuard.shouldPreloadGguf(context)) {
                    argv.add("--preload")
                }
            }
        } else {
            // Sin GGUF válido en disco, arranca model-free para responder /health y /cancel.
            argv.add("--no-model")
        }
        val ldPath = listOf(
            nativeLibDir.absolutePath,
            File(nanoDir, "usr/lib").absolutePath,
        ).joinToString(":")
        val envp = listOf(
            "LD_LIBRARY_PATH=$ldPath",
            "TMPDIR=${tmpDir.absolutePath}",
            "HOME=${homeDir.absolutePath}",
            "NANO_FILES_DIR=${nanoDir.absolutePath}",
        )
        return argv to envp
    }
}

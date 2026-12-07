package dev.nanoai.mobile.channels

import android.os.Handler
import android.util.Log
import dev.nanoai.mobile.SecurePathPolicy
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.async
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.ByteArrayOutputStream
import java.io.File
import java.io.InputStream
import java.util.concurrent.TimeUnit

/**
 * Delegado de [ExecBinChannelHandler] para rutas base, permisos ejecutables
 * y ejecución acotada de sondas (`probeExec`).
 *
 * Se conecta con [SecurePathPolicy] para validar rutas dentro del sandbox
 * de Nano y despacha resultados al hilo principal mediante [postResult] para
 * no bloquear el MethodChannel durante lecturas o esperas de procesos.
 */
internal class ExecBinProbeDelegate(
    private val filesDir: File,
    private val nativeLibDir: File,
    private val pathPolicy: SecurePathPolicy,
    private val ioScope: CoroutineScope,
    private val mainHandler: Handler,
) {
    companion object {
        private const val PROBE_TIMEOUT_SECONDS = 30L
        private const val PROBE_TIMEOUT_RC = 124
        private const val MAX_PROBE_OUTPUT_BYTES = 64 * 1024
        private const val TAG = "ExecBinChannel"
    }

    /** Publica una respuesta de [MethodChannel.Result] en el hilo principal. */
    internal inline fun postResult(
        result: MethodChannel.Result,
        crossinline block: (MethodChannel.Result) -> Unit,
    ) {
        mainHandler.post { block(result) }
    }

    /** Marca un binario dentro de Nano como ejecutable para todos los usuarios locales. */
    fun handleMakeExecutable(call: MethodCall, result: MethodChannel.Result) {
        val path = call.arguments as? String
        if (path == null) {
            result.error("bad_args", "path requerido", null)
            return
        }
        try {
            val f = pathPolicy.requireInsideNanoFiles(File(path), "path")
            val ok = f.setExecutable(true, false)
            Log.w(TAG, "makeExecutable path=${f.name} ownerCanExec=${f.canExecute()} set=$ok")
            result.success(ok)
        } catch (e: IllegalArgumentException) {
            result.error("bad_path", e.message, null)
        }
    }

    /** Devuelve y garantiza la existencia del directorio raíz `files/nano`. */
    fun handleGetFilesDir(result: MethodChannel.Result) {
        val base = File(filesDir.absolutePath, "nano")
        if (!base.exists()) base.mkdirs()
        result.success(base.absolutePath)
    }

    /** Devuelve `nativeLibraryDir` para binarios ejecutables bajo SELinux W^X. */
    fun handleGetNativeLibDir(result: MethodChannel.Result) {
        result.success(nativeLibDir.absolutePath)
    }

    /**
     * Ejecuta `probeExec` en [ioScope] con timeout de 30s para no congelar
     * el hilo principal del MethodChannel mientras el proceso responde.
     */
    fun handleProbeExec(call: MethodCall, result: MethodChannel.Result) {
        val spec = call.arguments as? Map<*, *>
        val path = spec?.get("path") as? String
        val args = spec?.get("args") as? List<*> ?: emptyList<Any?>()

        if (path == null) {
            result.error("bad_args", "path requerido", null)
            return
        }

        ioScope.launch {
            try {
                val executable = pathPolicy.requireInsideNanoFiles(File(path), "path")
                // Android 10+ / ColorOS bloquea execve() en files/ (error=13 EACCES);
                // lib*.so en nativeLibraryDir sí tiene permiso SELinux de ejecución.
                val mappedSo = when (executable.name) {
                    "cactus" -> "libcactus.so"
                    "proot" -> "libproot.so"
                    "busybox" -> "libbusybox.so"
                    else -> null
                }
                val resolvedBinary = if (mappedSo != null) {
                    File(nativeLibDir, mappedSo).takeIf { it.exists() } ?: executable
                } else {
                    executable
                }
                val cmd = ArrayList<String>(args.size + 1).apply {
                    add(resolvedBinary.absolutePath)
                    args.forEach { add(it.toString()) }
                }

                val pb = ProcessBuilder(cmd).redirectErrorStream(false)
                pb.environment()["LD_LIBRARY_PATH"] = listOfNotNull(
                    nativeLibDir.absolutePath,
                    pb.environment()["LD_LIBRARY_PATH"],
                ).joinToString(":")
                val process = pb.start()

                val stdoutDeferred = ioScope.async(Dispatchers.IO) {
                    readLimited(process.inputStream, MAX_PROBE_OUTPUT_BYTES)
                }
                val stderrDeferred = ioScope.async(Dispatchers.IO) {
                    readLimited(process.errorStream, MAX_PROBE_OUTPUT_BYTES)
                }

                val finished = withContext(Dispatchers.IO) {
                    process.waitFor(PROBE_TIMEOUT_SECONDS, TimeUnit.SECONDS)
                }

                var rc = if (finished) process.exitValue() else PROBE_TIMEOUT_RC
                if (!finished) {
                    Log.w(TAG, "probeExec timeout ${PROBE_TIMEOUT_SECONDS}s path=$path ? terminando proceso")
                    process.destroy()
                    if (!withContext(Dispatchers.IO) { process.waitFor(2, TimeUnit.SECONDS) }) {
                        process.destroyForcibly()
                        withContext(Dispatchers.IO) { process.waitFor() }
                    }
                    rc = PROBE_TIMEOUT_RC
                }

                val out = stdoutDeferred.await()
                val err = stderrDeferred.await()
                postResult(result) { it.success(mapOf("rc" to rc, "out" to out, "err" to err)) }
            } catch (e: IllegalArgumentException) {
                postResult(result) { it.error("bad_path", e.message, null) }
            } catch (e: Exception) {
                Log.w(TAG, "probeExec FAIL path=$path ex=$e")
                postResult(result) { it.success(mapOf("error" to "${e.javaClass.simpleName}: ${e.message}")) }
            }
        }
    }

    /** Lee un stream hasta [limitBytes] evitando agotar memoria ante salidas grandes. */
    private fun readLimited(input: InputStream, limitBytes: Int): String {
        val output = ByteArrayOutputStream()
        val buffer = ByteArray(8 * 1024)
        var total = 0
        while (true) {
            val remaining = limitBytes - total
            if (remaining <= 0) break
            val read = input.read(buffer, 0, minOf(buffer.size, remaining))
            if (read < 0) break
            output.write(buffer, 0, read)
            total += read
        }
        if (input.read() >= 0) {
            output.write("\n[truncated]".toByteArray(Charsets.UTF_8))
        }
        return output.toString(Charsets.UTF_8)
    }
}

package dev.nanoai.mobile.channels

import java.io.IOException
import java.util.concurrent.TimeUnit

/** Resultado de un comando root tipado. */
internal data class RootResult(val available: Boolean, val output: String)

/**
 * QUÉ HACE: Ejecuta comandos FIJOS con `su` (root) y devuelve su salida acotada.
 *
 * CÓMO FUNCIONA: Prueba rutas habituales de `su`, aplica timeout y nunca acepta
 * entrada del usuario ni un shell libre.
 *
 * POR QUÉ EXISTE: Backend root aislado (solo sideload) para diagnóstico propio.
 */
internal object RootShell {
    private val SU_PATHS = listOf(
        "su",
        "/system/bin/su",
        "/system/xbin/su",
        "/sbin/su",
    )

    /** Ejecuta [command] como root; si falla o expira, devuelve unavailable. */
    fun run(command: List<String>, timeoutMs: Long = 6000): RootResult {
        val line = command.joinToString(" ")
        for (su in SU_PATHS) {
            try {
                val process = ProcessBuilder(su, "-c", line)
                    .redirectErrorStream(true)
                    .start()
                val finished = process.waitFor(timeoutMs, TimeUnit.MILLISECONDS)
                if (!finished) {
                    process.destroyForcibly()
                    return RootResult(false, "timeout")
                }
                val output = process.inputStream.bufferedReader().use { it.readText() }
                if (output.contains("not found", ignoreCase = true) ||
                    output.contains("permission denied", ignoreCase = true)
                ) {
                    continue
                }
                return RootResult(true, output.take(64 * 1024))
            } catch (_: IOException) {
                // Prueba la siguiente ruta de su.
            } catch (_: SecurityException) {
                // Sin permiso de ejecución.
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
                return RootResult(false, "")
            }
        }
        return RootResult(false, "")
    }

    /** True solo si `id` confirma uid 0 (root real, no un su falso). */
    fun isRoot(): Boolean {
        val result = run(listOf("id"), timeoutMs = 4000)
        return result.available && result.output.contains("uid=0")
    }
}

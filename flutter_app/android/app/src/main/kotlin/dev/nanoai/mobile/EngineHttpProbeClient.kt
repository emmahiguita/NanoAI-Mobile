package dev.nanoai.mobile

import android.util.Log
import kotlinx.coroutines.delay
import java.io.BufferedReader
import java.io.InputStreamReader
import java.net.HttpURLConnection
import java.net.Socket
import java.net.URL

/**
 * Cliente HTTP y de red local para inspeccionar y ajustar el motor `nanortime`.
 *
 * Responsabilidad única (SRP): realizar sondas `/health`, consultas `/api/status`,
 * recargas de contexto `/reload` y verificación de disponibilidad de puerto TCP local.
 * No gestiona procesos ni hilos de ciclo de vida del supervisor.
 */
internal object EngineHttpProbeClient {

    private const val TAG = "EngineHttpProbeClient"
    const val HEALTH_TIMEOUT_MS = 2_000
    private const val CTX_MIN_USABLE = 2048
    private const val CTX_RELOAD_TARGET = 2048
    private const val CTX_STATUS_MAX_ATTEMPTS = 36
    private const val CTX_STATUS_POLL_MS = 5_000L
    private const val CTX_RELOAD_TIMEOUT_MS = 300_000

    /**
     * Consulta `GET http://127.0.0.1:<port>/health`.
     *
     * @return El cuerpo JSON si responde HTTP 200 con `"status":"ok"`, o `null` si aún no está listo.
     */
    fun probeHealth(port: Int, timeoutMs: Int): String? {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL("http://127.0.0.1:$port/health")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
            }
            if (conn.responseCode != 200) return null
            val body = BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
            if (body.contains("\"status\":\"ok\"")) body else null
        } catch (_: Throwable) {
            null
        } finally {
            conn?.disconnect()
        }
    }

    /**
     * Consulta `GET http://127.0.0.1:<port>/api/status` para inspeccionar estado del modelo.
     */
    fun getEngineStatus(port: Int, timeoutMs: Int): String? {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL("http://127.0.0.1:$port/api/status")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = timeoutMs
                readTimeout = timeoutMs
            }
            if (conn.responseCode != 200) return null
            BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
        } catch (_: Throwable) {
            null
        } finally {
            conn?.disconnect()
        }
    }

    /**
     * Solicita `POST /reload` cuando el motor arrancó con una ventana de contexto insuficiente.
     */
    fun reloadContext(port: Int, contextTokens: Int, timeoutMs: Int): Boolean {
        var conn: HttpURLConnection? = null
        return try {
            val url = URL("http://127.0.0.1:$port/reload")
            conn = (url.openConnection() as HttpURLConnection).apply {
                requestMethod = "POST"
                connectTimeout = 5_000
                readTimeout = timeoutMs
                doOutput = true
                setRequestProperty("Content-Type", "application/json")
            }
            val payload = """{"threads":4,"context_tokens":$contextTokens,"batch_size":256}"""
            conn.outputStream.use { it.write(payload.toByteArray(Charsets.UTF_8)) }
            if (conn.responseCode != 200) return false
            val resp = BufferedReader(InputStreamReader(conn.inputStream)).use { it.readText() }
            resp.contains("\"status\":\"reloaded\"")
        } catch (t: Throwable) {
            Log.w(TAG, "reloadContext failed: ${t.message}")
            false
        } finally {
            conn?.disconnect()
        }
    }

    /**
     * Extrae un entero de una respuesta JSON simple sin depender de un parser pesado.
     */
    fun extractJsonInt(body: String?, key: String): Int? {
        if (body.isNullOrEmpty()) return null
        val regex = Regex("\"$key\"\\s*:\\s*(\\d+)")
        return regex.find(body)?.groupValues?.getOrNull(1)?.toIntOrNull()
    }

    /**
     * Espera a que el motor cargue el modelo y amplía `context_size` si quedó por debajo de 2048.
     *
     * Se detiene automáticamente si cambia la generación del supervisor o el PID muere.
     */
    suspend fun adjustContextIfNeeded(
        pid: Int,
        port: Int,
        isCurrentGen: () -> Boolean,
        isPidAlive: (Int) -> Boolean,
    ) {
        repeat(CTX_STATUS_MAX_ATTEMPTS) {
            if (!isCurrentGen() || !isPidAlive(pid)) return
            val status = getEngineStatus(port, HEALTH_TIMEOUT_MS)
            if (status != null && status.contains("\"model_loaded\":true")) {
                val ctx = extractJsonInt(status, "context_size") ?: return
                if (ctx < CTX_MIN_USABLE) {
                    Log.i(TAG, "context_size=$ctx < $CTX_MIN_USABLE; reloading to $CTX_RELOAD_TARGET")
                    val ok = reloadContext(port, CTX_RELOAD_TARGET, CTX_RELOAD_TIMEOUT_MS)
                    Log.i(TAG, "context reload result: $ok")
                }
                return
            }
            delay(CTX_STATUS_POLL_MS)
        }
    }

    /**
     * Verifica si el puerto local `127.0.0.1:<port>` está libre intentando conectar un socket TCP.
     * Si la conexión falla, el puerto está disponible para iniciar un nuevo servidor.
     */
    fun isPortAvailable(port: Int): Boolean {
        return try {
            Socket("127.0.0.1", port).use { false }
        } catch (_: Throwable) {
            true
        }
    }
}

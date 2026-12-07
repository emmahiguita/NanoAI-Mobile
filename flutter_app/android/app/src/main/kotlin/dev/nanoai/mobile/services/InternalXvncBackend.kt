package dev.nanoai.mobile.services

import android.os.Process
import android.util.Log
import kotlinx.coroutines.delay
import java.io.File

/**
 * QUÉ HACE: Implementa [XServerBackend] ejecutando el binario nativo `Xvnc` (TigerVNC)
 * como proceso desvinculado bajo el worker `:nanoshell`.
 *
 * CÓMO FUNCIONA: Delega el cálculo de geometría y flags a [XvncLaunchConfig], vigila
 * el arranque mediante el PID en el worker y la existencia del socket UNIX X11 (sin
 * sondas TCP) y espera de forma acotada tras SIGKILL en [stop].
 *
 * POR QUÉ EXISTE: Separa la gestión de procesos de `Xvnc` de la interfaz [XServerBackend]
 * y de la configuración de arranque para mantener cada archivo `< 200` líneas.
 */
class InternalXvncBackend(
    private val usrDir: File,
    private val spawnBg: (binaryPath: String, argv: List<String>, envp: Map<String, String>) -> Long,
    private val vncPassword: String = "",
    private val isPidAlive: (Long) -> Boolean = { false },
    private val killPid: (Long) -> Boolean = { false },
) : XServerBackend {

    companion object {
        private const val TAG = "InternalXvncBackend"
    }

    @Volatile private var xvncPid: Long = -1
    @Volatile private var resolvedWidth = 0
    @Volatile private var resolvedHeight = 0
    private val endpoint = XDisplayEndpoint(
        display = 1,
        host = null,
        transport = XTransport.UNIX,
    )

    override val fbWidth: Int get() = resolvedWidth
    override val fbHeight: Int get() = resolvedHeight

    @Volatile override var lastError: String? = null
        private set

    /** Arranca `Xvnc` con la geometría resuelta y registra el PID devuelto por el worker. */
    override suspend fun start(
        env: Map<String, String>,
        width: Int,
        height: Int,
    ): Boolean {
        val (geoW, geoH) = XvncLaunchConfig.resolveGeometry(width, height)
        resolvedWidth = geoW
        resolvedHeight = geoH
        val argv = XvncLaunchConfig.buildArgv(
            usrDir = usrDir,
            display = endpoint.display,
            rfbPort = rfbPort,
            geoW = geoW,
            geoH = geoH,
            vncPassword = vncPassword,
        )
        lastError = null
        xvncPid = spawnBg("${usrDir.absolutePath}/bin/Xvnc", argv, env)
        if (xvncPid <= 0) lastError = "spawnBg de Xvnc devolvió PID inválido ($xvncPid)"
        return xvncPid > 0
    }

    /** Espera a que el socket X11 aparezca y el proceso permanezca vivo tras estabilizar. */
    override suspend fun awaitReady(): Boolean {
        val maxTimeoutMs = 15_000L
        val start = System.currentTimeMillis()
        val xSock = File(usrDir, "tmp/.X11-unix/X${endpoint.display}")

        while (System.currentTimeMillis() - start < maxTimeoutMs) {
            if (!isAlive()) {
                lastError = "Xvnc (PID $xvncPid) murió durante el arranque " +
                    "(status capturado por el reaper del worker en logcat)"
                Log.e(TAG, lastError!!)
                return false
            }
            if (xSock.exists()) {
                delay(200)
                if (!isAlive()) {
                    lastError = "Xvnc (PID $xvncPid) murió tras crear el socket X11 " +
                        "(fallo post-bind de libs/xkb)"
                    Log.e(TAG, lastError!!)
                    return false
                }
                Log.i(TAG, "Xvnc listo: PID vivo + socket X11 estable")
                return true
            }
            delay(100)
        }
        lastError = "Xvnc no creó el socket X11 en $maxTimeoutMs ms"
        Log.e(TAG, lastError!!)
        return false
    }

    /** Finaliza `Xvnc` vía worker (o fallback local) y espera hasta 2 s a que muera. */
    override suspend fun stop() {
        if (xvncPid <= 0) return
        val delegated = killPid(xvncPid)
        if (delegated) {
            Log.i(TAG, "Xvnc PID $xvncPid terminated (delegado al worker)")
        } else {
            try {
                Process.killProcess(xvncPid.toInt())
                Log.i(TAG, "Xvnc PID $xvncPid terminated (fallback local)")
            } catch (e: Exception) {
                Log.w(TAG, "kill Xvnc PID $xvncPid: ${e.message}")
            }
        }
        val deadline = System.currentTimeMillis() + 2000L
        while (System.currentTimeMillis() < deadline && isAlive()) {
            delay(50)
        }
        xvncPid = -1
    }

    override fun getEndpoint(): XDisplayEndpoint = endpoint

    override fun isAlive(): Boolean {
        val pid = xvncPid
        return pid > 0 && isPidAlive(pid)
    }
}

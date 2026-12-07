package dev.nanoai.mobile.controllers

import android.util.Log
import dev.nanoai.mobile.DesktopSessionManager
import dev.nanoai.mobile.RuntimeHeartbeat
import dev.nanoai.mobile.WorkerClient
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import java.io.File

/**
 * QUÉ HACE: Coordina el ciclo de vida de alto nivel del escritorio X11 (`start`, `stop`,
 * `launchApp` y `getStatus`) desacoplando [DesktopSessionManager] de `MainActivity`.
 *
 * CÓMO FUNCIONA: Protege sesiones concurrentes con un contador de generación bajo [lock],
 * delega spawn/liveness/kill al worker `:nanoshell` y construye el snapshot de estado
 * mediante [DesktopStatusBuilder].
 *
 * POR QUÉ EXISTE: Garantiza cancelación limpia de arranques obsoletos y evita colgar
 * consultas de estado cuando `ioScope` ya fue destruido.
 */
class DesktopController(
    private val appFilesDir: File,
    private val workerClientProvider: () -> WorkerClient?,
    private val ioScopeProvider: () -> CoroutineScope?,
) {
    private val lock = Any()
    @Volatile private var activeSession: DesktopSessionManager? = null
    private var generation = 0L

    /** Inicia el escritorio en segundo plano; reemplaza y detiene cualquier sesión previa. */
    fun start(
        vncPassword: String = "",
        width: Int = 0,
        height: Int = 0,
        onStatus: (String) -> Unit = {},
        onReady: () -> Unit = {},
        onError: (String) -> Unit = {},
    ) {
        val usrDir = File(appFilesDir, "nano/usr")
        lateinit var session: DesktopSessionManager
        val startGeneration: Long

        synchronized(lock) {
            activeSession?.stop()
            generation++
            startGeneration = generation
            session = DesktopSessionManager(
                usrDir = usrDir,
                vncPassword = vncPassword,
                spawnBg = { bin, argv, envp ->
                    if (!isCurrent(session, startGeneration)) {
                        -1L
                    } else {
                        val taskId = "desktop_${System.currentTimeMillis()}"
                        val client = workerClientProvider()
                        if (client == null) {
                            Log.e("desktop", "worker no disponible para $bin")
                            -1L
                        } else {
                            client.spawnDetached(
                                bin,
                                argv,
                                envp.map { "${it.key}=${it.value}" },
                                taskId,
                            ).toLong()
                        }
                    }
                },
                isPidAlive = { pid -> workerClientProvider()?.isPidAlive(pid.toInt()) ?: false },
                killPidDelegate = { pid -> workerClientProvider()?.killPid(pid.toInt()) ?: false },
            )
            activeSession = session
        }

        session.start(
            width = width,
            height = height,
            onStatus = onStatus,
            onReady = {
                if (isCurrent(session, startGeneration)) onReady() else session.stop()
            },
            onError = { msg ->
                if (clearIfCurrent(session, startGeneration)) onError(msg)
            },
        )
    }

    /** Detiene la sesión activa o limpia el heartbeat si la app resucitó tras kill del OS. */
    fun stop() {
        val session: DesktopSessionManager?
        synchronized(lock) {
            generation++
            session = activeSession
            activeSession = null
        }
        if (session != null) {
            session.stop()
        } else {
            RuntimeHeartbeat.markCleanShutdown(File(appFilesDir, "nano"))
        }
    }

    /** Lanza una aplicación gráfica permitida dentro de la sesión de escritorio activa. */
    fun launchApp(app: String): Boolean {
        val session = synchronized(lock) { activeSession }
        return session?.launchApp(app) ?: false
    }

    /** Consulta el estado del escritorio en IO (o responde offline si el scope cerró). */
    fun getStatus(callback: (Map<String, Any?>) -> Unit) {
        val scope = ioScopeProvider()
        if (scope == null) {
            callback(DesktopStatusBuilder.build(appFilesDir, null))
            return
        }
        scope.launch {
            callback(DesktopStatusBuilder.build(appFilesDir, activeSession))
        }
    }

    private fun isCurrent(session: DesktopSessionManager, expectedGeneration: Long): Boolean =
        synchronized(lock) { activeSession === session && generation == expectedGeneration }

    private fun clearIfCurrent(session: DesktopSessionManager, expectedGeneration: Long): Boolean =
        synchronized(lock) {
            if (activeSession !== session || generation != expectedGeneration) return@synchronized false
            activeSession = null
            true
        }
}

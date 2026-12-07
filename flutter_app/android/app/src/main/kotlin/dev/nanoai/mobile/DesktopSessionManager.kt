package dev.nanoai.mobile

import android.util.Log
import dev.nanoai.mobile.desktop.DesktopAppLauncher
import dev.nanoai.mobile.desktop.DesktopPids
import dev.nanoai.mobile.desktop.DesktopSessionBootstrapper
import dev.nanoai.mobile.desktop.DesktopWatchdog
import dev.nanoai.mobile.services.InternalXvncBackend
import dev.nanoai.mobile.services.XServerBackend
import kotlinx.coroutines.runBlocking
import java.io.File
import kotlin.concurrent.thread

/**
 * QUÉ HACE: Orquesta la sesión completa del escritorio Linux X11 (`Xvnc`, Openbox,
 * `tint2`, `pcmanfm` y `dbus`) con arranque idempotente, lanzamiento de apps y parada limpia.
 *
 * CÓMO FUNCIONA: Coordina [DesktopSessionBootstrapper], [DesktopAppLauncher] y
 * [DesktopWatchdog] unificando la limpieza de procesos y backend en [teardownState].
 *
 * POR QUÉ EXISTE: Centraliza el estado de sesión X11 y evita procesos huérfanos o
 * apagados parciales manteniéndose por debajo de 200 líneas.
 */
class DesktopSessionManager(
    private val usrDir: File,
    private val vncPassword: String = "",
    private val spawnBg: (binaryPath: String, argv: List<String>, envp: Map<String, String>) -> Long,
    private val isPidAlive: (Long) -> Boolean = { false },
    private val killPidDelegate: (Long) -> Boolean = { false },
) {
    companion object {
        private const val TAG = "desktop-session"
        const val DEFAULT_WIDTH = 1280
        const val DEFAULT_HEIGHT = 720
        const val DESKTOP_CONFIG_VERSION = 9
        private const val DESKTOP_CONFIG_MARKER = "nano/home/.nano-managed/desktop-config.version"

        /** Verifica si la configuración gestionada coincide con [DESKTOP_CONFIG_VERSION]. */
        fun isManagedConfigCurrent(appFilesDir: File): Boolean = try {
            File(appFilesDir, DESKTOP_CONFIG_MARKER).readText().trim().toIntOrNull() ==
                DESKTOP_CONFIG_VERSION
        } catch (_: Exception) {
            false
        }
    }

    private val pids = DesktopPids()
    @Volatile private var running = false
    @Volatile private var stopRequested = false
    @Volatile private var starting = false
    @Volatile private var stage: String = "idle"
    @Volatile private var lastError: String? = null
    @Volatile private var lastWmEnv: MutableMap<String, String> = mutableMapOf()

    val currentStage: String get() = stage
    val currentError: String? get() = lastError
    val isRunning: Boolean get() = running
    val endpoint get() = backend.getEndpoint()
    val rfbPort get() = backend.rfbPort
    val isBackendAlive get() = backend.isAlive()

    private val backend: XServerBackend =
        InternalXvncBackend(usrDir, spawnBg, vncPassword, isPidAlive, killPidDelegate)
    private val launcher = DesktopAppLauncher(usrDir, spawnBg, isPidAlive, killPidDelegate)
    private val bootstrapper = DesktopSessionBootstrapper(usrDir, backend, pids, launcher, isPidAlive)
    private val watchdog = DesktopWatchdog(usrDir, backend, pids, launcher, spawnBg, isPidAlive)

    /** Inicia la sesión de escritorio en segundo plano de forma idempotente. */
    @Synchronized
    fun start(
        width: Int = DEFAULT_WIDTH,
        height: Int = DEFAULT_HEIGHT,
        onStatus: (String) -> Unit = {},
        onReady: () -> Unit = {},
        onError: (msg: String) -> Unit = {},
    ): Boolean {
        if (running || starting) {
            Log.w(TAG, "Desktop ya corriendo o arrancando")
            if (running) onReady()
            return true
        }
        stopRequested = false
        starting = true
        stage = "starting"
        lastError = null
        thread(name = "desktop-start", isDaemon = true) {
            startInternal(onStatus, onReady, onError, width, height)
        }
        return true
    }

    /** Detiene todos los procesos X11 y marca apagado limpio en el heartbeat. */
    @Synchronized
    fun stop() {
        stopRequested = true
        if (!running && !starting && pids.openbox <= 0 && pids.terminal <= 0) {
            usrDir.parentFile?.let { RuntimeHeartbeat.markCleanShutdown(it) }
            return
        }
        Log.i(TAG, "Deteniendo Desktop…")
        teardownState(newStage = "idle")
        usrDir.parentFile?.let { RuntimeHeartbeat.markCleanShutdown(it) }
    }

    fun dispose() = stop()

    fun isAppInstalled(app: String): Boolean = launcher.isAppInstalled(app)

    fun launchApp(app: String): Boolean {
        if (!running || lastWmEnv.isEmpty()) {
            Log.w(TAG, "launchApp($app): desktop no corriendo o env no listo")
            return false
        }
        return launcher.launchApp(app, lastWmEnv)
    }

    private fun startInternal(
        onStatus: (String) -> Unit,
        onReady: () -> Unit,
        onError: (String) -> Unit,
        width: Int,
        height: Int,
    ) {
        try {
            val result = bootstrapper.bootstrap(
                width = width,
                height = height,
                configVersion = DESKTOP_CONFIG_VERSION,
                onStatus = onStatus,
                onStage = { stage = it },
                abortIfStopped = { s -> abortIfStopped(s, onError) },
                onFail = { msg -> failStart(msg, onError) },
            ) ?: return

            lastWmEnv = result.wmEnv
            val aborted = synchronized(this) {
                if (stopRequested) {
                    true
                } else {
                    running = true
                    starting = false
                    stage = "ready"
                    lastError = null
                    false
                }
            }
            if (aborted) {
                teardownState(newStage = "stopped")
                onError("Desktop start abortado en before-ready")
                return
            }

            usrDir.parentFile?.let { RuntimeHeartbeat.markAlive(it) }
            watchdog.start(rfbPort, { lastWmEnv }, { running && !stopRequested }) { err ->
                running = false
                stage = "failed"
                lastError = err
            }
            val msg = "Escritorio listo en ${result.displayStr}"
            Log.i(TAG, msg)
            onStatus(msg)
            onReady()
        } catch (e: Exception) {
            Log.e(TAG, "startInternal: excepción no esperada", e)
            failStart("Error interno al iniciar escritorio: ${e.javaClass.simpleName}: ${e.message}", onError)
        }
    }

    private fun failStart(msg: String, onError: (String) -> Unit) {
        lastError = msg
        teardownState(newStage = "failed")
        onError(msg)
    }

    private fun abortIfStopped(stageName: String, onError: (String) -> Unit = {}): Boolean {
        if (!stopRequested) return false
        Log.i(TAG, "start abortado por stopRequested en $stageName")
        val msg = "Desktop start abortado en $stageName"
        lastError = msg
        teardownState(newStage = "stopped")
        onError(msg)
        return true
    }

    @Synchronized
    private fun teardownState(newStage: String) {
        watchdog.stop()
        launcher.killPid(pids.terminal); pids.terminal = -1
        launcher.killPid(pids.openbox); pids.openbox = -1
        launcher.killPid(pids.tint2); pids.tint2 = -1
        launcher.killPid(pids.pcmanfm); pids.pcmanfm = -1
        launcher.killPid(pids.dbus); pids.dbus = -1
        running = false
        runBlocking { backend.stop() }
        starting = false
        stage = newStage
    }
}

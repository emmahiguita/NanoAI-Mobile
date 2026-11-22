package dev.nanoai.mobile.desktop

import android.util.Log
import dev.nanoai.mobile.services.XServerBackend
import java.io.File
import java.io.IOException
import kotlin.concurrent.thread

/**
 * Watchdog granular para la sesión X11: vigila el backend Xvnc y re-lanza
 * individualmente los daemons caídos (`terminal`, `openbox`, `tint2`, `pcmanfm`)
 * sin reiniciar toda la sesión salvo fallo crítico de Xvnc/WM/panel.
 */
class DesktopWatchdog(
    private val usrDir: File,
    private val backend: XServerBackend,
    private val pids: DesktopPids,
    private val launcher: DesktopAppLauncher,
    private val spawnBg: (String, List<String>, Map<String, String>) -> Long,
    private val isPidAlive: (Long) -> Boolean,
) {
    companion object {
        private const val TAG = "desktop-watchdog"
        private const val POLL_INTERVAL_MS = 5000L
        private const val MAX_COMPONENT_RESTARTS = 2
    }

    private var watchdogThread: Thread? = null

    /** Inicia el hilo daemon de vigilancia mientras [isActive] sea `true`. */
    fun start(
        vncPort: Int,
        wmEnvProvider: () -> Map<String, String>,
        isActive: () -> Boolean,
        onSessionFailed: (String) -> Unit,
    ) {
        stop()
        watchdogThread = thread(name = "desktop-watchdog", isDaemon = true) {
            var terminalRestarts = 0
            var openboxRestarts = 0
            var tint2Restarts = 0
            var pcmanfmRestarts = 0

            while (isActive()) {
                try {
                    Thread.sleep(POLL_INTERVAL_MS)
                    if (!isActive()) break
                    if (!backend.isAlive()) {
                        throw IOException("proceso Xvnc muerto (isAlive=false)")
                    }
                    val wmEnv = wmEnvProvider()

                    if (pids.terminal > 0 && !isPidAlive(pids.terminal)) {
                        if (terminalRestarts >= MAX_COMPONENT_RESTARTS) {
                            Log.e(TAG, "Watchdog: terminal agotó $MAX_COMPONENT_RESTARTS reintentos")
                            pids.terminal = -1
                        } else {
                            terminalRestarts++
                            pids.terminal = -1
                            val term = launcher.firstExistingTerminal()
                            if (term != null && wmEnv.isNotEmpty()) {
                                term.file.setExecutable(true, false)
                                pids.terminal = spawnBg(term.file.absolutePath, term.argv, wmEnv)
                                Log.i(TAG, "Watchdog: terminal re-lanzado PID=${pids.terminal}")
                            }
                        }
                    }

                    if (pids.openbox > 0 && !isPidAlive(pids.openbox)) {
                        if (openboxRestarts >= MAX_COMPONENT_RESTARTS) {
                            throw IOException("openbox agotó $MAX_COMPONENT_RESTARTS reintentos")
                        }
                        openboxRestarts++
                        pids.openbox = restartBinary("bin/openbox", listOf("openbox"), wmEnv)
                    }

                    if (pids.tint2 > 0 && !isPidAlive(pids.tint2)) {
                        if (tint2Restarts >= MAX_COMPONENT_RESTARTS) {
                            throw IOException("tint2 agotó $MAX_COMPONENT_RESTARTS reintentos")
                        }
                        tint2Restarts++
                        val cfg = File(usrDir.parentFile, "home/.config/tint2/tint2rc")
                        pids.tint2 = restartBinary("bin/tint2", listOf("tint2", "-c", cfg.absolutePath), wmEnv)
                    }

                    if (pids.pcmanfm > 0 && !isPidAlive(pids.pcmanfm)) {
                        if (pcmanfmRestarts >= MAX_COMPONENT_RESTARTS) {
                            Log.e(TAG, "Watchdog: pcmanfm agotó $MAX_COMPONENT_RESTARTS reintentos")
                            pids.pcmanfm = -1
                        } else {
                            pcmanfmRestarts++
                            pids.pcmanfm = restartBinary("bin/pcmanfm", listOf("pcmanfm", "--desktop"), wmEnv)
                        }
                    }
                } catch (_: InterruptedException) {
                    break
                } catch (e: Exception) {
                    if (!isActive()) break
                    Log.w(TAG, "Watchdog: sesión gráfica inválida: ${e.message}")
                    onSessionFailed("Sesión gráfica dejó de responder: ${e.message} (puerto $vncPort)")
                    break
                }
            }
            Log.i(TAG, "Watchdog terminado")
        }
    }

    private fun restartBinary(relPath: String, argv: List<String>, wmEnv: Map<String, String>): Long {
        val bin = File(usrDir, relPath)
        if (!bin.exists() || wmEnv.isEmpty()) return -1
        bin.setExecutable(true, false)
        val newPid = spawnBg(bin.absolutePath, argv, wmEnv)
        Log.i(TAG, "Watchdog: ${bin.name} re-lanzado PID=$newPid")
        return newPid
    }

    /** Interrumpe el hilo del watchdog de forma limpia. */
    fun stop() {
        watchdogThread?.interrupt()
        watchdogThread = null
    }
}

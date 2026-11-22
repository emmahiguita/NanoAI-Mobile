package dev.nanoai.mobile.desktop

import android.util.Log
import dev.nanoai.mobile.services.XServerBackend
import java.io.File
import java.io.IOException
import kotlinx.coroutines.runBlocking

/**
 * Ejecuta la secuencia ordenada de arranque de la sesión X11:
 * limpieza X11 -> `Xvnc` -> espera RFB -> provisión de configs -> `dbus` + `openbox`
 * -> wallpaper/iconos/`tint2`/terminal -> validación de procesos vivos.
 */
class DesktopSessionBootstrapper(
    private val usrDir: File,
    private val backend: XServerBackend,
    private val pids: DesktopPids,
    private val launcher: DesktopAppLauncher,
    private val isPidAlive: (Long) -> Boolean,
) {
    companion object {
        private const val TAG = "desktop-bootstrap"
    }

    data class BootstrapResult(
        val displayStr: String,
        val wmEnv: MutableMap<String, String>,
        val fbWidth: Int,
        val fbHeight: Int,
    )

    /** Ejecuta la secuencia completa; lanza [IOException] o retorna `null` si aborta/falla. */
    fun bootstrap(
        width: Int,
        height: Int,
        configVersion: Int,
        onStatus: (String) -> Unit,
        onStage: (String) -> Unit,
        abortIfStopped: (String) -> Boolean,
        onFail: (String) -> Unit,
    ): BootstrapResult? {
        val tmpDir = File(usrDir, "tmp").also { it.mkdirs() }
        if (abortIfStopped("before-clean")) return null
        DesktopEnvBuilder.cleanX11Runtime(tmpDir)
        DesktopEnvBuilder.ensureTmpLink(tmpDir)

        val endpointInfo = backend.getEndpoint()
        val host = endpointInfo.host ?: ""
        val displayStr = if (host.isNotEmpty()) "$host:${endpointInfo.display}" else ":${endpointInfo.display}"
        val wmEnv = DesktopEnvBuilder.baseEnv(usrDir, displayStr)

        onStatus("Iniciando backend gráfico (Xvnc)...")
        onStage("xvnc")
        if (!runBlocking { backend.start(DesktopEnvBuilder.baseEnv(usrDir, displayStr), width, height) }) {
            onFail("Fallo al iniciar el backend del servidor X11.")
            return null
        }

        onStatus("Esperando puerto RFB/VNC...")
        onStage("rfb")
        if (abortIfStopped("before-vnc-wait")) return null
        if (!runBlocking { backend.awaitReady() }) {
            val msg = backend.lastError
                ?: "Servidor X11 no arrancó a tiempo (Xvnc no abrió el puerto RFB). Revisa dependencias nativas (libs/xkb)."
            onFail(msg)
            return null
        }

        val resolvedW = if (backend.fbWidth > 0) backend.fbWidth else width
        val resolvedH = if (backend.fbHeight > 0) backend.fbHeight else height

        onStatus("DISPLAY=$displayStr válido — iniciando entorno de escritorio…")
        onStage("wm")
        if (abortIfStopped("before-wm")) return null
        DesktopConfigCoordinator.provisionAll(usrDir, resolvedW, resolvedH, configVersion)

        launcher.launchDBusSession(tmpDir, wmEnv, pids)
        launcher.launchWindowManager(wmEnv, pids, onStatus)
        Thread.sleep(200)
        if (pids.openbox > 0 && !isPidAlive(pids.openbox)) {
            Log.w(TAG, "openbox PID=${pids.openbox} murió tras el spawn — re-lanzando")
            launcher.launchWindowManager(wmEnv, pids, onStatus)
        }
        if (abortIfStopped("after-openbox-wait")) return null

        launcher.launchWallpaper(wmEnv)
        launcher.launchDesktopIcons(wmEnv, pids)
        launcher.launchTint2(wmEnv, pids)
        launcher.launchTerminal(wmEnv, pids, onStatus)
        if (abortIfStopped("after-terminal-spawn")) return null

        verifyGraphicalComponents()
        if (abortIfStopped("before-ready")) return null

        return BootstrapResult(displayStr, wmEnv, resolvedW, resolvedH)
    }

    private fun verifyGraphicalComponents() {
        Thread.sleep(150)
        val dead = mutableListOf<String>()
        if (pids.openbox <= 0 || !isPidAlive(pids.openbox)) dead.add("openbox")
        if (pids.tint2 > 0 && !isPidAlive(pids.tint2)) dead.add("tint2")
        if (pids.pcmanfm > 0 && !isPidAlive(pids.pcmanfm)) dead.add("pcmanfm")
        if (pids.terminal > 0 && !isPidAlive(pids.terminal)) dead.add("terminal")
        if (dead.isNotEmpty()) {
            throw IOException("Componentes gráficos no permanecieron vivos: ${dead.joinToString()}")
        }
    }
}

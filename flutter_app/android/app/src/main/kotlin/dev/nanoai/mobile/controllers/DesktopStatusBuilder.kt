package dev.nanoai.mobile.controllers

import dev.nanoai.mobile.DesktopSessionManager
import dev.nanoai.mobile.RuntimeHeartbeat
import java.io.File

/**
 * QUÉ HACE: Construye el mapa de estado del escritorio Linux (sesión activa, alcance
 * real del backend X11, extras gráficos, apps instaladas y bandera de kill del OS).
 *
 * CÓMO FUNCIONA: Verifica presencia real de binarios ELF en `nano/usr` y el estado de
 * vida reportado por [DesktopSessionManager] sin ejecutar sondas TCP contra VNC.
 *
 * POR QUÉ EXISTE: Separa la inspección de inventario/estado en disco fuera del control
 * de ciclo de vida y generaciones en [DesktopController] (`< 200` líneas).
 */
internal object DesktopStatusBuilder {

    /** Construye el payload serializable de `getStatus` para el canal de escritorio. */
    fun build(appFilesDir: File, session: DesktopSessionManager?): Map<String, Any?> {
        val running = session?.isRunning == true
        val usrDir = File(appFilesDir, "nano/usr")
        val configCurrent = DesktopSessionManager.isManagedConfigCurrent(appFilesDir)
        val port = if (running) session?.rfbPort ?: 5901 else 5901
        val reachable = running && (session?.isBackendAlive == true) && configCurrent

        return mapOf(
            "running" to running,
            "reachable" to reachable,
            "ready" to reachable,
            "port" to port,
            "installed" to File(usrDir, "bin/Xvnc").exists(),
            "desktopConfigCurrent" to configCurrent,
            "desktopConfigVersion" to DesktopSessionManager.DESKTOP_CONFIG_VERSION,
            "graphicalExtras" to hasGraphicalExtras(usrDir),
            "apps" to installedApps(usrDir),
            "stage" to (session?.currentStage ?: "idle"),
            "lastError" to session?.currentError,
            "wasKilledByOs" to RuntimeHeartbeat.wasKilledByOs(File(appFilesDir, "nano")),
        )
    }

    private fun hasGraphicalExtras(usrDir: File): Boolean =
        File(usrDir, "bin/pcmanfm").exists() &&
            File(usrDir, "bin/feh").exists() &&
            File(usrDir, "bin/mousepad").exists() &&
            File(usrDir, "bin/dbus-launch").exists() &&
            File(usrDir, "libexec/gvfsd-trash").exists() &&
            File(usrDir, "bin/tint2").exists()

    private fun installedApps(usrDir: File): Map<String, Boolean> = mapOf(
        "lxterminal" to File(usrDir, "bin/lxterminal").exists(),
        "pcmanfm" to File(usrDir, "bin/pcmanfm").exists(),
        "mousepad" to File(usrDir, "bin/mousepad").exists(),
        "xpdf" to File(usrDir, "bin/xpdf").exists(),
        "file-roller" to File(usrDir, "bin/file-roller").exists(),
        "feh" to File(usrDir, "bin/feh").exists(),
    )
}

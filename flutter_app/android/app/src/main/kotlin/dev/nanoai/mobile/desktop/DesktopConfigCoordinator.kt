package dev.nanoai.mobile.desktop

import android.util.Log
import java.io.File
import java.io.IOException

/**
 * Coordina el aprovisionamiento de todos los archivos administrados por Nano
 * (`openbox`, `themerc`, `gtk-3.0`, `lxterminal`, `tint2`, `pcmanfm`, wallpaper)
 * y valida que no queden vacíos ni ausentes antes de lanzar la sesión X11.
 */
object DesktopConfigCoordinator {
    private const val TAG = "desktop-config"

    fun provisionAll(usrDir: File, fbWidth: Int, fbHeight: Int, configVersion: Int) {
        DesktopEnvBuilder.ensureGlibSchemas(usrDir)
        val panelHeight = DesktopTint2Provisioner.desktopPanelHeight(fbWidth, fbHeight)
        DesktopOpenboxProvisioner.setupOpenboxMenu(usrDir)
        DesktopOpenboxProvisioner.setupOpenboxRc(usrDir, fbWidth, fbHeight, panelHeight)
        DesktopWallpaperGenerator.setupWallpaper(usrDir, fbWidth, fbHeight)
        DesktopOpenboxTheme.setupGtkTheme(usrDir)
        DesktopOpenboxTheme.setupLxTerminalConfig(usrDir)
        DesktopTint2Provisioner.setupTint2Config(usrDir, fbWidth, fbHeight)
        DesktopPcmanfmProvisioner.setupPcmanfmDesktop(usrDir)

        val homeDir = File(usrDir.parentFile, "home")
        val required = listOf(
            ".config/openbox/menu.xml",
            ".config/openbox/rc.xml",
            ".themes/NanoMobile/openbox-3/themerc",
            ".config/gtk-3.0/settings.ini",
            ".config/lxterminal/lxterminal.conf",
            ".config/tint2/tint2rc",
            ".config/pcmanfm/default/pcmanfm.conf",
            ".config/libfm/libfm.conf",
            ".nano-wallpaper.png",
        ).map { File(homeDir, it) }
        val missing = required.filter { !it.isFile || it.length() == 0L }
        if (missing.isNotEmpty()) {
            throw IOException("Configuración Nano incompleta: ${missing.joinToString { it.name }}")
        }
        DesktopEnvBuilder.writeManagedText(
            File(homeDir, ".nano-managed/desktop-config.version"),
            "$configVersion\n",
        )
        Log.i(TAG, "desktop config version=$configVersion aplicada")
    }
}

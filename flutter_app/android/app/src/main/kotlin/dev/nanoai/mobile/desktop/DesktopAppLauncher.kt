package dev.nanoai.mobile.desktop

import android.util.Log
import java.io.File

/** PIDs activos de los daemons X11 de la sesión de escritorio. */
class DesktopPids {
    @Volatile var openbox: Long = -1
    @Volatile var terminal: Long = -1
    @Volatile var tint2: Long = -1
    @Volatile var pcmanfm: Long = -1
    @Volatile var dbus: Long = -1
}

/** Especificación de binario y argumentos para la terminal gráfica. */
data class TerminalLaunch(val file: File, val argv: List<String>)

/**
 * Lanzador y terminador de procesos X11/GTK sobre el worker `:nanoshell`.
 *
 * Aplica allowlist estricta para `launchApp`, valida magic ELF y delega
 * `isPidAlive` / `killPidDelegate` al worker propietario de los procesos.
 */
class DesktopAppLauncher(
    private val usrDir: File,
    private val spawnBg: (binaryPath: String, argv: List<String>, envp: Map<String, String>) -> Long,
    private val isPidAlive: (Long) -> Boolean,
    private val killPidDelegate: (Long) -> Boolean,
) {
    companion object {
        private const val TAG = "desktop-launcher"
    }

    /** Resuelve appId -> (binario, argv) con allowlist estricta. */
    fun appBinary(app: String): Pair<File, List<String>>? = when (app) {
        "lxterminal" -> File(usrDir, "bin/lxterminal") to listOf(
            "lxterminal", "--title=Terminal", "-e", "sh", "-c",
            "cd \"${File(usrDir.parentFile, "home").absolutePath}\"; exec bash -i",
        )
        "pcmanfm" -> File(usrDir, "bin/pcmanfm") to listOf("pcmanfm")
        "mousepad" -> File(usrDir, "bin/mousepad") to listOf("mousepad")
        "xpdf" -> File(usrDir, "bin/xpdf") to listOf("xpdf")
        "file-roller" -> File(usrDir, "bin/file-roller") to listOf("file-roller")
        "feh" -> File(usrDir, "bin/feh") to listOf("feh")
        else -> null
    }

    /** Verifica si el binario de [app] existe y es un ELF válido. */
    fun isAppInstalled(app: String): Boolean {
        val (binary, _) = appBinary(app) ?: return false
        return DesktopEnvBuilder.isElf(binary)
    }

    /** Lanza una app gráfica permitida con el entorno activo [wmEnv]. */
    fun launchApp(app: String, wmEnv: Map<String, String>): Boolean {
        val (binary, argv) = appBinary(app) ?: run {
            Log.w(TAG, "launchApp: app fuera de allowlist: $app")
            return false
        }
        if (!DesktopEnvBuilder.isElf(binary)) {
            Log.w(TAG, "launchApp: $app no existe o no es ELF")
            return false
        }
        binary.setExecutable(true, false)
        val pid = spawnBg(binary.absolutePath, argv, wmEnv)
        Log.i(TAG, "launchApp($app) PID=$pid")
        return pid > 0
    }

    /** Selecciona la primera terminal ELF disponible (`lxterminal` o `xterm`). */
    fun firstExistingTerminal(): TerminalLaunch? {
        val homeDir = File(usrDir.parentFile, "home")
        val hud = "python3 ${File(homeDir, ".hud.py").absolutePath}"
        val shellCmd = "cd \"${homeDir.absolutePath}\"; $hud; exec bash -i"
        val candidates = listOf(
            TerminalLaunch(
                File(usrDir, "bin/lxterminal"),
                listOf("lxterminal", "--title=Terminal", "-e", "sh", "-c", shellCmd),
            ),
            TerminalLaunch(
                File(usrDir, "bin/xterm"),
                listOf("xterm", "-title", "Terminal", "-fn", "fixed", "-bg", "#030711", "-fg", "#E9F1FA", "-e", "sh", "-c", shellCmd),
            ),
        )
        return candidates.firstOrNull { DesktopEnvBuilder.isElf(it.file) }
    }

    fun launchDBusSession(tmpDir: File, wmEnv: MutableMap<String, String>, pids: DesktopPids) {
        val dbusBin = File(usrDir, "bin/dbus-daemon")
        if (!dbusBin.exists()) return
        dbusBin.setExecutable(true, false)
        val dbusSock = File(tmpDir, "dbus-session.sock")
        pids.dbus = spawnBg(
            dbusBin.absolutePath,
            listOf("dbus-daemon", "--session", "--nofork", "--address=unix:path=${dbusSock.absolutePath}"),
            wmEnv,
        )
        if (pids.dbus > 0) {
            wmEnv["DBUS_SESSION_BUS_ADDRESS"] = "unix:path=${dbusSock.absolutePath}"
            Log.i(TAG, "dbus-daemon PID=${pids.dbus}")
        } else {
            Log.w(TAG, "dbus-daemon no arrancó — gvfs/papelera deshabilitados")
        }
    }

    fun launchWindowManager(wmEnv: Map<String, String>, pids: DesktopPids, onStatus: (String) -> Unit): Boolean {
        val openboxBin = File(usrDir, "bin/openbox")
        if (!openboxBin.exists()) {
            Log.w(TAG, "openbox no encontrado")
            return false
        }
        openboxBin.setExecutable(true, false)
        pids.openbox = spawnBg(openboxBin.absolutePath, listOf("openbox"), wmEnv)
        Log.i(TAG, "openbox PID=${pids.openbox}")
        onStatus("openbox arrancado (PID=${pids.openbox})")
        return true
    }

    fun launchWallpaper(wmEnv: Map<String, String>) {
        val fehBin = File(usrDir, "bin/feh")
        val (wallpaper, wallFlag) = DesktopWallpaperGenerator.wallpaperForLaunch(usrDir)
        if (fehBin.exists() && wallpaper.exists()) {
            val pid = spawnBg(fehBin.absolutePath, listOf("feh", wallFlag, wallpaper.absolutePath), wmEnv)
            Log.i(TAG, "feh wallpaper aplicado ($wallFlag ${wallpaper.name}, PID=$pid)")
        }
    }

    fun launchDesktopIcons(wmEnv: Map<String, String>, pids: DesktopPids) {
        val pcBin = File(usrDir, "bin/pcmanfm")
        if (!pcBin.exists()) {
            Log.w(TAG, "pcmanfm no instalado — escritorio sin iconos este arranque")
            return
        }
        pcBin.setExecutable(true, false)
        pids.pcmanfm = spawnBg(pcBin.absolutePath, listOf("pcmanfm", "--desktop"), wmEnv)
        Log.i(TAG, "pcmanfm --desktop PID=${pids.pcmanfm}")
    }

    fun launchTint2(wmEnv: Map<String, String>, pids: DesktopPids) {
        val tint2Bin = File(usrDir, "bin/tint2")
        if (!tint2Bin.exists()) {
            Log.w(TAG, "tint2 no instalado — panel omitido este arranque")
            return
        }
        tint2Bin.setExecutable(true, false)
        val config = File(usrDir.parentFile, "home/.config/tint2/tint2rc")
        pids.tint2 = spawnBg(tint2Bin.absolutePath, listOf("tint2", "-c", config.absolutePath), wmEnv)
        Log.i(TAG, "tint2 panel PID=${pids.tint2}")
    }

    fun launchTerminal(wmEnv: Map<String, String>, pids: DesktopPids, onStatus: (String) -> Unit) {
        val terminal = firstExistingTerminal()
        if (terminal == null) {
            Log.w(TAG, "terminal gráfica no encontrada")
            return
        }
        terminal.file.setExecutable(true, false)
        pids.terminal = spawnBg(terminal.file.absolutePath, terminal.argv, wmEnv)
        Log.i(TAG, "terminal ${terminal.file.name} PID=${pids.terminal}")
        onStatus("terminal ${terminal.file.name} arrancada (PID=${pids.terminal})")
        Thread.sleep(500)
        // Verifica liveness vía worker (:nanoshell), no con /proc local.
        if (pids.terminal > 0 && !isPidAlive(pids.terminal)) {
            Log.w(TAG, "terminal ${terminal.file.name} PID=${pids.terminal} murió a los 500ms — re-lanzando")
            pids.terminal = spawnBg(terminal.file.absolutePath, terminal.argv, wmEnv)
            Log.i(TAG, "terminal ${terminal.file.name} re-lanzado PID=${pids.terminal}")
        }
    }

    fun killPid(pid: Long) {
        if (pid <= 0) return
        if (killPidDelegate(pid)) return
        try {
            android.os.Process.killProcess(pid.toInt())
        } catch (e: Exception) {
            Log.w(TAG, "kill $pid: ${e.message}")
        }
    }
}

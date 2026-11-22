package dev.nanoai.mobile.desktop

import android.util.Log
import java.io.File
import java.nio.file.Files
import java.nio.file.StandardCopyOption

/**
 * Provisiona `pcmanfm --desktop`, `libfm.conf`, globs MIME para `.desktop`
 * y los accesos directos en `~/Escritorio` sin sobrescribir `user-dirs.dirs`.
 */
object DesktopPcmanfmProvisioner {
    private const val TAG = "desktop-pcmanfm"

    /** Configura `pcmanfm`, `libfm`, globs MIME y `~/Escritorio`. */
    fun setupPcmanfmDesktop(usrDir: File) {
        try {
            val homeDir = File(usrDir.parentFile, "home")
            val userDirs = File(homeDir, ".config/user-dirs.dirs")
            val configuredDesktop = if (userDirs.isFile) {
                userDirs.readLines().firstOrNull {
                    it.trimStart().startsWith("XDG_DESKTOP_DIR=")
                }?.substringAfter('=')?.trim()?.trim('"')
                    ?.replace("\$HOME", homeDir.absolutePath)
            } else {
                null
            }
            val deskDir = File(
                configuredDesktop?.takeIf { it.isNotBlank() }
                    ?: File(homeDir, "Escritorio").absolutePath,
            ).also { it.mkdirs() }

            if (!userDirs.exists()) {
                DesktopEnvBuilder.writeManagedText(
                    userDirs,
                    "XDG_DESKTOP_DIR=\"${deskDir.absolutePath}\"\n",
                )
            }

            ensureMimeGlobs(usrDir, homeDir)
            ensureGioLaunchDesktop(usrDir)
            syncDesktopShortcuts(homeDir, deskDir)

            val confDir = File(homeDir, ".config/pcmanfm/default").also { it.mkdirs() }
            DesktopEnvBuilder.writeManagedText(
                File(confDir, "desktop-items-0.conf"),
                """
                    [*]
                    wallpaper_mode=crop
                    wallpaper=${homeDir.absolutePath}/.nano-wallpaper.png
                    desktop_bg=#08131F
                    desktop_fg=#E8F0F6
                    desktop_shadow=#000000
                    desktop_font=DejaVu Sans Bold 13
                    show_trash=0
                    show_documents=0
                    show_wm_menu=1
                    sort_by=2
                    sort_type=0
                """.trimIndent(),
            )
            DesktopEnvBuilder.writeManagedText(
                File(confDir, "pcmanfm.conf"),
                """
                    [desktop]
                    wallpaper_mode=crop
                    wallpaper=${homeDir.absolutePath}/.nano-wallpaper.png
                    desktop_font=DejaVu Sans Bold 13
                """.trimIndent(),
            )
            val libfmDir = File(homeDir, ".config/libfm").also { it.mkdirs() }
            DesktopEnvBuilder.writeManagedText(
                File(libfmDir, "libfm.conf"),
                """
                    [config]
                    single_click=1
                    quick_exec=1
                    use_trash=0
                    confirm_del=1
                    thumbnail_local=1
                    thumbnail_max=2048

                    [ui]
                    big_icon_size=64
                    small_icon_size=36
                    thumbnail_size=128
                    pane_icon_size=36
                    show_thumbnail=1
                """.trimIndent(),
            )
            Log.i(TAG, "pcmanfm desktop: ${deskDir.absolutePath} con ${deskDir.listFiles()?.size ?: 0} iconos")
        } catch (e: Exception) {
            Log.w(TAG, "setupPcmanfmDesktop: ${e.message}")
        }
    }

    private fun ensureMimeGlobs(usrDir: File, homeDir: File) {
        listOf(File(usrDir, "share/mime"), File(homeDir, ".local/share/mime")).forEach { mDir ->
            mDir.mkdirs()
            val g2 = File(mDir, "globs2")
            if (!g2.exists()) DesktopEnvBuilder.writeManagedText(g2, "50:application/x-desktop:*.desktop\n")
            val g1 = File(mDir, "globs")
            if (!g1.exists()) DesktopEnvBuilder.writeManagedText(g1, "application/x-desktop:*.desktop\n")
        }
    }

    private fun ensureGioLaunchDesktop(usrDir: File) {
        val libexec = File(usrDir, "libexec/gio-launch-desktop")
        if (!libexec.exists()) return
        libexec.setExecutable(true, false)
        val binTarget = File(usrDir, "bin/gio-launch-desktop")
        if (binTarget.exists()) return
        try {
            Files.createSymbolicLink(binTarget.toPath(), libexec.toPath())
        } catch (_: Exception) {
            try {
                Files.copy(libexec.toPath(), binTarget.toPath(), StandardCopyOption.REPLACE_EXISTING)
                binTarget.setExecutable(true, false)
            } catch (_: Exception) {}
        }
    }

    private fun syncDesktopShortcuts(homeDir: File, deskDir: File) {
        val appsDir = File(homeDir, ".local/share/applications")
        listOf(
            "nano-terminal.desktop",
            "nano-archivos.desktop",
            "nano-editor.desktop",
            "nano-info.desktop",
        ).forEach { name ->
            val src = File(appsDir, name)
            val dst = File(deskDir, name)
            if (src.exists()) {
                src.setExecutable(true, false)
                Files.copy(src.toPath(), dst.toPath(), StandardCopyOption.REPLACE_EXISTING)
                dst.setExecutable(true, false)
            }
        }
        deskDir.listFiles { _, fName -> fName.endsWith(".desktop") }?.forEach { f ->
            f.setExecutable(true, false)
        }
    }
}

package dev.nanoai.mobile.desktop

import android.util.Log
import java.io.File

/**
 * Provisiona los `.desktop` administrados por Nano, los iconos PNG y `tint2rc`.
 */
object DesktopTint2Provisioner {
    private const val TAG = "desktop-tint2"

    /** Altura física del panel superior Linux derivada del framebuffer activo. */
    fun desktopPanelHeight(fbWidth: Int, fbHeight: Int): Int =
        (minOf(fbWidth, fbHeight) * 12 / 100).coerceIn(72, 112)

    /** Genera los accesos `.desktop`, iconos PNG y configuración `tint2rc`. */
    fun setupTint2Config(usrDir: File, fbWidth: Int, fbHeight: Int) {
        try {
            val homeDir = File(usrDir.parentFile, "home")
            val panelHeight = desktopPanelHeight(fbWidth, fbHeight)
            val launcherIconSize = (panelHeight * 68 / 100).coerceIn(48, 78)
            val taskHeight = (panelHeight - 20).coerceAtLeast(52)
            val appsDir = File(homeDir, ".local/share/applications").also { it.mkdirs() }
            val iconDir = File(homeDir, ".local/share/icons/nano-mobile")

            val terminalIcon = File(iconDir, "terminal.png").also { DesktopWallpaperGenerator.writeLauncherIcon(it, "terminal") }
            val filesIcon = File(iconDir, "files.png").also { DesktopWallpaperGenerator.writeLauncherIcon(it, "files") }
            val editorIcon = File(iconDir, "editor.png").also { DesktopWallpaperGenerator.writeLauncherIcon(it, "editor") }
            val infoIcon = File(iconDir, "info.png").also { DesktopWallpaperGenerator.writeLauncherIcon(it, "info") }

            fun desktopEntry(name: String, exec: String, icon: String) =
                """
                [Desktop Entry]
                Type=Application
                Name=$name
                Exec=$exec
                Icon=$icon
                Terminal=false
                Path=${homeDir.absolutePath}
                Categories=Utility;
                """.trimIndent()

            val lxterminalBin = File(usrDir, "bin/lxterminal").absolutePath
            val pcmanfmBin = File(usrDir, "bin/pcmanfm").absolutePath
            val mousepadBin = File(usrDir, "bin/mousepad").absolutePath
            val python3Bin = File(usrDir, "bin/python3").absolutePath

            DesktopEnvBuilder.writeManagedText(
                File(appsDir, "nano-terminal.desktop"),
                desktopEntry("Terminal", "$lxterminalBin --title=Terminal -e sh -c \"cd '${homeDir.absolutePath}'; exec bash -i\"", terminalIcon.absolutePath),
            )
            DesktopEnvBuilder.writeManagedText(
                File(appsDir, "nano-archivos.desktop"),
                desktopEntry("Archivos", "$pcmanfmBin \"${homeDir.absolutePath}\"", filesIcon.absolutePath),
            )
            DesktopEnvBuilder.writeManagedText(
                File(appsDir, "nano-editor.desktop"),
                desktopEntry("Editor", mousepadBin, editorIcon.absolutePath),
            )
            DesktopEnvBuilder.writeManagedText(
                File(appsDir, "nano-info.desktop"),
                desktopEntry(
                    "Nano Info",
                    "$lxterminalBin --title=\"Nano Info\" -e sh -c \"cd '${homeDir.absolutePath}'; $python3Bin .hud.py --full; printf '\\n'; exec bash -i\"",
                    infoIcon.absolutePath,
                ),
            )

            val tint2Dir = File(homeDir, ".config/tint2").also { it.mkdirs() }
            DesktopEnvBuilder.writeManagedText(
                File(tint2Dir, "tint2rc"),
                buildTint2Rc(panelHeight, launcherIconSize, taskHeight, appsDir),
            )
            Log.i(TAG, "tint2rc mobile ${panelHeight}px undocked + launchers PNG escritos")
        } catch (e: Exception) {
            Log.w(TAG, "setupTint2Config: ${e.message}")
        }
    }

    private fun buildTint2Rc(
        panelHeight: Int,
        launcherIconSize: Int,
        taskHeight: Int,
        appsDir: File,
    ): String = """
        # Nano Linux Mobile — tint2

        # Background 1: panel
        rounded = 0
        border_width = 1
        border_sides = T
        background_color = #08131F 100
        border_color = #23465D 100

        # Background 2: active task
        rounded = 10
        border_width = 1
        background_color = #12364A 100
        border_color = #2CB7D8 100

        # Background 3: urgent task
        rounded = 10
        border_width = 1
        background_color = #593044 100
        border_color = #F0718C 100

        panel_items = TC
        panel_size = 100% $panelHeight
        panel_margin = 0 0
        panel_padding = 8 5 8
        panel_background_id = 1
        panel_position = top center horizontal
        panel_layer = top
        panel_dock = 0
        panel_monitor = all
        strut_policy = none
        wm_menu = 1

        launcher_icon_theme = hicolor
        launcher_icon_size = $launcherIconSize
        launcher_padding = 14 8 14
        launcher_background_id = 0
        launcher_tooltip = 1
        launcher_item_app = ${File(appsDir, "nano-terminal.desktop").absolutePath}
        launcher_item_app = ${File(appsDir, "nano-archivos.desktop").absolutePath}
        launcher_item_app = ${File(appsDir, "nano-editor.desktop").absolutePath}
        launcher_item_app = ${File(appsDir, "nano-info.desktop").absolutePath}

        taskbar_padding = 5 3 5
        taskbar_background_id = 0
        task_icon = 1
        task_text = 1
        task_centered = 1
        task_maximum_size = 260 $taskHeight
        task_font = DejaVu Sans 17
        task_font_color = #D7E4EC 100
        task_active_font_color = #78E4F6 100
        task_iconified_font_color = #74879A 85
        task_background_id = 0
        task_active_background_id = 2
        task_urgent_background_id = 3
        task_iconified_background_id = 0

        time1_format = %H:%M
        time1_font = DejaVu Sans Bold 18
        clock_font_color = #78E4F6 100
        clock_padding = 14 16
        clock_background_id = 0
        clock_tooltip = Nano Linux

        tooltip_font = DejaVu Sans 16
        tooltip_background_id = 1
        tooltip_font_color = #E8F0F6 100
        tooltip_padding = 8 6
    """.trimIndent()
}

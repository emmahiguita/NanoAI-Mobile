package dev.nanoai.mobile.desktop

import android.util.Log
import java.io.File

/**
 * Provisiona temas visuales planos (Openbox `themerc`, GTK3 `settings.ini` y
 * `lxterminal.conf`) optimizados para renderizado rápido sobre Xvnc táctil.
 */
object DesktopOpenboxTheme {
    private const val TAG = "desktop-theme"

    /** Escribe el tema `NanoMobile` para Openbox 3 (colores planos sin sombras). */
    fun setupOpenboxTheme(homeDir: File) {
        val themeDir = File(homeDir, ".themes/NanoMobile/openbox-3").also { it.mkdirs() }
        DesktopEnvBuilder.writeManagedText(
            File(themeDir, "themerc"),
            """
                ! Nano Linux Mobile — Openbox 3
                border.width: 1
                padding.width: 14
                padding.height: 12
                window.handle.width: 6
                window.active.title.bg: flat solid
                window.active.title.bg.color: #0B1B2B
                window.inactive.title.bg: flat solid
                window.inactive.title.bg.color: #08131F
                window.active.label.bg: parentrelative
                window.inactive.label.bg: parentrelative
                window.active.label.text.color: #F2F7FB
                window.inactive.label.text.color: #8091A3
                window.active.border.color: #2CB7D8
                window.inactive.border.color: #203447
                window.active.client.color: #0A111A
                window.inactive.client.color: #0A111A
                window.active.handle.bg: flat solid
                window.active.handle.bg.color: #0B1B2B
                window.inactive.handle.bg: flat solid
                window.inactive.handle.bg.color: #08131F
                window.active.grip.bg: parentrelative
                window.inactive.grip.bg: parentrelative
                window.active.button.unpressed.bg: flat solid
                window.active.button.unpressed.bg.color: #123047
                window.active.button.hover.bg: flat solid
                window.active.button.hover.bg.color: #19607A
                window.active.button.pressed.bg: flat solid
                window.active.button.pressed.bg.color: #22A7C7
                window.active.button.unpressed.image.color: #E8F7FB
                window.active.button.hover.image.color: #FFFFFF
                window.active.button.pressed.image.color: #041017
                window.inactive.button.unpressed.bg: flat solid
                window.inactive.button.unpressed.bg.color: #101E2B
                window.inactive.button.unpressed.image.color: #718397
                menu.items.bg: flat solid
                menu.items.bg.color: #0A1521
                menu.items.text.color: #E8F0F6
                menu.items.active.bg: flat solid
                menu.items.active.bg.color: #12364A
                menu.items.active.text.color: #78E4F6
                menu.items.disabled.text.color: #536476
                menu.border.width: 1
                menu.border.color: #28506A
                menu.overlap.x: 0
                menu.overlap.y: 0
                menu.title.bg: flat solid
                menu.title.bg.color: #0B1B2B
                menu.title.text.color: #78E4F6
                osd.bg: flat solid
                osd.bg.color: #0A1521
                osd.label.bg: parentrelative
                osd.label.text.color: #F2F7FB
                osd.border.width: 1
                osd.border.color: #2CB7D8
            """.trimIndent(),
        )
    }

    /** Configura tema oscuro GTK3 con fuente legible para interacción táctil. */
    fun setupGtkTheme(usrDir: File) {
        try {
            val gtkDir = File(File(usrDir.parentFile, "home"), ".config/gtk-3.0")
                .also { it.mkdirs() }
            DesktopEnvBuilder.writeManagedText(
                File(gtkDir, "settings.ini"),
                """
                    [Settings]
                    gtk-theme-name=Adwaita-dark
                    gtk-icon-theme-name=Adwaita
                    gtk-font-name=DejaVu Sans 18
                    gtk-application-prefer-dark-theme=1
                    gtk-enable-animations=0
                    gtk-toolbar-style=GTK_TOOLBAR_ICONS
                    gtk-button-images=1
                    gtk-menu-images=1
                """.trimIndent(),
            )
            Log.i(TAG, "GTK settings.ini escrito")
        } catch (e: Exception) {
            Log.w(TAG, "setupGtkTheme: ${e.message}")
        }
    }

    /** Configura paleta y fuente de `lxterminal`. */
    fun setupLxTerminalConfig(usrDir: File) {
        try {
            val lxDir = File(File(usrDir.parentFile, "home"), ".config/lxterminal")
                .also { it.mkdirs() }
            DesktopEnvBuilder.writeManagedText(
                File(lxDir, "lxterminal.conf"),
                """
                    [general]
                    fontname=DejaVu Sans Mono 18
                    bgcolor=#030711
                    fgcolor=#E9F1FA
                    scrollback=5000
                    cursorblinks=true
                    disallowbold=true
                    selectbyword=true
                """.trimIndent(),
            )
            Log.i(TAG, "lxterminal.conf escrito")
        } catch (e: Exception) {
            Log.w(TAG, "setupLxTerminalConfig: ${e.message}")
        }
    }
}

package dev.nanoai.mobile.desktop

import android.util.Log
import java.io.File

/**
 * Provisiona `menu.xml` y `rc.xml` de Openbox con dimensiones adaptativas
 * según la orientación del framebuffer (`fbWidth`, `fbHeight`).
 */
object DesktopOpenboxProvisioner {
    private const val TAG = "desktop-openbox"

    /** Escribe el menú contextual de Openbox (`~/.config/openbox/menu.xml`). */
    fun setupOpenboxMenu(usrDir: File) {
        try {
            val homeDir = File(usrDir.parentFile, "home")
            val obDir = File(homeDir, ".config/openbox").also { it.mkdirs() }
            DesktopEnvBuilder.writeManagedText(
                File(obDir, "menu.xml"),
                """
                    <?xml version="1.0" encoding="UTF-8"?>
                    <openbox_menu xmlns="http://openbox.org/3.4/menu">
                      <menu id="root-menu" label="Nano Linux">
                        <separator label="APLICACIONES"/>
                        <item label="Terminal">
                          <action name="Execute"><execute>lxterminal --title=Terminal -e sh -c "cd '${homeDir.absolutePath}'; exec bash -i"</execute></action>
                        </item>
                        <item label="Archivos">
                          <action name="Execute"><execute>pcmanfm "${homeDir.absolutePath}"</execute></action>
                        </item>
                        <item label="Editor">
                          <action name="Execute"><execute>mousepad</execute></action>
                        </item>
                        <separator label="SISTEMA"/>
                        <item label="Información de Nano">
                          <action name="Execute"><execute>lxterminal --title="Nano Info" -e sh -c "cd '${homeDir.absolutePath}'; python3 .hud.py --full; printf '\n'; exec bash -i"</execute></action>
                        </item>
                        <item label="Mostrar Escritorio">
                          <action name="ToggleShowDesktop"/>
                        </item>
                        <item label="Recargar escritorio">
                          <action name="Reconfigure"/>
                        </item>
                      </menu>
                    </openbox_menu>
                """.trimIndent(),
            )
            Log.i(TAG, "openbox menu.xml escrito")
        } catch (e: Exception) {
            Log.w(TAG, "setupOpenboxMenu: ${e.message}")
        }
    }

    /** Escribe `rc.xml` y el tema `NanoMobile` calculando márgenes y tamaños adaptativos. */
    fun setupOpenboxRc(usrDir: File, fbWidth: Int, fbHeight: Int, panelHeight: Int) {
        try {
            val homeDir = File(usrDir.parentFile, "home")
            val obDir = File(homeDir, ".config/openbox").also { it.mkdirs() }
            val availableHeight = (fbHeight - panelHeight).coerceAtLeast(320)
            val isLandscape = fbWidth > fbHeight

            val winWidth = if (isLandscape) {
                (fbWidth * 68 / 100).coerceIn(480, (fbWidth - 48).coerceAtLeast(320))
            } else {
                (fbWidth * 86 / 100).coerceIn(320, (fbWidth - 24).coerceAtLeast(320))
            }
            val winHeight = if (isLandscape) {
                (availableHeight * 64 / 100).coerceIn(300, (availableHeight - 32).coerceAtLeast(260))
            } else {
                (availableHeight * 48 / 100).coerceIn(260, (availableHeight - 32).coerceAtLeast(260))
            }

            fun appRule(classPattern: String): String = """
                    <application class="$classPattern" type="normal">
                      <position force="yes"><x>center</x><y>center</y><monitor>all</monitor></position>
                      <size><width>$winWidth</width><height>$winHeight</height></size>
                      <maximized>no</maximized>
                      <decor>yes</decor>
                    </application>
            """.trimIndent()

            fun fontBlock(place: String, weight: String): String =
                """<font place="$place"><name>DejaVu Sans</name><size>16</size><weight>$weight</weight></font>"""

            DesktopEnvBuilder.writeManagedText(
                File(obDir, "rc.xml"),
                """
                    <?xml version="1.0" encoding="UTF-8"?>
                    <openbox_config xmlns="http://openbox.org/3.4/rc">
                      <theme>
                        <name>NanoMobile</name>
                        <titleLayout>NLIMC</titleLayout>
                        <keepBorder>yes</keepBorder>
                        ${fontBlock("ActiveWindow", "Bold")}
                        ${fontBlock("InactiveWindow", "Normal")}
                        ${fontBlock("MenuHeader", "Bold")}
                        ${fontBlock("MenuItem", "Normal")}
                        ${fontBlock("OnScreenDisplay", "Bold")}
                      </theme>
                      <focus><focusNew>yes</focusNew><followMouse>no</followMouse><raiseOnFocus>yes</raiseOnFocus></focus>
                      <placement><policy>Smart</policy><center>yes</center><monitor>Primary</monitor></placement>
                      <margins><top>$panelHeight</top><bottom>0</bottom><left>0</left><right>0</right></margins>
                      <keyboard>
                        <chainQuitKey>C-g</chainQuitKey>
                        <keybind key="A-F4"><action name="Close"/></keybind>
                        <keybind key="A-Tab"><action name="NextWindow"/></keybind>
                        <keybind key="C-Menu S-F10"><action name="ShowMenu"><menu>root-menu</menu></action></keybind>
                      </keyboard>
                      <mouse>
                        <context name="Root"><mousebind button="Right" action="Press"><action name="ShowMenu"><menu>root-menu</menu></action></mousebind></context>
                        <context name="Frame"><mousebind button="Left" action="Press"><action name="Focus"/><action name="Raise"/></mousebind></context>
                        <context name="Client"><mousebind button="Left" action="Press"><action name="Focus"/><action name="Raise"/></mousebind></context>
                        <context name="Titlebar">
                          <mousebind button="Left" action="Press"><action name="Focus"/><action name="Raise"/></mousebind>
                          <mousebind button="Left" action="Drag"><action name="Move"/></mousebind>
                          <mousebind button="Left" action="DoubleClick"><action name="ToggleMaximize"/></mousebind>
                        </context>
                        <context name="Close">
                          <mousebind button="Left" action="Press"><action name="Focus"/><action name="Raise"/><action name="Unshade"/></mousebind>
                          <mousebind button="Left" action="Click"><action name="Close"/></mousebind>
                        </context>
                        <context name="Iconify">
                          <mousebind button="Left" action="Press"><action name="Focus"/><action name="Raise"/><action name="Unshade"/></mousebind>
                          <mousebind button="Left" action="Click"><action name="Iconify"/></mousebind>
                        </context>
                        <context name="Maximize">
                          <mousebind button="Left" action="Press"><action name="Focus"/><action name="Raise"/><action name="Unshade"/></mousebind>
                          <mousebind button="Left" action="Click"><action name="ToggleMaximize"/></mousebind>
                        </context>
                      </mouse>
                      <applications>
                    ${appRule("Lxterminal")}
                    ${appRule("*ousepad*")}
                    ${appRule("*cmanfm*")}
                      </applications>
                      <menu><file>menu.xml</file><hideDelay>250</hideDelay><middle>no</middle></menu>
                    </openbox_config>
                """.trimIndent(),
            )
            DesktopOpenboxTheme.setupOpenboxTheme(homeDir)
            Log.i(TAG, "openbox rc.xml + themerc NanoMobile escritos")
        } catch (e: Exception) {
            Log.w(TAG, "setupOpenboxRc: ${e.message}")
        }
    }
}

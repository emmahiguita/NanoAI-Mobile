package dev.nanoai.mobile.services

import android.util.Log
import java.io.File

/**
 * QUÉ HACE: Construye la geometría efectiva, los argumentos de lanzamiento de TigerVNC
 * (`Xvnc`) y el archivo `usr/.vnc/passwd` con permisos 0600 cuando hay contraseña.
 *
 * CÓMO FUNCIONA: Garantiza proporción apaisada de escritorio (16:9 mínimo), acota el
 * lado mayor a 1920 px en múltiplos de 8 y aplica la máscara XOR estándar de TigerVNC
 * para escribir el archivo `-rfbauth`.
 *
 * POR QUÉ EXISTE: Aísla la configuración de arranque de `Xvnc` fuera del ciclo de
 * procesos en [InternalXvncBackend] para mantener ambos módulos `< 200` líneas.
 */
internal object XvncLaunchConfig {
    private const val TAG = "InternalXvncBackend"

    private val VNC_PASS_MASK = byteArrayOf(
        0x17, 0x52.toByte(), 0x6b.toByte(), 0x06,
        0x35, 0x78.toByte(), 0x88.toByte(), 0x07,
    )

    /** Calcula la geometría del framebuffer acotada a 1920 px y múltiplos de 8. */
    fun resolveGeometry(w: Int, h: Int): Pair<Int, Int> {
        var width = if (w > 0) w else 1280
        var height = if (h > 0) h else 720
        if (width < height) {
            width = 1280
            height = 720
        }
        val cap = 1920
        val maxDim = maxOf(width, height)
        if (maxDim > cap) {
            val k = cap.toDouble() / maxDim
            width = (width * k).toInt().coerceAtLeast(8)
            height = (height * k).toInt().coerceAtLeast(8)
        }
        return ((width / 8) * 8) to ((height / 8) * 8)
    }

    /** Construye el vector de argumentos de `Xvnc` incluyendo autenticación y fuentes. */
    fun buildArgv(
        usrDir: File,
        display: Int,
        rfbPort: Int,
        geoW: Int,
        geoH: Int,
        vncPassword: String,
    ): List<String> {
        val (secTypes, rfbAuthArg) = resolveSecurityArgs(usrDir, vncPassword)
        return listOf(
            ":$display",
            "-geometry", "${geoW}x$geoH",
            "-depth", "24",
            "-rfbport", "$rfbPort",
            "-SecurityTypes", secTypes,
            "-localhost", "yes",
            "-listen", "tcp",
            "-xinerama",
            "-dpi", "144",
            "-fp", "${usrDir.absolutePath}/share/fonts/misc,${usrDir.absolutePath}/share/fonts/75dpi",
        ) + rfbAuthArg
    }

    private fun resolveSecurityArgs(usrDir: File, vncPassword: String): Pair<String, List<String>> {
        if (vncPassword.isEmpty()) return "None" to emptyList()
        val passFile = writeVncPassFile(usrDir, vncPassword)
        return if (passFile != null) {
            "VncAuth" to listOf("-rfbauth", passFile.absolutePath)
        } else {
            Log.w(TAG, "Fallo escribiendo vncpasswd — cayendo a SecurityTypes None")
            "None" to emptyList()
        }
    }

    private fun writeVncPassFile(usrDir: File, vncPassword: String): File? = try {
        val dir = File(usrDir, ".vnc").apply { mkdirs() }
        val file = File(dir, "passwd")
        val raw = ByteArray(VNC_PASS_MASK.size)
        val pw = vncPassword.take(VNC_PASS_MASK.size).toByteArray(Charsets.UTF_8)
        pw.copyInto(raw, 0, 0, minOf(pw.size, VNC_PASS_MASK.size))
        val obfuscated = ByteArray(VNC_PASS_MASK.size) { i ->
            (raw[i].toInt() xor VNC_PASS_MASK[i].toInt()).toByte()
        }
        file.writeBytes(obfuscated)
        file.setReadable(false, false)
        file.setReadable(true, true)
        file.setWritable(false, false)
        file.setExecutable(false, false)
        Log.i(TAG, "vncpasswd escrito: ${file.absolutePath} (${obfuscated.size} bytes)")
        file
    } catch (e: Exception) {
        Log.w(TAG, "writeVncPassFile: ${e.message}")
        null
    }
}

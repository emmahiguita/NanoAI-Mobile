package dev.nanoai.mobile.services

import java.io.File
import java.io.FileInputStream
import java.security.MessageDigest
import java.util.zip.ZipFile

/**
 * Calcula SHA-256 en streaming e identifica el MIME real de archivos por magic bytes.
 *
 * POR QUÉ:
 * - Separado de [NanoApkInspector] para respetar SRP y límite estricto < 200 líneas.
 */
internal object NanoFileSignatureSniffer {
    const val APK_MIME = "application/vnd.android.package-archive"

    /** Calcula el hash SHA-256 leyendo el archivo en bloques de 64 KB. */
    fun computeSha256(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        val buffer = ByteArray(65536)
        FileInputStream(file).use { input ->
            var read = input.read(buffer)
            while (read > 0) {
                digest.update(buffer, 0, read)
                read = input.read(buffer)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    /** Detecta el MIME real inspeccionando los magic bytes del archivo. */
    fun sniffRealMime(file: File): String {
        val h = ByteArray(16)
        val n = runCatching { FileInputStream(file).use { it.read(h) } }.getOrDefault(0)
        if (n < 2) return "application/octet-stream"
        val b0 = h[0].toInt() and 0xFF
        val b1 = h[1].toInt() and 0xFF
        val b2 = if (n > 2) h[2].toInt() and 0xFF else 0
        val b3 = if (n > 3) h[3].toInt() and 0xFF else 0
        return when {
            b0 == 0x50 && b1 == 0x4B && b2 == 0x03 && b3 == 0x04 ->
                if (zipContainsManifest(file)) APK_MIME else "application/zip"
            b0 == 0x25 && b1 == 0x50 && b2 == 0x44 && b3 == 0x46 -> "application/pdf"
            b0 == 0x89 && b1 == 0x50 && b2 == 0x4E && b3 == 0x47 -> "image/png"
            b0 == 0xFF && b1 == 0xD8 && b2 == 0xFF -> "image/jpeg"
            b0 == 0x7F && b1 == 0x45 && b2 == 0x4C && b3 == 0x46 -> "application/x-executable"
            b0 == 0x4D && b1 == 0x5A -> "application/x-dosexec"
            else -> "application/octet-stream"
        }
    }

    fun looksLikeApk(file: File, declared: String, real: String): Boolean =
        real == APK_MIME || declared == APK_MIME || file.name.endsWith(".apk", ignoreCase = true)

    fun isMimeMismatch(declared: String, real: String, isApk: Boolean): Boolean {
        if (declared.isEmpty() || declared == "application/octet-stream") return false
        if (isApk && declared == "application/zip") return false
        return real != "application/octet-stream" && declared != real
    }

    private fun zipContainsManifest(file: File): Boolean =
        runCatching { ZipFile(file).use { it.getEntry("AndroidManifest.xml") != null } }
            .getOrDefault(false)
}

package dev.nanoai.mobile.backup

import java.io.InputStream
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.Mac
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.SecretKeySpec

/**
 * QUÉ HACE: Descifra copias WhatsApp .crypt15 protegidas con la clave E2E de 64 hex.
 *
 * CÓMO FUNCIONA:
 * - Cabecera: byte de tamaño del protobuf, byte opcional de "features" (0x01) y el
 *   protobuf BackupPrefix, del que se extrae el IV de 16 bytes (campo C15_IV).
 * - Clave: HKDF-SHA256 de un bloque (salt de 32 ceros, info "backup encryption"),
 *   igual que la derivación documentada por wa-crypt-tools.
 * - AES-256-GCM verifica el Tag; se prueba con y sin el MD5 final de 16 bytes.
 *
 * POR QUÉ: Una clave errónea o un archivo alterado producen AEADBadTagException y se
 * rechazan sin extraer nada. Las claves se ponen a cero en `finally`.
 * LÍMITE: lee el archivo completo en memoria; copias muy grandes pueden agotar RAM.
 */
internal object WhatsAppCrypt15Engine {
    private const val TAG_BITS = 128
    private const val IV_SIZE = 16
    private const val TRAILER_MD5 = 16

    /** Convierte la clave de 64 hex en 32 bytes; rechaza contraseñas alfanuméricas. */
    fun hexToBytes(hex: String): ByteArray {
        val clean = hex.trim().replace(" ", "").lowercase()
        require(clean.length == 64) { "Se requiere la clave de 64 caracteres, no una contraseña." }
        return ByteArray(32) { i ->
            val hi = Character.digit(clean[i * 2], 16)
            val lo = Character.digit(clean[i * 2 + 1], 16)
            require(hi >= 0 && lo >= 0) { "La clave contiene caracteres no hexadecimales." }
            ((hi shl 4) or lo).toByte()
        }
    }

    /** HKDF-SHA256 (un bloque): PRK = HMAC(ceros, raíz); OKM = HMAC(PRK, info || 0x01). */
    fun deriveAesKey(rootKey: ByteArray): ByteArray {
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(ByteArray(32), "HmacSHA256"))
        val prk = mac.doFinal(rootKey)
        try {
            mac.init(SecretKeySpec(prk, "HmacSHA256"))
            mac.update("backup encryption".toByteArray(Charsets.UTF_8))
            return mac.doFinal(byteArrayOf(0x01))
        } finally {
            prk.fill(0)
        }
    }

    /** Devuelve el payload descifrado y autenticado (normalmente zlib). */
    fun decryptPayload(inputStream: InputStream, key64Hex: String): ByteArray {
        val raw = inputStream.readBytes()
        val (iv, dataStart) = parseHeader(raw)
        val rootKey = hexToBytes(key64Hex)
        val aesKey = deriveAesKey(rootKey)
        try {
            // Primero con el MD5 final (msgstore habitual); después sin él.
            for (trailer in intArrayOf(TRAILER_MD5, 0)) {
                val end = raw.size - trailer
                if (end - dataStart <= TAG_BITS / 8) continue
                try {
                    val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                    cipher.init(Cipher.DECRYPT_MODE, SecretKeySpec(aesKey, "AES"), GCMParameterSpec(TAG_BITS, iv))
                    return cipher.doFinal(raw, dataStart, end - dataStart)
                } catch (_: AEADBadTagException) {
                    // Se intenta la otra disposición; si ambas fallan se rechaza.
                }
            }
            throw SecurityException("Autenticación fallida: clave incorrecta o archivo alterado.")
        } finally {
            rootKey.fill(0)
            aesKey.fill(0)
        }
    }

    /** Lee tamaño de protobuf, flag opcional y localiza el IV de 16 bytes del BackupPrefix. */
    private fun parseHeader(raw: ByteArray): Pair<ByteArray, Int> {
        require(raw.size > 64) { "Archivo demasiado pequeño para ser un .crypt15." }
        val protoSize = raw[0].toInt() and 0xFF
        var start = 1
        if (raw[1].toInt() == 0x01) start = 2
        val end = start + protoSize
        require(protoSize > IV_SIZE && end < raw.size) { "Cabecera .crypt15 no reconocida." }
        // C15_IV { bytes IV = 1 } se codifica como 0x0A 0x10 + 16 bytes dentro del prefijo.
        for (i in start until end - IV_SIZE - 1) {
            if (raw[i].toInt() == 0x0A && raw[i + 1].toInt() == IV_SIZE) {
                return raw.copyOfRange(i + 2, i + 2 + IV_SIZE) to end
            }
        }
        throw IllegalArgumentException("No se encontró el IV: formato no compatible (¿crypt14 o multiarchivo?).")
    }
}

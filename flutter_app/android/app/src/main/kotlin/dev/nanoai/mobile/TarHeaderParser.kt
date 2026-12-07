package dev.nanoai.mobile

import java.io.File

/**
 * QUÉ HACE: Decodifica cabeceras POSIX ustar de 512 bytes, normaliza prefijos de ruta
 * y aplica permisos POSIX básicos sobre los archivos extraídos.
 *
 * CÓMO FUNCIONA: Lee campos de longitud fija terminados en `\0`, convierte campos
 * octales (`mode` y `size`), detecta bloques nulos de fin de archivo y calcula el
 * alineamiento a bloques de 512 bytes.
 *
 * POR QUÉ EXISTE: Separa el parseo binario de cabeceras tar del flujo de extracción
 * en [TarExtractor] para cumplir SRP y mantener cada archivo `< 200` líneas.
 */
internal object TarHeaderParser {

    /** Metadatos esenciales de una entrada tar de 512 bytes. */
    data class Header(
        val name: String,
        val mode: Int,
        val size: Long,
        val typeFlag: Char,
        val linkName: String,
        val prefix: String,
    )

    /** Parsea un bloque de cabecera tar de 512 bytes. */
    fun parse(header: ByteArray): Header = Header(
        name = readField(header, 0, 100),
        mode = parseOctal(header, 100, 8),
        size = parseOctalLong(header, 124, 12),
        typeFlag = header[156].toInt().toChar(),
        linkName = readField(header, 157, 100),
        prefix = readField(header, 345, 155),
    )

    /** Comprueba si el rango [off, off + len) está compuesto únicamente por ceros. */
    fun allZero(b: ByteArray, off: Int, len: Int): Boolean {
        val end = (off + len).coerceAtMost(b.size)
        for (i in off until end) if (b[i] != 0.toByte()) return false
        return true
    }

    /** Redondea [size] hacia arriba al siguiente múltiplo de 512 bytes. */
    fun padTo512(size: Long): Long {
        val full = 512L + size
        return ((full + 511L) / 512L * 512L) - 512L
    }

    /** Elimina [stripCount] componentes iniciales de la ruta relativa. */
    fun stripPrefix(path: String, stripCount: Int): String {
        if (stripCount <= 0) return path.trimStart('/')
        var current = path.trimStart('/')
        var remaining = stripCount
        while (remaining > 0) {
            val idx = current.indexOf('/')
            if (idx < 0) return ""
            current = current.substring(idx + 1)
            remaining--
        }
        return current
    }

    /** Aplica bits rwx básicos (lectura/escritura/ejecución) sobre el archivo extraído. */
    fun applyMode(file: File, mode: Int) {
        if (mode <= 0) return
        file.setReadable((mode and 0x124) != 0, false)
        file.setWritable((mode and 0x092) != 0, false)
        file.setExecutable((mode and 0x049) != 0, false)
    }

    private fun readField(b: ByteArray, off: Int, len: Int): String {
        val end = (off + len).coerceAtMost(b.size)
        var i = off
        while (i < end && b[i] != 0.toByte()) i++
        return String(b, off, i - off).trim()
    }

    private fun parseOctal(b: ByteArray, off: Int, len: Int): Int =
        parseOctalLong(b, off, len).toInt()

    private fun parseOctalLong(b: ByteArray, off: Int, len: Int): Long {
        var value = 0L
        val end = (off + len).coerceAtMost(b.size)
        for (i in off until end) {
            val c = b[i].toInt()
            if (c == 0 || c == ' '.code) break
            if (c == '0'.code && value == 0L) continue
            if (c < '0'.code || c > '7'.code) break
            value = value * 8L + (c - '0'.code)
        }
        return value
    }
}

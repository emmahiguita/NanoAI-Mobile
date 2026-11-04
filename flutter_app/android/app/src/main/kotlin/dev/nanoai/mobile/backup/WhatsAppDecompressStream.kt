package dev.nanoai.mobile.backup

import java.io.ByteArrayInputStream
import java.io.File
import java.io.FileOutputStream
import java.io.InputStream
import java.util.zip.GZIPInputStream
import java.util.zip.InflaterInputStream

/**
 * QUÉ HACE:
 * Descomprime el payload descifrado de WhatsApp soportando de forma adaptativa GZIP, zlib y SQLite directo.
 *
 * CÓMO FUNCIONA:
 * - Inspecciona los números mágicos del flujo inicial (GZIP: 0x1F 0x8B, ZLIB: 0x78, SQLite: "SQLite format 3").
 * - Transfiere el flujo a un archivo temporal acotado para prevenir ataques de denegación de servicio (Zip Bomb).
 *
 * POR QUÉ:
 * Garantiza compatibilidad universal entre diferentes versiones de WhatsApp sin asumir un solo formato (< 120 líneas).
 */
internal object WhatsAppDecompressStream {
    private const val MAX_UNCOMPRESSED_SIZE_BYTES = 500L * 1024L * 1024L // Límite de seguridad: 500 MB
    private const val BUFFER_SIZE = 32 * 1024

    /**
     * Descomprime [payload] escribiéndolo en [destinationFile].
     * Retorna el número de bytes descomprimidos.
     */
    fun decompressToFile(payload: ByteArray, destinationFile: File): Long {
        require(payload.size >= 4) { "Payload demasiado corto para determinar formato de compresión." }

        val b0 = payload[0].toInt() and 0xFF
        val b1 = payload[1].toInt() and 0xFF

        // 1. Detección de SQLite directo sin comprimir
        if (payload.size >= 16 && String(payload.copyOfRange(0, 16)).startsWith("SQLite format 3")) {
            destinationFile.writeBytes(payload)
            return payload.size.toLong()
        }

        // 2. Selección del descompresor según encabezado mágico
        val inputStream: InputStream = when {
            // GZIP (0x1F, 0x8B)
            b0 == 0x1F && b1 == 0x8B -> GZIPInputStream(ByteArrayInputStream(payload))
            // ZLIB (0x78)
            b0 == 0x78 -> InflaterInputStream(ByteArrayInputStream(payload))
            // Intento con Inflater crudo
            else -> InflaterInputStream(ByteArrayInputStream(payload))
        }

        var totalBytesWritten = 0L
        FileOutputStream(destinationFile).use { out ->
            inputStream.use { input ->
                val buffer = ByteArray(BUFFER_SIZE)
                var bytesRead: Int
                while (input.read(buffer).also { bytesRead = it } != -1) {
                    totalBytesWritten += bytesRead
                    if (totalBytesWritten > MAX_UNCOMPRESSED_SIZE_BYTES) {
                        throw IllegalStateException("El archivo descomprimido excede el límite de seguridad de 500MB.")
                    }
                    out.write(buffer, 0, bytesRead)
                }
            }
        }
        return totalBytesWritten
    }
}

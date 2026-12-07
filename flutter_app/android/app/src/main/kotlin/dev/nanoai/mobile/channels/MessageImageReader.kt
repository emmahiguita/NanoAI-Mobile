package dev.nanoai.mobile.channels

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.media.ExifInterface
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import java.io.File
import java.util.concurrent.TimeUnit

/**
 * QUÉ HACE: Ejecuta OCR local (ML Kit) y etiquetado visual sobre imágenes/fotos de documentos.
 * CÓMO FUNCIONA: Lee orientación EXIF real, reduce resolución con inSampleSize <= 2048px,
 *   pasa la rotación exacta a InputImage y libera recursos/bitmap en finally.
 * POR QUÉ EXISTE: Las fotos de cámara Android suelen venir rotadas en EXIF; sin corregir
 *   la rotación el OCR pierde precisión en tickets, facturas y contratos.
 */
internal object MessageImageReader {
    fun read(file: File): Map<String, Any> {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, bounds)
        require(bounds.outWidth > 0 && bounds.outHeight > 0)
        val rotation = readExifRotationDegrees(file)
        var sample = 1
        while (maxOf(bounds.outWidth, bounds.outHeight) / sample > 3600) sample *= 2
        val bitmap = BitmapFactory.decodeFile(file.path,
            BitmapFactory.Options().apply { inSampleSize = sample })
            ?: error("Imagen no decodificable")
        try {
            val text = ocr(bitmap, rotation)
            val labels = runCatching {
                val labeler = ImageLabeling.getClient(ImageLabelerOptions.DEFAULT_OPTIONS)
                try {
                    Tasks.await(labeler.process(InputImage.fromBitmap(bitmap, rotation)), 2, TimeUnit.SECONDS)
                        .filter { it.confidence >= 0.65f }.take(6)
                        .map { mapOf("label" to it.text, "confidence" to it.confidence.toDouble()) }
                } finally { labeler.close() }
            }.getOrDefault(emptyList())
            return mapOf("text" to text, "labels" to labels,
                "rotationDegrees" to rotation,
                "coverage" to "OCR on-device alta resolución con corrección EXIF")
        } finally { bitmap.recycle() }
    }

    /** Extrae texto ordenado espacialmente (bloques y líneas de arriba a abajo). */
    fun ocr(bitmap: Bitmap, rotationDegrees: Int = 0): String {
        val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
        return try {
            val visionText = Tasks.await(
                recognizer.process(InputImage.fromBitmap(bitmap, rotationDegrees)),
                12,
                TimeUnit.SECONDS,
            )
            if (visionText.textBlocks.isEmpty()) return visionText.text.take(60000)
            val orderedBlocks = visionText.textBlocks.sortedWith(
                compareBy(
                    { (it.boundingBox?.top ?: 0) / 28 },
                    { it.boundingBox?.left ?: 0 },
                ),
            )
            orderedBlocks.mapNotNull { block ->
                val blockText = block.lines
                    .sortedWith(compareBy({ it.boundingBox?.top ?: 0 }, { it.boundingBox?.left ?: 0 }))
                    .map { it.text.trim() }
                    .filter { it.isNotEmpty() }
                    .joinToString("\n")
                blockText.ifEmpty { null }
            }.joinToString("\n\n").take(60000)
        } finally { recognizer.close() }
    }

    /** Extrae grados de rotación EXIF (0/90/180/270) sin mutar el archivo original. */
    private fun readExifRotationDegrees(file: File): Int = try {
        when (ExifInterface(file.path).getAttributeInt(
            ExifInterface.TAG_ORIENTATION,
            ExifInterface.ORIENTATION_NORMAL
        )) {
            ExifInterface.ORIENTATION_ROTATE_90 -> 90
            ExifInterface.ORIENTATION_ROTATE_180 -> 180
            ExifInterface.ORIENTATION_ROTATE_270 -> 270
            else -> 0
        }
    } catch (_: Throwable) {
        0
    }
}

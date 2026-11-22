package dev.nanoai.mobile.channels

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.VisionService
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executor

/** Etiqueta una captura real en Android, con recorte y sin transportar el PNG a Flutter. */
internal object AgentVisionRequest {
    /** Conserva el contrato PNG y a?ade captura de pantalla para la cascada de Nano. */
    fun run(
        call: MethodCall,
        result: MethodChannel.Result,
        main: Handler,
        executor: Executor,
        label: (Bitmap) -> List<VisionService.VisionLabel>,
    ) {
        fun analyze(bitmap: Bitmap, bounds: List<Int>?) {
            var region: Bitmap? = null
            try {
                val selected = if (bounds == null) bitmap else crop(bitmap, bounds)
                region = selected
                val payload = label(selected).map {
                    mapOf(
                        "label" to it.text,
                        "confidence" to it.confidence.toDouble(),
                        "bounds" to listOf(it.left, it.top, it.right, it.bottom),
                    )
                }
                main.post { result.success(payload) }
            } catch (error: Exception) {
                main.post { result.error("VISION_ERR", error.message ?: "Error de visión", null) }
            } finally {
                if (region !== bitmap) region?.recycle()
                bitmap.recycle()
            }
        }

        if (call.method == "visionLabel") {
            val png = call.argument<ByteArray>("png")
            if (png == null || png.isEmpty()) {
                result.error("ARG", "Sin imagen PNG", null)
                return
            }
            executor.execute {
                val bitmap = BitmapFactory.decodeByteArray(png, 0, png.size)
                if (bitmap == null) {
                    main.post { result.error("ARG", "Imagen PNG inválida", null) }
                } else {
                    analyze(bitmap, null)
                }
            }
            return
        }

        val bounds = call.argument<List<Number>>("bounds")?.map { it.toInt() }
        if (bounds != null && bounds.size != 4) {
            result.error("ARG", "La regi?n requiere cuatro coordenadas", null)
            return
        }
        val service = AgentAccessibilityBridge.service
        if (service == null) {
            result.error("SERVICE_OFF", "Accesibilidad no conectada", null)
            return
        }
        main.post {
            service.takeScreenshotDetailed { bitmap, errorCode ->
                if (bitmap == null) {
                    result.error("SHOT_ERR", "Captura no disponible (c?digo $errorCode)", null)
                } else {
                    executor.execute { analyze(bitmap, bounds) }
                }
            }
        }
    }

    /** Limita la lectura al ?rea solicitada y rechaza regiones fuera de la pantalla. */
    private fun crop(bitmap: Bitmap, bounds: List<Int>): Bitmap {
        val left = bounds[0].coerceIn(0, bitmap.width)
        val top = bounds[1].coerceIn(0, bitmap.height)
        val right = bounds[2].coerceIn(0, bitmap.width)
        val bottom = bounds[3].coerceIn(0, bitmap.height)
        require(right > left && bottom > top) { "Regi?n visual vac?a" }
        return Bitmap.createBitmap(bitmap, left, top, right - left, bottom - top)
    }
}

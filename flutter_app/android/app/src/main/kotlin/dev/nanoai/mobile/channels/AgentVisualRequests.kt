package dev.nanoai.mobile.channels

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Handler
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.OcrService
import dev.nanoai.mobile.services.QrService
import dev.nanoai.mobile.services.VisionService
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * QUÉ HACE: atiende percepción visual del canal agente: `ocrRegion` (texto en pantalla),
 * `scanQr` (QR en PNG) y `visionLabel`/`visionRegion` (etiquetas ML Kit).
 * CÓMO FUNCIONA: captura con el AccessibilityService en el main, procesa en un único
 * hilo de fondo y responde siempre en el main.
 * POR QUÉ EXISTE: antes cada instancia de [AgentChannelHandler] creaba su propio
 * executor y clientes ML Kit sin cerrarlos; el handler se instancia en el engine de la
 * Activity (cada recreación) y en el engine headless → hilos acumulados. Aquí son únicos
 * por proceso (sin duplicados ni hilos zombi).
 */
internal object AgentVisualRequests {

    /** Un solo hilo daemon: serializa ML Kit (pesado) y no impide cerrar el proceso. */
    private val executor: ExecutorService by lazy {
        Executors.newSingleThreadExecutor { task ->
            Thread(task, "nano-agent-visual").apply { isDaemon = true }
        }
    }

    // Lazy: los modelos ML Kit solo se cargan cuando llega la primera solicitud visual.
    private val ocrService by lazy { OcrService() }
    private val qrService by lazy { QrService() }
    private val visionService by lazy { VisionService() }

    /** Devuelve `true` si [call] era un método visual (respondido o rechazado). */
    fun handle(call: MethodCall, result: MethodChannel.Result, main: Handler): Boolean {
        when (call.method) {
            "ocrRegion" -> ocrRegion(call, result, main)
            "scanQr" -> scanQr(call, result, main)
            "visionLabel", "visionRegion" ->
                AgentVisionRequest.run(call, result, main, executor, label = { visionService.label(it) })
            else -> return false
        }
        return true
    }

    /**
     * Captura pantalla, recorta `bounds` (opcional) y devuelve líneas `{text, bounds}`.
     * Las coordenadas son relativas a la región recortada (contrato de `NanoOcrApi`).
     */
    private fun ocrRegion(call: MethodCall, result: MethodChannel.Result, main: Handler) {
        val bounds = call.argument<List<Number>>("bounds")?.map { it.toInt() }
        // Bug corregido: una región mal formada antes caía en OCR de pantalla completa y
        // Dart interpretaba esas coordenadas como relativas al recorte (toques desplazados).
        if (bounds != null && bounds.size != 4) {
            result.error("BAD_ARG", "bounds requiere [left,top,right,bottom]", null)
            return
        }
        val service = AgentAccessibilityBridge.service
        if (service == null) {
            result.error("SERVICE_OFF", "AgentAccessibilityService no conectado", null)
            return
        }
        main.post {
            service.takeScreenshotDetailed { bitmap, errorCode ->
                if (bitmap == null) {
                    // Código 2 = ventana con FLAG_SECURE (bancos, contraseñas): no se puede leer.
                    val code = if (errorCode == 2) "SECURE_SURFACE" else "SHOT_ERR"
                    result.error(code, "captura de pantalla falló (código $errorCode)", null)
                    return@takeScreenshotDetailed
                }
                executor.execute { recognize(bitmap, bounds, result, main) }
            }
        }
    }

    /** Ejecuta ML Kit en segundo plano y libera siempre los bitmaps (evita fugas de memoria). */
    private fun recognize(bitmap: Bitmap, bounds: List<Int>?, result: MethodChannel.Result, main: Handler) {
        var target: Bitmap? = null
        try {
            target = if (bounds == null) bitmap else crop(bitmap, bounds)
            val mapped = ocrService.recognize(target).map {
                mapOf("text" to it.text, "bounds" to listOf(it.left, it.top, it.right, it.bottom))
            }
            main.post { result.success(mapped) }
        } catch (e: Exception) {
            main.post { result.error("OCR_ERR", e.message ?: "error OCR", null) }
        } finally {
            if (target !== bitmap) target?.recycle()
            bitmap.recycle()
        }
    }

    /** Decodifica el PNG recibido y devuelve los códigos QR detectados. */
    private fun scanQr(call: MethodCall, result: MethodChannel.Result, main: Handler) {
        val png = call.argument<ByteArray>("png")
        if (png == null) {
            result.error("ARG", "sin imagen PNG", null)
            return
        }
        executor.execute {
            var bitmap: Bitmap? = null
            try {
                bitmap = BitmapFactory.decodeByteArray(png, 0, png.size)
                val mapped = bitmap?.let { decoded ->
                    qrService.scan(decoded).map {
                        mapOf(
                            "rawValue" to it.rawValue,
                            "format" to it.format,
                            "valueType" to it.valueType,
                            "bounds" to (it.bounds ?: emptyList<Int>()),
                        )
                    }
                } ?: emptyList()
                main.post { result.success(mapped) }
            } catch (e: Exception) {
                main.post { result.error("QR_ERR", e.message ?: "error QR", null) }
            } finally {
                bitmap?.recycle()
            }
        }
    }

    /** Recorta dentro de la pantalla; rechaza regiones vacías en vez de leer todo. */
    private fun crop(bitmap: Bitmap, bounds: List<Int>): Bitmap {
        val l = bounds[0].coerceIn(0, bitmap.width)
        val t = bounds[1].coerceIn(0, bitmap.height)
        val r = bounds[2].coerceIn(0, bitmap.width)
        val b = bounds[3].coerceIn(0, bitmap.height)
        require(r > l && b > t) { "Región OCR vacía o fuera de pantalla" }
        return Bitmap.createBitmap(bitmap, l, t, r - l, b - t)
    }
}

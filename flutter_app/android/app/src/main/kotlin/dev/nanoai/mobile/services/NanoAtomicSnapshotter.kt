package dev.nanoai.mobile.services

import android.content.Context
import android.hardware.display.DisplayManager
import android.os.SystemClock
import android.view.Display
import android.view.Surface
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong
import java.util.concurrent.atomic.AtomicReference
import kotlin.math.abs

/**
 * QUÉ HACE: Produce una captura atómica coherente que combina la jerarquía de
 * accesibilidad y un screenshot opcional con medición de desfase temporal (`skew`).
 *
 * CÓMO FUNCIONA: Coordina una barrera de dos fases mediante [AtomicInteger] iniciando
 * primero la captura de pantalla y delegando la compresión PNG acotada a
 * [NanoAtomicPngEncoder] para no bloquear el binder thread.
 *
 * POR QUÉ EXISTE: Sincroniza árbol UI e imagen para automatización confiable sin
 * provocar ANR ni fugas de hilos al destruirse [AgentAccessibilityService].
 */
object NanoAtomicSnapshotter {
    const val PROTOCOL_VERSION = 1

    /** Inicializa el pool de compresión PNG vinculado al ciclo de vida del servicio. */
    fun start() = NanoAtomicPngEncoder.start()

    /** Libera el pool de compresión PNG al destruirse [AgentAccessibilityService]. */
    fun shutdown() = NanoAtomicPngEncoder.shutdown()

    /** Captura jerarquía y opcionalmente screenshot, entregando un único mapa combinado. */
    fun capture(
        service: AgentAccessibilityService,
        includeScreenshot: Boolean,
        callback: (Map<String, Any?>) -> Unit,
    ) {
        val startedAtEpochMs = System.currentTimeMillis()
        val startedAtNanos = SystemClock.elapsedRealtimeNanos()
        val hierarchyRef = AtomicReference<Map<String, Any?>>(emptyMap())
        val hierarchyCapturedAtNanos = AtomicLong(0L)
        val screenshotRef = AtomicReference<ByteArray?>(null)
        val screenshotCapturedAtNanos = AtomicLong(0L)
        val screenshotErrorCode = AtomicInteger(0)
        val remaining = AtomicInteger(if (includeScreenshot) 2 else 1)
        val delivered = AtomicBoolean(false)

        fun deliverPart() {
            if (remaining.decrementAndGet() != 0 || !delivered.compareAndSet(false, true)) return

            val displayMetrics = service.resources.displayMetrics
            val hierarchy = hierarchyRef.get().toMutableMap()
            val screenshotPng = screenshotRef.get()
            val hierarchyNanos = hierarchyCapturedAtNanos.get()
            val screenshotNanos = screenshotCapturedAtNanos.get()
            val event = AgentAccessibilityBridge.lastEvent
            val activePackage = hierarchy["package"] as? String ?: ""
            val activity = if (event?.packageName == activePackage) event.className else ""

            hierarchy["protocolVersion"] = PROTOCOL_VERSION
            hierarchy["capturedAtEpochMs"] = startedAtEpochMs
            hierarchy["captureStartedAtElapsedNanos"] = startedAtNanos
            hierarchy["hierarchyCapturedAtElapsedNanos"] = hierarchyNanos
            hierarchy["screenshotCapturedAtElapsedNanos"] = screenshotNanos
            hierarchy["synchronizationSkewMs"] = if (screenshotNanos > 0L) {
                abs(screenshotNanos - hierarchyNanos) / 1_000_000.0
            } else {
                null
            }
            hierarchy["width"] = displayMetrics.widthPixels
            hierarchy["height"] = displayMetrics.heightPixels
            hierarchy["rotation"] = displayRotation(service)
            hierarchy["activity"] = activity
            hierarchy["screenshotRequested"] = includeScreenshot
            hierarchy["screenshotIncluded"] = screenshotPng != null
            hierarchy["screenshotErrorCode"] = screenshotErrorCode.get()
            if (screenshotPng != null) hierarchy["screenshotPng"] = screenshotPng
            callback(hierarchy)
        }

        if (includeScreenshot) {
            service.takeScreenshotDetailed { bitmap, errorCode ->
                screenshotCapturedAtNanos.set(SystemClock.elapsedRealtimeNanos())
                screenshotErrorCode.set(errorCode)
                if (bitmap == null) {
                    deliverPart()
                    return@takeScreenshotDetailed
                }
                NanoAtomicPngEncoder.encodeAsync(bitmap) { pngBytes, encodeError ->
                    if (pngBytes != null) screenshotRef.set(pngBytes)
                    if (encodeError != null) screenshotErrorCode.set(encodeError)
                    deliverPart()
                }
            }
        }

        hierarchyRef.set(service.dumpSnapshot())
        hierarchyCapturedAtNanos.set(SystemClock.elapsedRealtimeNanos())
        deliverPart()
    }

    /** Obtiene la rotación desde [DisplayManager] (seguro en un [AccessibilityService] sin Display). */
    private fun displayRotation(service: AgentAccessibilityService): Int =
        try {
            val dm = service.getSystemService(Context.DISPLAY_SERVICE) as? DisplayManager
            dm?.getDisplay(Display.DEFAULT_DISPLAY)?.rotation ?: Surface.ROTATION_0
        } catch (_: Throwable) {
            Surface.ROTATION_0
        }
}

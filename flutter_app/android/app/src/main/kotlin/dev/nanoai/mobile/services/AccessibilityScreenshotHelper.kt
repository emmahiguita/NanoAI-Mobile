package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.graphics.Bitmap
import android.os.Build
import android.util.Log
import android.view.Display

/**
 * Captura capturas de pantalla a través de `AccessibilityService.takeScreenshot` (API 30+).
 *
 * Responsabilidad única (SRP): convertir el `HardwareBuffer` en un `Bitmap` de software
 * legible en CPU, cerrar los recursos gráficos nativos en `finally` y propagar el código de error.
 */
internal object AccessibilityScreenshotHelper {

    private const val TAG = "nanoagent"

    /** Captura pantalla reportando el [Bitmap] resultante (o `null`) y el código de error nativo. */
    fun takeScreenshotDetailed(
        service: AccessibilityService,
        callback: (Bitmap?, Int) -> Unit,
    ) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            Log.w(TAG, "takeScreenshot: requiere API 30+")
            callback(null, -1)
            return
        }
        service.takeScreenshot(
            Display.DEFAULT_DISPLAY,
            service.mainExecutor,
            object : AccessibilityService.TakeScreenshotCallback {
                override fun onSuccess(screenshot: AccessibilityService.ScreenshotResult) {
                    val bitmap = try {
                        val hardwareBitmap = Bitmap.wrapHardwareBuffer(
                            screenshot.hardwareBuffer,
                            screenshot.colorSpace,
                        )
                        val softwareBitmap = hardwareBitmap?.copy(Bitmap.Config.ARGB_8888, false)
                        hardwareBitmap?.recycle()
                        softwareBitmap
                    } catch (e: Throwable) {
                        Log.w(TAG, "No se pudo copiar el hardware screenshot", e)
                        null
                    } finally {
                        screenshot.hardwareBuffer.close()
                    }
                    callback(bitmap, 0)
                }

                override fun onFailure(errorCode: Int) {
                    Log.w(TAG, "takeScreenshot onFailure: $errorCode")
                    callback(null, errorCode)
                }
            },
        )
    }
}

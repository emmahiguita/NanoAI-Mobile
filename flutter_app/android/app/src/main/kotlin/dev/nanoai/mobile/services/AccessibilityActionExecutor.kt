package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.content.Intent
import android.graphics.Path
import android.graphics.Rect
import android.util.Log

/**
 * Ejecuta gestos simples (`tap`, `swipe`), acciones globales del sistema y lanzamiento de apps.
 *
 * Responsabilidad única (SRP): validar coordenadas/paquetes y despachar acciones generales
 * de navegación sin lógica de recorrido ni verificación de target complejo.
 */
internal object AccessibilityActionExecutor {

    private const val TAG = "nanoagent"

    /** Tap sobre el centro real del primer nodo clickable cuyo texto/desc contenga [text]. */
    fun tapOnText(service: AccessibilityService, text: String): Boolean {
        val node = AccessibilityNodeFinder.findFirstClickableByText(service, text) ?: return false
        val bounds = Rect().also(node::getBoundsInScreen)
        node.recycle()
        return gestureTap(service, bounds.centerX(), bounds.centerY())
    }

    /** Despacha un gesto de toque simple en `(x, y)` con passthrough sobre la burbuja. */
    fun gestureTap(service: AccessibilityService, x: Int, y: Int, durationMs: Int = 60): Boolean {
        if (x < 0 || y < 0) return false
        NanoOverlayTouchPassthrough.prepareForGesture(
            Rect((x - 16).coerceAtLeast(0), (y - 16).coerceAtLeast(0), x + 16, y + 16),
            durationMs,
        )
        val path = Path().apply { moveTo(x.toFloat(), y.toFloat()) }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, durationMs.toLong()))
            .build()
        return service.dispatchGesture(gesture, null, null)
    }

    /** Despacha un deslizamiento lineal entre `(x1, y1)` y `(x2, y2)` con passthrough. */
    fun swipe(
        service: AccessibilityService,
        x1: Int,
        y1: Int,
        x2: Int,
        y2: Int,
        durationMs: Int = 300,
    ): Boolean {
        if (x1 < 0 || y1 < 0 || x2 < 0 || y2 < 0) return false
        val area = Rect(minOf(x1, x2), minOf(y1, y2), maxOf(x1, x2) + 1, maxOf(y1, y2) + 1)
        NanoOverlayTouchPassthrough.prepareForGesture(area, durationMs)
        val path = Path().apply {
            moveTo(x1.toFloat(), y1.toFloat())
            lineTo(x2.toFloat(), y2.toFloat())
        }
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(path, 0, durationMs.toLong()))
            .build()
        return service.dispatchGesture(gesture, null, null)
    }

    /** Ejecuta una acción global del sistema (`back`, `home`, `recents`, etc.). */
    fun globalAction(service: AccessibilityService, action: String): Boolean {
        val mapped = when (action.lowercase()) {
            "back" -> AccessibilityService.GLOBAL_ACTION_BACK
            "home" -> AccessibilityService.GLOBAL_ACTION_HOME
            "recents" -> AccessibilityService.GLOBAL_ACTION_RECENTS
            "notifications" -> AccessibilityService.GLOBAL_ACTION_NOTIFICATIONS
            "quick_settings" -> AccessibilityService.GLOBAL_ACTION_QUICK_SETTINGS
            else -> return false
        }
        return service.performGlobalAction(mapped)
    }

    /** Lanza una aplicación instalada; `clearTask = true` reinicia la app desde su raíz. */
    fun launchPackage(
        service: AccessibilityService,
        packageName: String,
        clearTask: Boolean = false,
    ): Boolean {
        if (!packageName.matches(Regex("[a-zA-Z0-9._]+"))) {
            Log.w(TAG, "launchPackage($packageName): nombre inválido")
            return false
        }
        val intent = service.packageManager.getLaunchIntentForPackage(packageName) ?: run {
            Log.w(TAG, "launchPackage($packageName): sin launch intent")
            return false
        }
        val flags = if (clearTask) {
            Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK
        } else {
            Intent.FLAG_ACTIVITY_NEW_TASK or
                Intent.FLAG_ACTIVITY_REORDER_TO_FRONT or
                Intent.FLAG_ACTIVITY_RESET_TASK_IF_NEEDED
        }
        intent.addFlags(flags)
        return try {
            service.startActivity(intent)
            Log.i(TAG, "launchPackage($packageName): lanzado")
            true
        } catch (e: Exception) {
            Log.w(TAG, "launchPackage($packageName) falló: $e")
            false
        }
    }
}

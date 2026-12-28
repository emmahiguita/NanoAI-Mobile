package dev.nanoai.mobile.services

import android.graphics.Rect
import android.os.Handler
import android.os.Looper
import android.view.View
import android.view.WindowManager

/**
 * QUÉ HACE: permite que los gestos del agente (`dispatchGesture`) atraviesen la
 * burbuja flotante de [NanoOwlWindowService] cuando sus coordenadas se solapan.
 *
 * CÓMO FUNCIONA: mantiene un registro liviano del [WindowManager], la vista de la
 * burbuja y sus [WindowManager.LayoutParams]. Si el rectángulo de un gesto intersecta
 * la burbuja visible, añade temporalmente `FLAG_NOT_TOUCHABLE` y programa su
 * restauración determinista tras la duración del gesto (+ margen de seguridad).
 *
 * POR QUÉ EXISTE: evita que la burbuja flotante bloquee toques o swipes del agente
 * sin necesidad de ocultarla visualmente ni añadir diseño nuevo (SRP, < 90 líneas).
 */
internal object NanoOverlayTouchPassthrough {

    private val mainHandler = Handler(Looper.getMainLooper())

    @Volatile
    private var windowManager: WindowManager? = null

    @Volatile
    private var bubbleView: View? = null

    @Volatile
    private var bubbleParams: WindowManager.LayoutParams? = null

    private var restoreRunnable: Runnable? = null

    /** Registra la burbuja flotante activa para habilitar el passthrough geométrico. */
    fun register(manager: WindowManager, view: View, params: WindowManager.LayoutParams) {
        windowManager = manager
        bubbleView = view
        bubbleParams = params
    }

    /** Limpia referencias y cancela restauraciones pendientes al destruir el servicio. */
    fun unregister() {
        restoreRunnable?.let { mainHandler.removeCallbacks(it) }
        restoreRunnable = null
        windowManager = null
        bubbleView = null
        bubbleParams = null
    }

    /**
     * Si la burbuja está visible e intersecta [gestureArea], desactiva sus toques
     * durante `durationMs + 120 ms` para que el gesto pase al app subyacente.
     */
    fun prepareForGesture(gestureArea: Rect, durationMs: Int) {
        val manager = windowManager ?: return
        val view = bubbleView ?: return
        val params = bubbleParams ?: return
        if (view.visibility != View.VISIBLE || !view.isAttachedToWindow) return

        val bubbleRect = Rect(
            params.x,
            params.y,
            params.x + params.width.coerceAtLeast(1),
            params.y + params.height.coerceAtLeast(1),
        )
        if (!Rect.intersects(bubbleRect, gestureArea)) return

        val restoreDelayMs = durationMs.coerceIn(60, 2000).toLong() + 120L
        mainHandler.post {
            val v = bubbleView ?: return@post
            val p = bubbleParams ?: return@post
            val m = windowManager ?: return@post
            if (!v.isAttachedToWindow) return@post

            restoreRunnable?.let { mainHandler.removeCallbacks(it) }
            if ((p.flags and WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE) == 0) {
                p.flags = p.flags or WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE
                runCatching { m.updateViewLayout(v, p) }
            }
            val restore = Runnable {
                val rv = bubbleView ?: return@Runnable
                val rp = bubbleParams ?: return@Runnable
                val rm = windowManager ?: return@Runnable
                if (!rv.isAttachedToWindow) return@Runnable
                rp.flags = rp.flags and WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE.inv()
                runCatching { rm.updateViewLayout(rv, rp) }
            }
            restoreRunnable = restore
            mainHandler.postDelayed(restore, restoreDelayMs)
        }
    }
}

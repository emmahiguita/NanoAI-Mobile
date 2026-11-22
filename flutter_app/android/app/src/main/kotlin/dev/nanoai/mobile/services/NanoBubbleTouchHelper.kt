package dev.nanoai.mobile.services

import android.animation.ValueAnimator
import android.content.Context
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import kotlin.math.abs

/**
 * NanoBubbleTouchHelper — Manejador táctil magnético y acoplamiento lateral estilo iOS.
 *
 * QUÉ: Proporciona arrastre suave, snap magnético a los bordes y retracción a pestaña lateral.
 * CÓMO: MotionEvent analiza desplazamiento; ValueAnimator anima el snap en 220ms.
 * POR QUÉ: Extrae la lógica de interacción de NanoFloatingService manteniendo archivos < 180 líneas (SOLID-S).
 * ZOMBI: cancel() limpia cualquier ValueAnimator activo al destruir el servicio.
 */
internal class NanoBubbleTouchHelper(
    private val context: Context,
    private val layout: WindowManager.LayoutParams,
    private val onUpdate: () -> Unit,
    private val onClick: () -> Unit,
    private val onDoubleTap: () -> Unit,
    onDragMotion: (Float, Float) -> Unit,
) : View.OnTouchListener {

    private fun dp(n: Int) = NanoOverlayStyle.dp(context, n)
    private val deformation = NanoOwlDragDeformation(
        context.resources.displayMetrics.density, onDragMotion,
    )
    private var snapping: ValueAnimator? = null
    private var sx = 0f; private var sy = 0f; private var px = 0; private var py = 0
    private var moved = false
    private var ignoreTapUp = false
    private var lastDownTime = 0L

    /** Mantiene el gesto magnético y envía el movimiento renderizado a la lente. */
    override fun onTouch(v: View, e: MotionEvent): Boolean {
        when (e.actionMasked) {
            MotionEvent.ACTION_DOWN -> {
                deformation.begin(e)
                sx = e.rawX; sy = e.rawY; px = layout.x; py = layout.y
                moved = false
                snapping?.cancel()
                val now = android.os.SystemClock.uptimeMillis()
                if (now - lastDownTime < 280) {
                    // El UP del segundo toque no debe abrir el panel y deshacer
                    // el acople que acaba de pedir el doble toque.
                    ignoreTapUp = true
                    onDoubleTap()
                    return true
                }
                ignoreTapUp = false
                lastDownTime = now
                return true
            }
            MotionEvent.ACTION_MOVE -> {
                if (abs(e.rawX - sx) > dp(5) || abs(e.rawY - sy) > dp(5)) moved = true
                deformation.move(e, moved && !ignoreTapUp)
                if (moved) {
                    val d = context.resources.displayMetrics
                    layout.x = (px + e.rawX - sx).toInt().coerceIn(0, (d.widthPixels - layout.width).coerceAtLeast(0))
                    layout.y = (py + e.rawY - sy).toInt().coerceIn(0, (d.heightPixels - layout.height).coerceAtLeast(0))
                    onUpdate()
                }
                return true
            }
            MotionEvent.ACTION_CANCEL -> {
                deformation.release()
                ignoreTapUp = false
                moved = false
                snapping?.cancel()
                return true
            }
            MotionEvent.ACTION_UP -> {
                if (ignoreTapUp) {
                    ignoreTapUp = false
                    deformation.release()
                    return true
                }
                if (moved) snapToEdge() else onClick()
                return true
            }
        }
        return false
    }

    /** Usa el mismo cuadro para el acople de la ventana y la tensión del cristal. */
    private fun snapToEdge() {
        val d = context.resources.displayMetrics
        val limit = (d.widthPixels - layout.width).coerceAtLeast(0)
        val goal = if (layout.x < limit / 2) dp(6) else (limit - dp(6)).coerceAtLeast(0)
        snapping = ValueAnimator.ofInt(layout.x, goal).apply {
            duration = 220
            addUpdateListener {
                layout.x = (it.animatedValue as Int).coerceIn(0, limit)
                deformation.followSnap(goal - layout.x)
                onUpdate()
            }
            start()
        }
    }

    /** Libera tanto el acople de la ventana como el retorno de su lente. */
    fun cancel() {
        deformation.clear()
        snapping?.cancel()
        snapping = null
    }
}

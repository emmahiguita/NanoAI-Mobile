package dev.nanoai.mobile.services

import android.animation.ValueAnimator
import android.view.MotionEvent
import android.view.animation.DecelerateInterpolator
import kotlin.math.hypot
import kotlin.math.sqrt

/** Traduce el arrastre real de la burbuja en un vector óptico, sin mover su ventana. */
internal class NanoOwlDragDeformation(
    private val density: Float,
    private val paintMotion: (Float, Float) -> Unit,
) {
    private var previousX = 0f
    private var previousY = 0f
    private var previousAt = 0L
    private var x = 0f
    private var y = 0f
    private var rebound: ValueAnimator? = null

    /** Empieza en el primer contacto y suelta cualquier retorno anterior. */
    fun begin(event: MotionEvent) {
        clear()
        previousX = event.rawX
        previousY = event.rawY
        previousAt = event.eventTime
    }

    /** Usa dp/s y responde en la misma muestra cuando se invierte el sentido. */
    fun move(event: MotionEvent, dragged: Boolean) {
        val elapsed = (event.eventTime - previousAt).coerceIn(4L, 65L)
        val dx = (event.rawX - previousX) * 1000f / (density * elapsed)
        val dy = (event.rawY - previousY) * 1000f / (density * elapsed)
        previousAt = event.eventTime
        previousX = event.rawX
        previousY = event.rawY
        if (!dragged || !ValueAnimator.areAnimatorsEnabled()) return

        val speed = hypot(dx, dy)
        val gain = if (speed < 12f) 0f else
            sqrt((speed - 12f) / 420f).coerceAtMost(1f) / speed
        val nextX = dx * gain
        val nextY = dy * gain
        val blend = if (nextX * x + nextY * y <= 0f) 1f else .64f
        apply(x + (nextX - x) * blend, y + (nextY - y) * blend)
    }

    /** Alinea la tensión al acople magnético y la elimina al llegar al borde. */
    fun followSnap(remainingPixels: Int) {
        val tension = if (ValueAnimator.areAnimatorsEnabled()) {
            (remainingPixels / (density * 30f)).coerceIn(-.82f, .82f)
        } else 0f
        apply(tension, 0f)
    }

    /** Retira la tensión del cristal cuando no hay un acople en curso. */
    fun release() {
        if (x == 0f && y == 0f) return
        if (!ValueAnimator.areAnimatorsEnabled()) {
            clear()
            return
        }
        val fromX = x
        val fromY = y
        rebound?.cancel()
        rebound = ValueAnimator.ofFloat(1f, 0f).apply {
            duration = 180L
            interpolator = DecelerateInterpolator(1.7f)
            addUpdateListener { animator ->
                val amount = animator.animatedValue as Float
                apply(fromX * amount, fromY * amount)
            }
            start()
        }
    }

    /** Detiene el retorno cuando la ventana se destruye o recibe otro toque. */
    fun clear() {
        rebound?.cancel()
        rebound = null
        apply(0f, 0f)
    }

    /** Publica solo la geometría óptica. El servicio conserva la navegación. */
    private fun apply(motionX: Float, motionY: Float) {
        if (x == motionX && y == motionY) return
        x = motionX
        y = motionY
        paintMotion(x, y)
    }
}

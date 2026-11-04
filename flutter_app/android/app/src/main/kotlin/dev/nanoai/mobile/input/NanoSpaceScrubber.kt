package dev.nanoai.mobile.input

import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import kotlin.math.abs

/**
 * QUÉ HACE: Manejador de deslizamiento horizontal sobre la barra espaciadora para mover el cursor (modo trackpad).
 * CÓMO SE CONECTA: Atiende los eventos táctiles de KeyType.SPACE en NanoKeyFactory y NanoKeyboardView.
 * POR QUÉ TOMA ESTAS DECISIONES: Replica la funcionalidad más valorada de Gboard e iOS, permitiendo
 * desplazar el cursor con precisión milimétrica sin tapar el texto con el dedo (< 80 líneas).
 */
internal class NanoSpaceScrubber(
    private val density: Float,
    private val onSpacePress: () -> Unit,
    private val onMoveCursor: (Int) -> Unit,
) {
    private var startX = 0f
    private var isScrubbing = false
    private val scrubStepPx = 18f * density

    fun onTouch(v: View, event: MotionEvent): Boolean = when (event.actionMasked) {
        MotionEvent.ACTION_DOWN -> {
            v.parent?.requestDisallowInterceptTouchEvent(true)
            v.isPressed = true
            startX = event.x
            isScrubbing = false
            v.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
            true
        }
        MotionEvent.ACTION_MOVE -> {
            val deltaX = event.x - startX
            if (abs(deltaX) >= scrubStepPx) {
                isScrubbing = true
                val direction = if (deltaX > 0) 1 else -1
                onMoveCursor(direction)
                v.performHapticFeedback(HapticFeedbackConstants.CLOCK_TICK)
                startX = event.x
            }
            true
        }
        MotionEvent.ACTION_UP -> {
            v.isPressed = false
            val wasScrubbing = isScrubbing
            isScrubbing = false
            val inside = event.x in 0f..v.width.toFloat() && event.y in 0f..v.height.toFloat()
            if (!wasScrubbing && inside) {
                onSpacePress()
            }
            true
        }
        MotionEvent.ACTION_CANCEL -> {
            v.isPressed = false
            isScrubbing = false
            true
        }
        else -> false
    }
}

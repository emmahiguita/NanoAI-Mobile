package dev.nanoai.mobile.input

import android.os.Handler
import android.os.Looper
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View

/**
 * QUÉ HACE: Manejador de pulsación continua, aceleración y gesto de borrado de palabra por deslizamiento.
 * CÓMO SE CONECTA: Atiende eventos onTouch en la tecla Backspace de NanoKeyboardView.
 * POR QUÉ TOMA ESTAS DECISIONES: Provee aceleración de 45ms a 25ms y gesto swipe-left para eliminar
 * palabras completas de un solo movimiento como Gboard (< 85 líneas).
 */
internal class NanoBackspaceHandler(
    private val density: Float,
    private val onEraseChar: () -> Unit,
    private val onEraseWord: () -> Unit,
    private val onUpdate: () -> Unit,
) {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var backspaceRunnable: Runnable? = null
    private var repeatCount = 0
    private var startX = 0f
    private var swipedWord = false
    private val swipeThreshold = 42f * density

    fun onTouch(v: View, event: MotionEvent): Boolean = when (event.actionMasked) {
        MotionEvent.ACTION_DOWN -> {
            v.parent?.requestDisallowInterceptTouchEvent(true)
            v.isPressed = true
            startX = event.x
            swipedWord = false
            v.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
            onEraseChar()
            repeatCount = 0
            backspaceRunnable = object : Runnable {
                override fun run() {
                    onEraseChar()
                    repeatCount++
                    val delay = if (repeatCount > 8) 25L else 45L
                    mainHandler.postDelayed(this, delay)
                }
            }
            mainHandler.postDelayed(backspaceRunnable!!, 280)
            true
        }
        MotionEvent.ACTION_MOVE -> {
            val deltaX = startX - event.x
            if (!swipedWord && deltaX > swipeThreshold) {
                swipedWord = true
                dispose()
                v.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                onEraseWord()
            }
            true
        }
        MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> {
            v.isPressed = false
            dispose()
            onUpdate()
            true
        }
        else -> false
    }

    fun dispose() {
        backspaceRunnable?.let { mainHandler.removeCallbacks(it) }
        backspaceRunnable = null
    }
}

package dev.nanoai.mobile.input

import android.annotation.SuppressLint
import android.content.Context
import android.graphics.Typeface
import android.os.Handler
import android.os.Looper
import android.view.Gravity
import android.view.HapticFeedbackConstants
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.widget.TextView
import kotlin.math.hypot

/**
 * QUÉ HACE: Fábrica de vistas para teclas de Nano Keyboard ultrarrápido (0ms de latencia percibida).
 * CÓMO SE CONECTA: NanoKeyboardRowsBuilder usa createKey para instanciar y cablear cada tecla.
 * POR QUÉ TOMA ESTAS DECISIONES: Cachea el Typeface globalmente para arranque instantáneo, bloquea
 * interceptaciones de touch del padre, vincula trackpad de espacio y descarta deslizamientos erráticos (< 170 líneas).
 */
internal object NanoKeyFactory {

    private val KEY_TYPEFACE: Typeface = Typeface.create("sans-serif", Typeface.NORMAL)
    private val longPressHandler = Handler(Looper.getMainLooper())

    @SuppressLint("ClickableViewAccessibility")
    fun createKey(
        context: Context,
        model: KeyModel,
        palette: NanoKeyboardTheme.Palette,
        density: Float,
        actionLabel: String,
        onKeyPress: (KeyModel) -> Unit,
        onAltSelected: (String) -> Unit,
        onBackspaceTouch: (View, MotionEvent) -> Boolean,
        onSpaceTouch: ((View, MotionEvent) -> Boolean)? = null,
    ): TextView {
        val btn = TextView(context).apply {
            gravity = Gravity.CENTER
            typeface = KEY_TYPEFACE
            textSize = when (model.type) {
                KeyType.CHARACTER -> if (model.primaryText.length > 1) 13f else 19f
                KeyType.SPACE -> 12f
                KeyType.ENTER -> 13.5f
                KeyType.EMOJI -> 16f
                else -> 13.5f
            }
            isClickable = false
            isFocusable = false
            isSaveEnabled = false
        }

        applyKeyVisuals(btn, model, palette, density, actionLabel)
        setupTouchListener(btn, model, palette, density, onKeyPress, onAltSelected, onBackspaceTouch, onSpaceTouch)
        return btn
    }

    private fun applyKeyVisuals(
        btn: TextView,
        model: KeyModel,
        palette: NanoKeyboardTheme.Palette,
        density: Float,
        actionLabel: String,
    ) {
        btn.text = if (model.type == KeyType.ENTER) actionLabel else model.primaryText

        val isAction = model.type == KeyType.ENTER
        val normalBg = when {
            isAction -> palette.keyActionBackground
            model.isSpecial || model.type == KeyType.SHIFT -> palette.keySpecialBackground
            else -> palette.keyBackground
        }
        val pressedBg = when {
            isAction -> palette.keySpecialBackground
            else -> palette.keyPressed
        }
        val textColor = when {
            isAction -> palette.textAction
            else -> palette.textPrimary
        }
        btn.setTextColor(textColor)
        btn.background = NanoKeyboardTheme.keyStateListDrawable(
            normalBg = normalBg,
            pressedBg = pressedBg,
            borderColor = palette.keyBorder,
            cornerRadiusDp = 7.5f,
            density = density,
        )
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun setupTouchListener(
        btn: View,
        model: KeyModel,
        palette: NanoKeyboardTheme.Palette,
        density: Float,
        onKeyPress: (KeyModel) -> Unit,
        onAltSelected: (String) -> Unit,
        onBackspaceTouch: (View, MotionEvent) -> Boolean,
        onSpaceTouch: ((View, MotionEvent) -> Boolean)?,
    ) {
        if (model.type == KeyType.BACKSPACE) {
            btn.setOnTouchListener { v, event -> onBackspaceTouch(v, event) }
            return
        }
        if (model.type == KeyType.SPACE && onSpaceTouch != null) {
            btn.setOnTouchListener { v, event -> onSpaceTouch(v, event) }
            return
        }

        val touchSlop = ViewConfiguration.get(btn.context).scaledTouchSlop.toFloat()
        var startX = 0f
        var startY = 0f
        var longPressed = false

        val longPressRunnable = Runnable {
            if (model.alternatives.isNotEmpty()) {
                longPressed = true
                btn.performHapticFeedback(HapticFeedbackConstants.LONG_PRESS)
                NanoKeyPopup.show(btn, model.alternatives, palette, density) { selected ->
                    onAltSelected(selected)
                }
            }
        }

        btn.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    v.parent?.requestDisallowInterceptTouchEvent(true)
                    v.isPressed = true
                    longPressed = false
                    startX = event.x
                    startY = event.y
                    v.performHapticFeedback(HapticFeedbackConstants.KEYBOARD_TAP)
                    if (model.alternatives.isNotEmpty()) {
                        longPressHandler.postDelayed(longPressRunnable, 360)
                    }
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    if (hypot(event.x - startX, event.y - startY) > touchSlop) {
                        longPressHandler.removeCallbacks(longPressRunnable)
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    v.isPressed = false
                    longPressHandler.removeCallbacks(longPressRunnable)
                    val inside = event.x in 0f..v.width.toFloat() && event.y in 0f..v.height.toFloat()
                    if (!longPressed && inside) {
                        onKeyPress(model)
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    v.isPressed = false
                    longPressHandler.removeCallbacks(longPressRunnable)
                    true
                }
                else -> false
            }
        }
    }
}

package dev.nanoai.mobile.services

import android.content.Context
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import kotlin.math.abs

/**
 * QUÉ HACE: Muestra una píldora flotante compacta sobre la app escaneada (`● Paso N`, `✓ Check`, `■ Fin`).
 * CÓMO FUNCIONA: Usa `TYPE_APPLICATION_OVERLAY` con `FLAG_NOT_FOCUSABLE` para nunca cerrar ni robar el teclado IME
 *                de la aplicación probada; permite arrastrar la píldora si tapa algún control.
 * POR QUÉ EXISTE: Ofrece control en vivo del Modo Escaneo sin acoplarse a `NanoOwlWindowService.kt` (197 líneas).
 */
internal object FlowScanOverlayHud {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var rootView: View? = null
    private var countView: TextView? = null
    private var layoutParams: WindowManager.LayoutParams? = null

    val isShowing: Boolean
        get() = rootView != null

    /** Monta el HUD flotante si el permiso de superposición está concedido. */
    fun show(
        context: Context,
        onCheckpoint: () -> Unit,
        onFinish: () -> Unit,
    ): Boolean {
        val appCtx = context.applicationContext
        if (!Settings.canDrawOverlays(appCtx)) return false
        dismiss()

        val wm = appCtx.getSystemService(Context.WINDOW_SERVICE) as? WindowManager ?: return false
        val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }
        val params = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            type,
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.CENTER_HORIZONTAL
            y = dp(appCtx, 48)
        }

        val label = pillText(appCtx, "● Escaneo (0)", Color.rgb(248, 250, 252), bold = true)
        val checkBtn = actionChip(appCtx, "✓ Check", Color.rgb(56, 189, 248)) { onCheckpoint() }
        val finishBtn = actionChip(appCtx, "■ Fin", Color.rgb(248, 113, 113)) { onFinish() }

        val container = LinearLayout(appCtx).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            setPadding(dp(appCtx, 12), dp(appCtx, 7), dp(appCtx, 10), dp(appCtx, 7))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(appCtx, 24).toFloat()
                setColor(Color.argb(236, 15, 20, 32))
                setStroke(dp(appCtx, 1), Color.argb(130, 56, 189, 248))
            }
            addView(label)
            addView(spacer(appCtx, 8))
            addView(checkBtn)
            addView(spacer(appCtx, 6))
            addView(finishBtn)
        }
        attachDragHandle(label, container, wm, params)

        return try {
            wm.addView(container, params)
            windowManager = wm
            rootView = container
            countView = label
            layoutParams = params
            true
        } catch (_: RuntimeException) {
            dismiss()
            false
        }
    }

    /** Actualiza en el hilo principal el contador de pasos grabados. */
    fun updateCount(count: Int) {
        mainHandler.post {
            countView?.text = "● Escaneo ($count)"
        }
    }

    /** Remueve de forma determinista el overlay y limpia referencias para evitar zombis. */
    fun dismiss() {
        mainHandler.post {
            val view = rootView
            val wm = windowManager
            rootView = null
            countView = null
            layoutParams = null
            windowManager = null
            if (view != null && wm != null) {
                runCatching { wm.removeView(view) }
            }
        }
    }

    private fun attachDragHandle(
        handle: View,
        container: View,
        wm: WindowManager,
        params: WindowManager.LayoutParams,
    ) {
        var startX = 0
        var startY = 0
        var touchX = 0f
        var touchY = 0f
        handle.setOnTouchListener { _, ev ->
            when (ev.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    startX = params.x
                    startY = params.y
                    touchX = ev.rawX
                    touchY = ev.rawY
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (ev.rawX - touchX).toInt()
                    val dy = (ev.rawY - touchY).toInt()
                    if (abs(dx) > 3 || abs(dy) > 3) {
                        params.x = startX + dx
                        params.y = (startY + dy).coerceAtLeast(0)
                        runCatching { wm.updateViewLayout(container, params) }
                    }
                    true
                }
                else -> false
            }
        }
    }

    private fun pillText(ctx: Context, text: String, color: Int, bold: Boolean = false): TextView =
        TextView(ctx).apply {
            this.text = text
            setTextColor(color)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
            if (bold) setTypeface(typeface, Typeface.BOLD)
        }

    private fun actionChip(ctx: Context, label: String, accent: Int, onClick: () -> Unit): TextView =
        pillText(ctx, label, accent, bold = true).apply {
            setPadding(dp(ctx, 9), dp(ctx, 4), dp(ctx, 9), dp(ctx, 4))
            background = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dp(ctx, 14).toFloat()
                setColor(Color.argb(38, Color.red(accent), Color.green(accent), Color.blue(accent)))
            }
            setOnClickListener { onClick() }
        }

    private fun spacer(ctx: Context, widthDp: Int): View =
        View(ctx).apply { layoutParams = LinearLayout.LayoutParams(dp(ctx, widthDp), 1) }

    private fun dp(ctx: Context, value: Int): Int =
        (value * ctx.resources.displayMetrics.density).toInt()
}

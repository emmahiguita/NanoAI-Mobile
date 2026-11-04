package dev.nanoai.mobile.services

import android.content.Context
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Handler
import android.os.Looper
import android.util.TypedValue
import android.view.Gravity
import android.view.View
import android.widget.FrameLayout
import android.widget.TextView

/**
 * QUÉ HACE: Añade un indicador visual (badge de notificación pendiente) sobre la
 * burbuja flotante existente de NanoOwlWindowService ("Modo Asistente").
 * CÓMO FUNCIONA: Se acopla como vista hija del FrameLayout `bubble` sin crear una
 * segunda ventana WindowManager ni otro motor Flutter. Sincroniza el contador de
 * avisos en el hilo principal.
 * POR QUÉ: Reutiliza el Búho flotante existente como punto de entrada de avisos y
 * borradores de Nano sin duplicar overlays ni competir por NanoUiFlutterEngine.
 */
object NanoOwlNotificationBadge {
    private val mainHandler = Handler(Looper.getMainLooper())
    private var badgeView: TextView? = null
    private var pendingCount: Int = 0
    @Volatile
    var lastPendingRoute: String? = null
        private set

    /**
     * Acopla el indicador visual en la esquina superior derecha de la esfera del Búho.
     */
    fun attach(context: Context, bubble: FrameLayout) {
        val density = context.resources.displayMetrics.density
        val sizePx = (18 * density).toInt()
        val marginPx = (3 * density).toInt()
        val badge = TextView(context).apply {
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 10f)
            typeface = android.graphics.Typeface.DEFAULT_BOLD
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(Color.parseColor("#FF3B5C"))
                setStroke((1.5f * density).toInt(), Color.parseColor("#CC0F172A"))
            }
            visibility = if (pendingCount > 0) View.VISIBLE else View.GONE
            text = if (pendingCount > 9) "9+" else pendingCount.toString()
        }
        val params = FrameLayout.LayoutParams(
            sizePx,
            sizePx,
            Gravity.TOP or Gravity.END,
        ).apply {
            topMargin = marginPx
            marginEnd = marginPx
        }
        bubble.addView(badge, params)
        badgeView = badge
    }

    /**
     * Desacopla la referencia a la vista al destruir NanoOwlWindowService para evitar fugas.
     */
    fun detach() {
        badgeView = null
    }

    /**
     * Incrementa el contador de avisos pendientes sobre la burbuja del Búho.
     */
    fun notifyPending(route: String = "/automation/messages") {
        lastPendingRoute = route
        mainHandler.post {
            pendingCount = (pendingCount + 1).coerceAtMost(99)
            syncBadgeView()
        }
    }

    /**
     * Limpia el indicador cuando el usuario abre el panel del Búho o atiende la notificación.
     */
    fun clear() {
        lastPendingRoute = null
        mainHandler.post {
            pendingCount = 0
            syncBadgeView()
        }
    }

    private fun syncBadgeView() {
        val view = badgeView ?: return
        if (pendingCount <= 0) {
            view.visibility = View.GONE
        } else {
            view.text = if (pendingCount > 9) "9+" else pendingCount.toString()
            view.visibility = View.VISIBLE
        }
    }
}

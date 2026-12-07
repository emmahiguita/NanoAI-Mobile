package dev.nanoai.mobile.services

import android.content.Context
import android.graphics.PixelFormat
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.view.Gravity
import android.view.View
import android.view.WindowManager

/**
 * Ancla overlay mínima (1x1 px invisible, no táctil) para sesiones de voz fuera de Nano.
 *
 * QUÉ HACE: registra una ventana `TYPE_APPLICATION_OVERLAY` pasiva mientras
 * `NanoVoiceForegroundService` está activo y el permiso de superposición está concedido.
 * CÓMO FUNCIONA: añade/elimina una `View` transparente de 1x1 px en el hilo principal
 * con `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCHABLE` para no interferir con toques ni teclado.
 * POR QUÉ EXISTE: en Android 15/16 (`targetSdk 36`) y ColorOS, tener `SYSTEM_ALERT_WINDOW`
 * concedido no evita `BAL_BLOCK` (code=102) si `callingUidHasNonAppVisibleWindow` es false;
 * esta ancla mantiene legítima la apertura de apps por voz desde cualquier pantalla.
 */
internal object NanoVoiceOverlayAnchor {

    private val mainHandler = Handler(Looper.getMainLooper())
    private var anchorView: View? = null
    private var windowManager: WindowManager? = null

    fun attach(context: Context) {
        val appCtx = context.applicationContext
        mainHandler.post {
            if (anchorView != null) return@post
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && !Settings.canDrawOverlays(appCtx)) {
                return@post
            }
            val wm = appCtx.getSystemService(Context.WINDOW_SERVICE) as? WindowManager ?: return@post
            val type = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }
            val params = WindowManager.LayoutParams(
                1,
                1,
                type,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                PixelFormat.TRANSLUCENT,
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                x = 0
                y = 0
                alpha = 0.01f
            }
            val view = View(appCtx)
            runCatching {
                wm.addView(view, params)
                anchorView = view
                windowManager = wm
            }
        }
    }

    fun detach() {
        mainHandler.post {
            val view = anchorView ?: return@post
            val wm = windowManager
            anchorView = null
            windowManager = null
            runCatching { wm?.removeViewImmediate(view) }
        }
    }
}

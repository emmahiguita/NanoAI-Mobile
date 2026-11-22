package dev.nanoai.mobile

import android.app.Activity
import android.graphics.Color
import android.os.Build
import android.view.View
import android.view.WindowInsets
import android.view.WindowInsetsController
import android.view.WindowManager
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsCompat
import androidx.core.view.WindowInsetsControllerCompat

/**
 * Configura el modo Edge-to-Edge e inmersión sticky de [MainActivity].
 *
 * Responsabilidad única (SRP): aislar la manipulación de `Window`, cutouts y
 * `WindowInsetsController` evitando registrar múltiples listeners duplicados
 * en `decorView` o reprogramar callbacks tras destruir la Activity.
 */
internal class MainActivityWindowController(
    private val activity: Activity,
) {
    private var listenerAttached = false

    /** Configura ventanas sin bordes, cutout en muesca y barras transparentes en `onCreate`. */
    fun configureEdgeToEdge() {
        val window = activity.window
        window.addFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes.layoutInDisplayCutoutMode =
                WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
        window.statusBarColor = Color.TRANSPARENT
        window.navigationBarColor = Color.TRANSPARENT
        applyImmersiveMode()
    }

    /** Oculta barras del sistema en modo sticky y registra el listener una sola vez. */
    fun applyImmersiveMode() {
        if (activity.isFinishing || activity.isDestroyed) return
        val window = activity.window
        window.addFlags(WindowManager.LayoutParams.FLAG_FULLSCREEN)
        window.decorView.post {
            if (activity.isFinishing || activity.isDestroyed) return@post
            WindowCompat.getInsetsController(window, window.decorView).apply {
                systemBarsBehavior =
                    WindowInsetsControllerCompat.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                hide(WindowInsetsCompat.Type.systemBars())
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                window.insetsController?.let { controller ->
                    controller.systemBarsBehavior =
                        WindowInsetsController.BEHAVIOR_SHOW_TRANSIENT_BARS_BY_SWIPE
                    controller.hide(WindowInsets.Type.systemBars())
                }
            }
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_IMMERSIVE_STICKY
                    or View.SYSTEM_UI_FLAG_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN
                    or View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
                    or View.SYSTEM_UI_FLAG_LAYOUT_STABLE
                )
            if (!listenerAttached) {
                listenerAttached = true
                @Suppress("DEPRECATION")
                window.decorView.setOnSystemUiVisibilityChangeListener { visibility ->
                    if ((visibility and View.SYSTEM_UI_FLAG_FULLSCREEN) == 0 &&
                        !activity.isFinishing &&
                        !activity.isDestroyed
                    ) {
                        window.decorView.postDelayed({ applyImmersiveMode() }, 500)
                    }
                }
            }
        }
    }
}

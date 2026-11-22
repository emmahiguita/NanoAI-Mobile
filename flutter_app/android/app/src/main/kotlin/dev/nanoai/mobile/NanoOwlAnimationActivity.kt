package dev.nanoai.mobile

import android.os.Bundle
import androidx.appcompat.app.AppCompatActivity
import androidx.constraintlayout.motion.widget.MotionLayout
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat

/**
 * QUÉ HACE: Actividad nativa para previsualización y reproducción de la cinemática
 * heroica de Nano (búho asistente) con aceleración completa por hardware.
 *
 * CÓMO FUNCIONA: Infla activity_nano_owl_animation y gestiona el ciclo de vida
 * de la transición MotionLayout (entrada heroica con rebote + replay táctil).
 *
 * POR QUÉ: Permite probar, medir y verificar la animación MotionLayout en Android Studio
 * y en dispositivo físico sin requerir inicializar todo el runtime de Flutter.
 */
class NanoOwlAnimationActivity : AppCompatActivity() {

    private lateinit var motionLayout: MotionLayout

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        configureImmersiveTheme()
        setContentView(R.layout.activity_nano_owl_animation)

        motionLayout = findViewById(R.id.motion_container)
        motionLayout.setOnClickListener {
            // Permite repetir la cinemática heroica al tocar
            motionLayout.setTransition(R.id.start_state, R.id.end_state)
            motionLayout.transitionToEnd()
        }
    }

    /** Configura renderizado full-bleed inmersivo con barra de estado oscura. */
    private fun configureImmersiveTheme() {
        WindowCompat.setDecorFitsSystemWindows(window, false)
        window.statusBarColor = 0xFF0D0E15.toInt()
        window.navigationBarColor = 0xFF0D0E15.toInt()

        val controller = WindowInsetsControllerCompat(window, window.decorView)
        controller.isAppearanceLightStatusBars = false
        controller.isAppearanceLightNavigationBars = false
    }

    override fun onResume() {
        super.onResume()
        if (::motionLayout.isInitialized && motionLayout.currentState == R.id.start_state) {
            motionLayout.transitionToEnd()
        }
    }
}

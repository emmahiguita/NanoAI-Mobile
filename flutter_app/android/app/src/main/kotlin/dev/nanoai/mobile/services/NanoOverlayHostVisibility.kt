package dev.nanoai.mobile.services

import android.app.Activity
import android.app.Application
import android.content.Context
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.MainActivity

/** Observa la Activity propietaria sin sondeos. El servicio puede seguir activo
 * fuera de Nano, pero sus ventanas se apartan cuando Nano vuelve a primer plano. */
internal class NanoOverlayHostVisibility(
    context: Context,
    private val changed: (Boolean) -> Unit,
) : Application.ActivityLifecycleCallbacks {
    companion object {
        @Volatile
        private var instance: NanoOverlayHostVisibility? = null

        fun onHostForeground(isForeground: Boolean) {
            Handler(Looper.getMainLooper()).post {
                instance?.update(isForeground)
            }
        }
    }

    private val app = context.applicationContext as Application
    private var attached = false
    private var hostVisible = MainActivity.isForeground

    /** Registra una sola suscripción y publica el estado real inicial. */
    fun attach() {
        if (attached) return
        attached = true
        instance = this
        app.registerActivityLifecycleCallbacks(this)
        changed(MainActivity.isForeground)
    }

    /** El servicio es dueño de esta suscripción; no detiene ninguna acción. */
    fun detach() {
        if (!attached) return
        attached = false
        if (instance === this) instance = null
        app.unregisterActivityLifecycleCallbacks(this)
    }

    /** Evita reconstruir ventanas por cada callback de una misma transición. */
    private fun update(visible: Boolean) {
        if (!attached) return
        hostVisible = visible
        changed(visible)
    }

    override fun onActivityStarted(activity: Activity) {
        if (activity is MainActivity) onHostForeground(true)
    }

    override fun onActivityResumed(activity: Activity) {
        if (activity is MainActivity) onHostForeground(true)
    }

    override fun onActivityStopped(activity: Activity) {
        // Rotar Nano no es abrir otra app: la Activity sustituta conserva dueño.
        if (activity is MainActivity && !activity.isChangingConfigurations) onHostForeground(false)
    }

    override fun onActivityCreated(activity: Activity, state: Bundle?) = Unit
    override fun onActivityPaused(activity: Activity) = Unit
    override fun onActivitySaveInstanceState(activity: Activity, state: Bundle) = Unit
    override fun onActivityDestroyed(activity: Activity) = Unit
}

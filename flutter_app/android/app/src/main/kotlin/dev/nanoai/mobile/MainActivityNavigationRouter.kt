package dev.nanoai.mobile

import android.content.Intent
import io.flutter.plugin.common.MethodChannel

/**
 * Traduce los [Intent] de arranque en frío y warm-start de [MainActivity] a rutas
 * y llamadas sobre el canal `com.nanoai/navigation`.
 *
 * Responsabilidad única (SRP): centralizar el enrutamiento desde notificaciones,
 * Preferencias del sistema (`ACTION_APPLICATION_PREFERENCES`) y Nano Everywhere.
 */
internal object MainActivityNavigationRouter {

    /** Resuelve la ruta inicial de Flutter en arranque en frío. */
    fun resolveInitialRoute(intent: Intent?, fallback: String?): String? =
        when {
            intent?.getStringExtra("nano_action") == "open_composer" ->
                intent.getStringExtra("route") ?: "/automation/messages"
            intent?.getStringExtra("action") == "open_assistant" -> "/chat"
            intent?.hasExtra("route") == true -> intent.getStringExtra("route")
            intent?.action == Intent.ACTION_APPLICATION_PREFERENCES -> "/settings"
            else -> fallback
        }

    /** Despacha navegación en caliente hacia Flutter cuando llega un nuevo [Intent]. */
    fun handleNewIntent(intent: Intent, navigationChannel: MethodChannel?) {
        when {
            intent.getStringExtra("nano_action") == "open_composer" -> {
                val route = intent.getStringExtra("route") ?: "/automation/messages"
                navigationChannel?.invokeMethod("openComposer", route)
            }
            intent.action == Intent.ACTION_APPLICATION_PREFERENCES -> {
                navigationChannel?.invokeMethod("openSettings", null)
            }
            intent.hasExtra("route") -> {
                intent.getStringExtra("route")?.let { route ->
                    navigationChannel?.invokeMethod("navigate", route)
                }
            }
            intent.getStringExtra("action") == "open_owl_hub" ||
                intent.getStringExtra("action") == "open_assistant" -> {
                navigationChannel?.invokeMethod("openOwlHub", null)
            }
        }
        val prompt = intent.getStringExtra("nano.entry.prompt")
        if (!prompt.isNullOrBlank()) {
            intent.removeExtra("nano.entry.prompt")
            navigationChannel?.invokeMethod("submitPrompt", prompt)
        }
    }
}

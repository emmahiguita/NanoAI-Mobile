package dev.nanoai.mobile

import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.MethodChannel

/**
 * Traduce los [Intent] de arranque en frío y warm-start de [MainActivity] a rutas
 * y llamadas sobre el canal `com.nanoai/navigation`.
 *
 * Responsabilidad única (SRP): valida autenticidad interna mediante [NanoInternalIntentGuard]
 * para impedir que apps externas inyecten rutas privilegiadas (`/terminal/shell?cmd=...`) o prompts.
 */
internal object MainActivityNavigationRouter {

    /** Resuelve la ruta inicial de Flutter en arranque en frío tras verificar origen confiable. */
    fun resolveInitialRoute(context: Context, intent: Intent?, fallback: String?): String? {
        if (intent?.action == Intent.ACTION_APPLICATION_PREFERENCES) return "/settings"
        if (intent?.action == Intent.ACTION_ASSIST) return "/chat?voice=1"
        if (!NanoInternalIntentGuard.isTrusted(context, intent)) return fallback
        return when {
            intent?.getStringExtra("nano_action") == "open_composer" ->
                intent.getStringExtra("route") ?: "/automation/messages"
            intent?.getStringExtra("action") == "open_assistant" -> "/chat"
            intent?.hasExtra("route") == true -> intent.getStringExtra("route")
            else -> fallback
        }
    }

    /** Despacha navegación en caliente hacia Flutter solo si el [Intent] es del sistema o confiable. */
    fun handleNewIntent(context: Context, intent: Intent, navigationChannel: MethodChannel?) {
        if (intent.action == Intent.ACTION_APPLICATION_PREFERENCES) {
            navigationChannel?.invokeMethod("openSettings", null)
            return
        }
        if (intent.action == Intent.ACTION_ASSIST) {
            navigationChannel?.invokeMethod("navigate", "/chat?voice=1")
            return
        }
        if (!NanoInternalIntentGuard.isTrusted(context, intent)) {
            intent.removeExtra("route")
            intent.removeExtra("nano_action")
            intent.removeExtra("action")
            intent.removeExtra("nano.entry.prompt")
            return
        }
        when {
            intent.getStringExtra("nano_action") == "open_composer" -> {
                val route = intent.getStringExtra("route") ?: "/automation/messages"
                navigationChannel?.invokeMethod("openComposer", route)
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

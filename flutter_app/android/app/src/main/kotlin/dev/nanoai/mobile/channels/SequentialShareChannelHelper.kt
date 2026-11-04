package dev.nanoai.mobile.channels

import android.app.Activity
import dev.nanoai.mobile.BuildConfig
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.whatsapp.WhatsAppSequentialMediaSender
import dev.nanoai.mobile.services.whatsapp.WhatsAppSequentialSender
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Puente de ejecución para métodos multi-destinatario del canal `com.nanoai/share`.
 * CÓMO FUNCIONA: Despacha texto vía [WhatsAppSequentialSender] y archivos vía [WhatsAppSequentialMediaSender].
 * POR QUÉ: Mantiene [ShareChannelHandler] ligero y desacoplado (< 60 líneas).
 */
internal object SequentialShareChannelHelper {
    fun handleText(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        if (!validatePreconditions(result)) return
        val recipients = call.argument<List<String>>("recipients").orEmpty()
        val text = call.argument<String>("text").orEmpty()
        val pkg = call.argument<String>("package")?.takeIf { it == "com.whatsapp.w4b" } ?: "com.whatsapp"
        WhatsAppSequentialSender(activity).send(recipients, text, pkg) { ok, outcomes ->
            result.success(mapOf("ok" to ok, "outcomes" to outcomes.map { it.toMap() }))
        }
    }

    fun handleMedia(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        if (!validatePreconditions(result)) return
        val path = call.argument<String>("path").orEmpty()
        val recipients = call.argument<List<String>>("recipients").orEmpty()
        val caption = call.argument<String>("caption").orEmpty()
        val pkg = call.argument<String>("package")?.takeIf { it == "com.whatsapp.w4b" } ?: "com.whatsapp"
        WhatsAppSequentialMediaSender(activity).send(path, recipients, caption, pkg) { ok, outcomes ->
            result.success(mapOf("ok" to ok, "outcomes" to outcomes.map { it.toMap() }))
        }
    }

    private fun validatePreconditions(result: MethodChannel.Result): Boolean {
        if (BuildConfig.PLAY_STORE_BUILD) {
            result.error("unsupported_distribution", "El autoenvío solo está en la edición completa.", null)
            return false
        }
        if (AgentAccessibilityBridge.service == null) {
            result.error("accessibility_disabled", "Activa la Accesibilidad de Nano para enviar.", null)
            return false
        }
        return true
    }
}

package dev.nanoai.mobile.channels

import android.app.Activity
import android.provider.Settings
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
    private fun resolveInstalledWhatsApp(activity: Activity, requested: String?): String {
        val preferred = if (requested == "com.whatsapp.w4b") "com.whatsapp.w4b" else "com.whatsapp"
        val alternate = if (preferred == "com.whatsapp.w4b") "com.whatsapp" else "com.whatsapp.w4b"
        val pm = activity.packageManager
        return listOf(preferred, alternate).firstOrNull { pkg ->
            runCatching { pm.getPackageInfo(pkg, 0); true }.getOrDefault(false)
        } ?: preferred
    }

    fun handleText(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        if (!validatePreconditions(activity, result)) return
        val recipients = call.argument<List<String>>("recipients").orEmpty()
        val text = call.argument<String>("text").orEmpty()
        val pkg = resolveInstalledWhatsApp(activity, call.argument<String>("package"))
        WhatsAppSequentialSender(activity).send(recipients, text, pkg) { ok, outcomes ->
            result.success(mapOf("ok" to ok, "outcomes" to outcomes.map { it.toMap() }))
        }
    }

    fun handleMedia(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        if (!validatePreconditions(activity, result)) return
        val path = call.argument<String>("path").orEmpty()
        val recipients = call.argument<List<String>>("recipients").orEmpty()
        val caption = call.argument<String>("caption").orEmpty()
        val pkg = resolveInstalledWhatsApp(activity, call.argument<String>("package"))
        WhatsAppSequentialMediaSender(activity).send(path, recipients, caption, pkg) { ok, outcomes ->
            result.success(mapOf("ok" to ok, "outcomes" to outcomes.map { it.toMap() }))
        }
    }

    private fun validatePreconditions(activity: Activity, result: MethodChannel.Result): Boolean {
        if (BuildConfig.PLAY_STORE_BUILD) {
            result.error("unsupported_distribution", "El autoenvío solo está en la edición completa.", null)
            return false
        }
        if (AgentAccessibilityBridge.service == null) {
            val enabledInSettings = Settings.Secure.getString(
                activity.contentResolver,
                Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES,
            ).orEmpty().contains(activity.packageName)
            val msg = if (enabledInSettings) {
                "Accesibilidad activada en Ajustes pero desconectada por Android. Desactiva y vuelve a activar NanoAI."
            } else {
                "Activa la Accesibilidad de Nano para enviar."
            }
            result.error("accessibility_disabled", msg, null)
            return false
        }
        return true
    }
}

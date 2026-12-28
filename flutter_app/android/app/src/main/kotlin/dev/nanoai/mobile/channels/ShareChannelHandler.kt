package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.Intent
import android.provider.Settings
import dev.nanoai.mobile.BuildConfig
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.whatsapp.ExactPhoneContactResolver
import dev.nanoai.mobile.services.whatsapp.WhatsAppReturnController
import dev.nanoai.mobile.services.whatsapp.WhatsAppSendProgress
import dev.nanoai.mobile.services.whatsapp.WhatsAppShareMediaBackend
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Expone el canal `com.nanoai/share` para compartir texto y archivos,
 * gestionar el catálogo privado de Nano, consultar estado de accesibilidad y delegar
 * aperturas de chats y envíos programados.
 *
 * CÓMO FUNCIONA: Enruta cada llamada del [MethodChannel] hacia sus colaboradores
 * especializados ([ShareChatRouter], [ShareScheduledAlarmHelper],
 * [SequentialShareChannelHelper] y [CatalogCopyJob]).
 *
 * POR QUÉ EXISTE: Mantiene un único punto de entrada de canal sin concentrar lógica
 * de enrutamiento de mensajería ni programación de alarmas en un solo archivo.
 */
class ShareChannelHandler(private val activity: Activity) : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/share"
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "automationStatus" -> result.success(
                WhatsAppSendProgress.snapshot() + mapOf(
                    "serviceConnected" to (AgentAccessibilityBridge.service != null),
                    "armed" to AgentAccessibilityBridge.isAutoSendArmed,
                    "returning" to WhatsAppReturnController.isReturning,
                ),
            )
            "cancelAutomation" -> {
                val expectedId = call.argument<Number>("operationId")?.toLong()
                val progress = WhatsAppSendProgress.snapshot()
                if (expectedId != null && progress["operationId"] == expectedId) {
                    AgentAccessibilityBridge.disarmAutoSend("Cancelado por el usuario.")
                }
                result.success(null)
            }
            "shareText" -> shareText(call, result)
            "sendToRecipients" -> SequentialShareChannelHelper.handleText(activity, call, result)
            "sendMediaToRecipients" -> SequentialShareChannelHelper.handleMedia(activity, call, result)
            "openChat" -> ShareChatRouter.openChat(activity, call, result)
            "copyToCatalog" -> ShareCatalogHelper.copyToCatalog(activity, call, result)
            "listCatalog" -> ShareCatalogHelper.listCatalog(activity, result)
            "shareFile" -> shareFile(call, result)
            "scheduleWhatsAppMessage" ->
                ShareScheduledAlarmHelper.scheduleWhatsAppMessage(activity, call, result)
            "cancelScheduledWhatsAppMessage" ->
                ShareScheduledAlarmHelper.cancelScheduledWhatsAppMessage(activity, call, result)
            "openExactAlarmSettings" ->
                ShareScheduledAlarmHelper.openExactAlarmSettings(activity, result)
            "isAccessibilityEnabled" -> result.success(AgentAccessibilityBridge.service != null)
            "openAccessibilitySettings" -> openAccessibilitySettings(result)
            else -> result.notImplemented()
        }
    }

    private fun openAccessibilitySettings(result: MethodChannel.Result) {
        try {
            val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            activity.startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("settings_failed", "No se pudo abrir ajustes de accesibilidad: ${e.message}", null)
        }
    }

    /** Comparte texto plano hacia el paquete destino o el selector nativo de Android. */
    private fun shareText(call: MethodCall, result: MethodChannel.Result) {
        val args = call.arguments as? Map<*, *>
        val text = args?.get("text") as? String
        val title = args?.get("title") as? String ?: "NanoAI"
        if (text.isNullOrBlank()) {
            result.error("empty_text", "No hay texto para compartir", null)
            return
        }
        val autoSend = WhatsAppAutoSendPolicy.isRequested(args)
        val targetContact = (args?.get("contact") as? String)?.takeIf { it.isNotBlank() }
        val recipientsList = (args?.get("recipients") as? List<*>)?.mapNotNull { it?.toString() }
        val targetAlias = if (!recipientsList.isNullOrEmpty()) recipientsList.joinToString(", ") else targetContact
        val pkg = ((args?.get("package") ?: args?.get("packageName")) as? String)
            ?.takeIf { it.isNotBlank() } ?: "com.whatsapp"

        if (autoSend && !BuildConfig.PLAY_STORE_BUILD &&
            AgentAccessibilityBridge.service != null && !targetAlias.isNullOrBlank()
        ) {
            AgentAccessibilityBridge.armAutoSendAndReturn(
                targetPkg = pkg,
                targetContact = null,
                expectedAlias = targetAlias,
                expectedText = text,
                timeoutMs = 25_000L,
            )
            activity.startActivity(buildTextIntent(text, pkg))
            result.success(true)
            return
        }

        if (!targetAlias.isNullOrBlank() || pkg == "com.whatsapp" || pkg == "com.whatsapp.w4b") {
            try {
                activity.startActivity(buildTextIntent(text, pkg))
                result.success(true)
                return
            } catch (_: Exception) {
                // Cae al selector genérico si el paquete solicitado no está disponible.
            }
        }

        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            putExtra(Intent.EXTRA_TITLE, title)
        }
        activity.startActivity(Intent.createChooser(send, title))
        result.success(true)
    }

    private fun buildTextIntent(text: String, pkg: String): Intent = Intent(Intent.ACTION_SEND).apply {
        type = "text/plain"
        putExtra(Intent.EXTRA_TEXT, text)
        setPackage(pkg)
        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
    }

    /** Comparte un archivo multimedia hacia WhatsApp mediante [WhatsAppShareMediaBackend]. */
    private fun shareFile(call: MethodCall, result: MethodChannel.Result) {
        if (AgentAccessibilityBridge.isAutoSendArmed || WhatsAppReturnController.isReturning) {
            result.error("automation_busy", "Otra tarea de WhatsApp sigue en curso.", null)
            return
        }
        val args = call.arguments as? Map<*, *>
        val path = args?.get("path") as? String
        val contact = args?.get("contact") as? String
        val caption = args?.get("caption") as? String ?: ""
        val requestedPkg = ((args?.get("package") ?: args?.get("packageName")) as? String)
            ?.takeIf { it.isNotBlank() } ?: "com.whatsapp"
        val autoSend = WhatsAppAutoSendPolicy.isRequested(args)
        val recipientName = args?.get("recipientName")?.toString()?.trim().orEmpty()
        val recipientKind = args?.get("recipientKind")?.toString()?.trim()?.lowercase() ?: "direct"
        val recipientVerified = args?.get("recipientVerified") == true

        if (path.isNullOrBlank()) {
            result.error("empty_path", "Sin archivo para compartir", null)
            return
        }
        // Permite abrir WhatsApp Normal o Business directo (sin contacto) cuando autoSend está desactivado.
        if (contact.isNullOrBlank() && autoSend) {
            result.error("empty_contact", "Sin contacto de destino", null)
            return
        }

        val resolvedPhone = if (contact.isNullOrBlank() || recipientKind == "group" || recipientVerified) null
            else ExactPhoneContactResolver.resolve(activity, contact)
        val success = WhatsAppShareMediaBackend(activity).shareMedia(
            filePath = path,
            targetContact = resolvedPhone ?: contact,
            targetAlias = recipientName,
            recipientKind = recipientKind,
            recipientVerified = recipientVerified,
            caption = caption,
            requestedPackage = requestedPkg,
            autoSend = autoSend,
        )
        if (success) result.success(true)
        else result.error("share_failed", "No se pudo iniciar el flujo de envío multimedia", null)
    }
}

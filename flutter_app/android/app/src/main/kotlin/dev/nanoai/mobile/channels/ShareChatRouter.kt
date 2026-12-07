package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.whatsapp.ExactPhoneContactResolver
import dev.nanoai.mobile.services.whatsapp.WhatsAppReturnController
import dev.nanoai.mobile.services.whatsapp.WhatsAppTextSendBackend
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: Resuelve la apertura de chats en aplicaciones de mensajería externas
 * (WhatsApp, Telegram, Facebook Messenger, Instagram Direct y SMS) desde `com.nanoai/share`.
 *
 * CÓMO FUNCIONA: Verifica exclusión mutua con la automatización activa, normaliza
 * teléfonos/identificadores, resuelve contactos ambiguos con [ExactPhoneContactResolver]
 * y despacha el intent o backend nativo correspondiente por paquete destino.
 *
 * POR QUÉ EXISTE: Separa el enrutamiento multiproveedor de chats fuera de
 * [ShareChannelHandler] para mantener responsabilidades claras y archivos `< 200` líneas.
 */
internal object ShareChatRouter {

    /** Abre una app de mensajería o un chat específico con texto opcional. */
    fun openChat(activity: Activity, call: MethodCall, result: MethodChannel.Result) {
        if (AgentAccessibilityBridge.isAutoSendArmed || WhatsAppReturnController.isReturning) {
            result.error("automation_busy", "Otra tarea de WhatsApp sigue en curso.", null)
            return
        }

        val args = call.arguments as? Map<*, *>
        val contact = args?.get("contact") as? String
        val text = args?.get("text") as? String ?: ""
        val requestedPkg = ((args?.get("package") ?: args?.get("packageName")) as? String)
            ?.takeIf { it.isNotBlank() } ?: "com.whatsapp"
        val autoSend = WhatsAppAutoSendPolicy.isRequested(args)
        val expectedAlias = (args?.get("expectedAlias") as? String)?.takeIf { it.isNotBlank() }

        if (contact.isNullOrBlank()) {
            launchAppWithoutContact(activity, requestedPkg, result)
            return
        }

        try {
            val cleanContact = contact
                .replace("@s.whatsapp.net", "")
                .replace("@g.us", "")
                .replace(Regex("[()\"'\\[\\]]"), "")
                .trim()
            var digits = cleanContact.filter { it.isDigit() }
            if (digits.length < 7) {
                val resolved = ExactPhoneContactResolver.resolve(activity, cleanContact)
                if (!resolved.isNullOrBlank()) digits = resolved
            }

            when {
                requestedPkg.contains("telegram") ->
                    openTelegram(activity, requestedPkg, cleanContact, digits, text, result)
                requestedPkg.contains("orca") ||
                    requestedPkg.contains("messenger") ||
                    requestedPkg.contains("facebook") ->
                    openExternalView(activity, requestedPkg, Uri.parse("https://m.me/$cleanContact"), result)
                requestedPkg.contains("instagram") -> {
                    val cleanUser = cleanContact.removePrefix("@").trim()
                    val uri = if (cleanUser.isNotBlank()) {
                        Uri.parse("https://instagram.com/_u/$cleanUser")
                    } else {
                        Uri.parse("instagram://direct")
                    }
                    openExternalView(activity, requestedPkg, uri, result)
                }
                requestedPkg.contains("messaging") || requestedPkg.contains("mms") -> {
                    val intent = Intent(Intent.ACTION_SENDTO, Uri.parse("smsto:$digits")).apply {
                        putExtra("sms_body", text)
                        addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                    }
                    activity.startActivity(intent)
                    result.success(true)
                }
                else -> {
                    val opened = WhatsAppTextSendBackend(activity).openChat(
                        contact,
                        text,
                        requestedPkg,
                        autoSend,
                        expectedAliasOverride = expectedAlias,
                    )
                    if (opened.ok) result.success(true)
                    else result.error(opened.code, opened.message, null)
                }
            }
        } catch (e: Exception) {
            AgentAccessibilityBridge.disarmAutoSend()
            result.error("open_chat_failed", "No se pudo abrir el chat: ${e.message}", null)
        }
    }

    private fun launchAppWithoutContact(
        activity: Activity,
        requestedPkg: String,
        result: MethodChannel.Result,
    ) {
        val pm = activity.packageManager
        val launchIntent = pm.getLaunchIntentForPackage(requestedPkg) ?: when {
            requestedPkg.contains("telegram") ->
                pm.getLaunchIntentForPackage("org.telegram.messenger")
                    ?: pm.getLaunchIntentForPackage("com.telegram.messenger")
            requestedPkg.contains("messenger") || requestedPkg.contains("orca") ->
                pm.getLaunchIntentForPackage("com.facebook.orca")
                    ?: pm.getLaunchIntentForPackage("com.facebook.mlite")
            else ->
                pm.getLaunchIntentForPackage("com.whatsapp")
                    ?: pm.getLaunchIntentForPackage("com.whatsapp.w4b")
        }
        if (launchIntent != null) {
            launchIntent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            activity.startActivity(launchIntent)
            result.success(true)
        } else {
            result.error(
                "package_not_found",
                "No se encontró la aplicación ($requestedPkg) instalada",
                null,
            )
        }
    }

    private fun openTelegram(
        activity: Activity,
        requestedPkg: String,
        cleanContact: String,
        digits: String,
        text: String,
        result: MethodChannel.Result,
    ) {
        val uri = if (digits.length >= 7) {
            Uri.parse("tg://msg?to=$digits&text=${Uri.encode(text)}")
        } else {
            val username = cleanContact.removePrefix("@").trim()
            Uri.parse("https://t.me/$username?text=${Uri.encode(text)}")
        }
        val intent = Intent(Intent.ACTION_VIEW, uri).apply {
            setPackage(requestedPkg)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            activity.startActivity(intent)
        } catch (_: ActivityNotFoundException) {
            val alternate = if (requestedPkg == "org.telegram.messenger") {
                "com.telegram.messenger"
            } else {
                "org.telegram.messenger"
            }
            try {
                intent.setPackage(alternate)
                activity.startActivity(intent)
            } catch (_: ActivityNotFoundException) {
                intent.setPackage(null)
                activity.startActivity(intent)
            }
        }
        result.success(true)
    }

    private fun openExternalView(
        activity: Activity,
        requestedPkg: String,
        uri: Uri,
        result: MethodChannel.Result,
    ) {
        val intent = Intent(Intent.ACTION_VIEW, uri).apply {
            setPackage(requestedPkg)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        try {
            activity.startActivity(intent)
        } catch (_: ActivityNotFoundException) {
            intent.setPackage(null)
            activity.startActivity(intent)
        }
        result.success(true)
    }
}

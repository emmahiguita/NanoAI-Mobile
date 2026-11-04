package dev.nanoai.mobile.services.whatsapp

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.util.Log
import dev.nanoai.mobile.services.AgentAccessibilityBridge

/** Abre el archivo en el paquete seleccionado, sin cambiar de cuenta. */
internal class WhatsAppShareLauncher(private val context: Context) {
    /** Si falla la apertura, desarma el intento antes de devolver el error. */
    fun launch(intent: Intent, packageName: String): Boolean {
        return try {
            val targeted = Intent(intent).setPackage(packageName)
            val strategy = WindowStrategySelector.resolveBest(context)
            strategy.applyToIntent(targeted, context)
            context.startActivity(targeted, strategy.launchOptions(context))
            true
        } catch (error: ActivityNotFoundException) {
            Log.e("nanoagent_share", "No se pudo abrir la cuenta de WhatsApp solicitada", error)
            AgentAccessibilityBridge.disarmAutoSend("No se pudo abrir la cuenta solicitada.")
            false
        }
    }
}

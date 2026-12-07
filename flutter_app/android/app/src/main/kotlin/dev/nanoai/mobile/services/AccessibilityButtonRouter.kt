package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityButtonController
import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.util.Log
import dev.nanoai.mobile.MainActivity

/**
 * Gestiona el registro, desregistro y enrutamiento del botón de accesibilidad del sistema (API 26+).
 *
 * Responsabilidad única (SRP): abrir el asistente in-app cuando Nano está en primer plano
 * o sin permiso de overlay, y expandir [NanoFloatingService] cuando está sobre otra app.
 */
internal class AccessibilityButtonRouter(
    private val service: AccessibilityService,
) {
    private var callback: AccessibilityButtonController.AccessibilityButtonCallback? = null

    /** Registra el callback limpiando cualquier instancia previa para evitar duplicados tras rebind. */
    fun register() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        try {
            unregister()
            val nextCallback = object : AccessibilityButtonController.AccessibilityButtonCallback() {
                override fun onClicked(controller: AccessibilityButtonController) {
                    Log.i(TAG, "Botón de accesibilidad presionado — dirigiendo a Nano Everywhere")
                    handleButtonClick()
                }
            }
            callback = nextCallback
            service.accessibilityButtonController.registerAccessibilityButtonCallback(nextCallback)
        } catch (e: Exception) {
            Log.w(TAG, "AccessibilityButtonCallback error: ${e.message}")
        }
    }

    /** Libera el callback registrado si sigue activo. */
    fun unregister() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val active = callback ?: return
        try {
            service.accessibilityButtonController.unregisterAccessibilityButtonCallback(active)
        } catch (error: Exception) {
            Log.w(TAG, "No se pudo liberar AccessibilityButtonCallback: ${error.message}")
        } finally {
            callback = null
        }
    }

    private fun handleButtonClick() {
        if (!MainActivity.isForeground && Settings.canDrawOverlays(service)) {
            val overlayIntent = Intent(service, NanoFloatingService::class.java).apply {
                action = "expand"
                putExtra("action", "expand")
            }
            service.startService(overlayIntent)
            return
        }
        val intent = Intent(service, MainActivity::class.java).apply {
            action = Intent.ACTION_VIEW
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_REORDER_TO_FRONT,
            )
            putExtra("action", "open_assistant")
            dev.nanoai.mobile.NanoInternalIntentGuard.stamp(service, this)
        }
        service.startActivity(intent)
    }

    companion object {
        private const val TAG = "nanoagent"
    }
}

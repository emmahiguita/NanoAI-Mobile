package dev.nanoai.mobile.channels

import android.content.Intent
import android.os.Handler
import androidx.core.content.FileProvider
import dev.nanoai.mobile.services.AccessibilityEventListener
import dev.nanoai.mobile.services.AccessibilityScreenSettle
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.atomic.AtomicBoolean

/**
 * QUÉ HACE: atiende eventos de ventana (`waitForWindowEvent`, `getLastWindowEvent`)
 * y la apertura de Google Lens (`openGoogleLens`).
 * CÓMO FUNCIONA: registra un listener temporal en [AgentAccessibilityBridge] con un
 * temporizador; el primero que gane (evento o timeout) responde y desregistra.
 * POR QUÉ EXISTE: permite esperar cambios reales de pantalla en vez de `sleep` fijos
 * (menos latencia y sin task-timeout). Separado del enrutador por SRP.
 */
internal object AgentWindowRequests {

    // TYPE_WINDOW_STATE_CHANGED (32) y TYPE_WINDOW_CONTENT_CHANGED (2048).
    private val DEFAULT_EVENT_TYPES = setOf(32, 2048)

    /** Devuelve `true` si [call] pertenece a este grupo de métodos. */
    fun handle(call: MethodCall, result: MethodChannel.Result, main: Handler): Boolean {
        when (call.method) {
            "waitForWindowEvent" -> waitForWindowEvent(call, result, main)
            "waitForScreenSettle" -> waitForScreenSettle(call, result, main)
            "scrollToText" -> scrollToText(call, result, main)
            "getLastWindowEvent" -> result.success(lastEventMap())
            "openGoogleLens" -> openGoogleLens(call, result)
            else -> return false
        }
        return true
    }

    /**
     * Espera un evento del paquete esperado (o cualquiera) hasta `timeoutMs` (100..5000).
     * `AtomicBoolean` garantiza una sola respuesta a Flutter (responder dos veces lanza error).
     */
    private fun waitForWindowEvent(call: MethodCall, result: MethodChannel.Result, main: Handler) {
        val expected = call.argument<String>("expectedPackage")
        val types = call.argument<List<Number>>("eventTypes")?.map { it.toInt() }?.toSet()
            ?: DEFAULT_EVENT_TYPES
        val timeoutMs = (call.argument<Number>("timeoutMs")?.toLong() ?: 2000L).coerceIn(100L, 5000L)
        val completed = AtomicBoolean(false)
        lateinit var listener: AccessibilityEventListener

        // Rama timeout: nadie llegó a tiempo; se limpia el listener para no dejarlo colgado.
        val timeout = Runnable {
            if (completed.compareAndSet(false, true)) {
                AgentAccessibilityBridge.removeListener(listener)
                result.success(
                    mapOf("detected" to false, "timeout" to true, "packageName" to "", "eventType" to 0),
                )
            }
        }

        // Rama evento: filtra por paquete y tipo; cancela el timeout y responde en el main.
        listener = AccessibilityEventListener { event ->
            val pkgOk = expected.isNullOrBlank() || event.packageName.equals(expected, ignoreCase = true)
            if (pkgOk && types.contains(event.eventType) && completed.compareAndSet(false, true)) {
                main.removeCallbacks(timeout)
                // La lista del bridge es CopyOnWrite: quitarse dentro del callback es seguro.
                AgentAccessibilityBridge.removeListener(listener)
                main.post {
                    result.success(
                        mapOf(
                            "detected" to true,
                            "timeout" to false,
                            "packageName" to event.packageName,
                            "className" to event.className,
                            "eventType" to event.eventType,
                            "timestamp" to event.timestamp,
                        ),
                    )
                }
            }
        }
        AgentAccessibilityBridge.addListener(listener)
        main.postDelayed(timeout, timeoutMs)
    }

    /** Espera silencio real de eventos de accesibilidad para estabilizar la pantalla. */
    private fun waitForScreenSettle(call: MethodCall, result: MethodChannel.Result, main: Handler) {
        val quietMs = call.argument<Number>("quietMs")?.toLong() ?: 260L
        val timeoutMs = call.argument<Number>("timeoutMs")?.toLong() ?: 2200L
        AccessibilityScreenSettle.waitForSettle(main, quietMs, timeoutMs) { payload ->
            result.success(payload)
        }
    }

    /** Busca [query] desplazando el contenedor scrollable activo hasta [maxSwipes] veces. */
    private fun scrollToText(call: MethodCall, result: MethodChannel.Result, main: Handler) {
        val query = call.argument<String>("query")
        if (query.isNullOrBlank()) {
            result.error("BAD_ARG", "query requerido", null)
            return
        }
        val service = AgentAccessibilityBridge.service
        if (service == null) {
            result.error("SERVICE_OFF", "AgentAccessibilityService no conectado", null)
            return
        }
        val direction = call.argument<String>("direction") ?: "down"
        val maxSwipes = call.argument<Number>("maxSwipes")?.toInt() ?: 5
        AccessibilityScreenSettle.scrollToText(service, main, query, direction, maxSwipes) { payload ->
            result.success(payload)
        }
    }

    /** Último evento de ventana observado, o `null` si aún no hubo ninguno. */
    private fun lastEventMap(): Map<String, Any?>? {
        val last = AgentAccessibilityBridge.lastEvent ?: return null
        return mapOf(
            "packageName" to last.packageName,
            "className" to last.className,
            "eventType" to last.eventType,
            "timestamp" to last.timestamp,
        )
    }

    /** Comparte una imagen local con Google Lens mediante FileProvider (permiso temporal de lectura). */
    private fun openGoogleLens(call: MethodCall, result: MethodChannel.Result) {
        val filePath = call.argument<String>("filePath")
        if (filePath.isNullOrBlank()) {
            result.error("ARG", "filePath requerido", null)
            return
        }
        try {
            val file = File(filePath)
            val service = AgentAccessibilityBridge.service
            if (service == null || !file.exists()) {
                result.error("ERR", "Servicio no activo o archivo inaccesible", null)
                return
            }
            val uri = FileProvider.getUriForFile(service, "dev.nanoai.mobile.fileprovider", file)
            val intent = Intent(Intent.ACTION_VIEW).apply {
                setDataAndType(uri, "image/*")
                setPackage("com.google.ar.lens")
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            service.startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("LENS_ERR", e.message ?: "Google Lens no disponible", null)
        }
    }
}

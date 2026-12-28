package dev.nanoai.mobile.channels

import android.os.Handler
import android.os.Looper
import dev.nanoai.mobile.services.AgentAccessibilityBridge
import dev.nanoai.mobile.services.NanoAtomicSnapshotter
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Handler del canal `com.nanoai/agent`: agente de UI sobre AccessibilityService.
 *
 * QUÉ HACE: recibe cada llamada de Flutter y la enruta al grupo responsable.
 * CÓMO FUNCIONA: atiende aquí estado y lectura de pantalla; delega gestos en
 * [AgentGestureRequests], visión/OCR/QR en [AgentVisualRequests] y eventos de ventana
 * + Google Lens en [AgentWindowRequests]. La ejecución segura en el hilo del servicio
 * vive en [AgentServiceDispatcher].
 * POR QUÉ EXISTE: el archivo anterior (515 líneas) mezclaba todo; ahora cada pieza
 * tiene una sola responsabilidad (SOLID/SRP) y se puede mantener por separado.
 *
 * Contrato de métodos (v1, sin cambios para Dart):
 * - `getStatus` → {connected, root}
 * - `dumpScreen` → List<Map> árbol a11y de la ventana activa
 * - `dumpSnapshot` → {package, nodes:[{…, depth}]} para el Selector Engine
 * - `dumpAtomicSnapshot` → jerarquía + PNG + metadatos de tiempo
 * - gestos: findText, tapOnText, tapAt, clickTarget, longPressAt, swipe, inputText,
 *   submitFocusedInput, globalAction, launchPackage
 * - visuales: ocrRegion, scanQr, visionLabel, visionRegion
 * - ventana: waitForWindowEvent, getLastWindowEvent, openGoogleLens
 */
class AgentChannelHandler : MethodChannel.MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.nanoai/agent"

        /** Capacidades que declara el agente en el handshake de runtime. */
        val CAPABILITIES = listOf(
            "agent",           // agente de UI instalado (service declarado)
            "dump-screen",     // dumpScreen / findText
            "snapshot",        // dumpSnapshot {package, nodes+depth}
            "atomic-snapshot", // hierarchy + screenshot del mismo estado temporal
            "gestures",        // tapAt / longPressAt / swipe
            "target-click",    // clickTarget ACTION_CLICK + verified fallback
            "text-input",      // inputText
            "ime-submit",      // submitFocusedInput sobre editable enfocado
            "global",          // globalAction back/home/recents
            "launch",          // launchPackage
            "ocr",             // ocrRegion (ML Kit fallback de percepción)
            "event-wait",         // waitForWindowEvent (espera reactiva por eventos)
            "screen-settle",      // waitForScreenSettle / scrollToText
            "universal-gestures", // scrollNode / pinchZoom / setSliderProgress / WebView tap
            "flow-scan",          // startFlowScan / stopFlowScan (grabación QA determinista)
        )
    }

    // Handler del hilo principal: único hilo donde los AccessibilityNodeInfo son válidos.
    private val mainHandler = Handler(Looper.getMainLooper())
    private val dispatcher = AgentServiceDispatcher(mainHandler)

    /** Enrutador: primero métodos propios, luego cada grupo especializado. */
    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (handleScreenRead(call, result)) return
        if (AgentGestureRequests.handle(call, result, dispatcher)) return
        if (AgentVisualRequests.handle(call, result, mainHandler)) return
        if (AgentWindowRequests.handle(call, result, mainHandler)) return
        if (AgentScanRequests.handle(call, result, mainHandler)) return
        result.notImplemented()
    }

    /** Estado del servicio y lectura del árbol de accesibilidad. */
    private fun handleScreenRead(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            // Si el servicio está apagado responde sin error para que Dart muestre el aviso.
            "getStatus" -> {
                if (AgentAccessibilityBridge.service == null) {
                    result.success(mapOf("connected" to false, "root" to ""))
                } else {
                    dispatcher.run(result) { it.status() }
                }
            }
            "dumpScreen" -> dispatcher.run(result) { it.dumpScreen() }
            "dumpSnapshot" -> dispatcher.run(result) { it.dumpSnapshot() }
            // Captura jerarquía y PNG del mismo instante (evita mezclar dos pantallas).
            "dumpAtomicSnapshot" -> {
                val includeScreenshot = call.argument<Boolean>("includeScreenshot") ?: true
                val service = AgentAccessibilityBridge.service
                if (service == null) {
                    result.error("SERVICE_OFF", "AgentAccessibilityService no conectado", null)
                    return true
                }
                mainHandler.post {
                    NanoAtomicSnapshotter.capture(service, includeScreenshot) { snapshot ->
                        mainHandler.post { result.success(snapshot) }
                    }
                }
            }
            else -> return false
        }
        return true
    }
}

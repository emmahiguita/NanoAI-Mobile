package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.content.Intent
import android.graphics.Bitmap
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.accessibility.AccessibilityEvent
import dev.nanoai.mobile.MainActivity
import dev.nanoai.mobile.RuntimeHeartbeat
import dev.nanoai.mobile.services.whatsapp.WhatsAppAutoSendController
import java.io.File

/**
 * Agente de UI para NanoAI Local — [AccessibilityService].
 *
 * Expone al agente LLM y a Dart el control de UI del dispositivo delegando cada
 * responsabilidad en colaboradores especializados:
 * - [AccessibilityTreeDumper]: lectura y snapshot del árbol de accesibilidad.
 * - [AccessibilityActionExecutor]: gestos, clicks verificados, IME enter y paquetes.
 * - [AccessibilityScreenshotHelper]: captura de pantalla en API 30+.
 */
class AgentAccessibilityService : AccessibilityService() {

    companion object {
        private const val TAG = "nanoagent"
    }

    internal val mainThreadHandler = Handler(Looper.getMainLooper())

    override fun onServiceConnected() {
        super.onServiceConnected()
        // No reasignar serviceInfo aquí: provocaría un rebind en bucle y dejaría null el bridge.
        AgentAccessibilityBridge.onConnected(this)
        NanoAtomicSnapshotter.start()
        Log.i(TAG, "AgentAccessibilityService conectado")

        // Resurrección tras cached-kill de ColorOS con ventana anti-loop.
        val nanoDir = File(filesDir, "nano")
        if (RuntimeHeartbeat.wasKilledByOs(nanoDir) && RuntimeHeartbeat.beginResurrect(nanoDir)) {
            Log.i(TAG, "U-10: kill del OS detectado — relanzando MainActivity")
            startActivity(
                Intent(this, MainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        }
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {
        if (event == null) return
        val pkg = event.packageName?.toString() ?: ""
        val cls = event.className?.toString() ?: ""
        AgentAccessibilityBridge.notifyEvent(event.eventType, pkg, cls, event.eventTime)
        FlowScanStepBuffer.onAccessibilityEvent(event)
    }

    override fun onInterrupt() = Unit

    override fun onUnbind(intent: Intent?): Boolean {
        Log.i(TAG, "onUnbind — service se desvincula, bridge null temporal")
        FlowScanStepBuffer.abort()
        FlowScanOverlayHud.dismiss()
        AgentAccessibilityBridge.onDisconnected(this)
        return super.onUnbind(intent)
    }

    override fun onDestroy() {
        FlowScanStepBuffer.abort()
        FlowScanOverlayHud.dismiss()
        AgentAccessibilityBridge.onDisconnected(this)
        NanoAtomicSnapshotter.shutdown()
        super.onDestroy()
    }

    /** Dump plano de la ventana activa en formato compatible con JSON. */
    fun dumpScreen(): List<Map<String, Any?>> = AccessibilityTreeDumper.dumpScreen(this)

    /** Snapshot enriquecido de ventanas visibles, paquete activo y jerarquía de nodos. */
    fun dumpSnapshot(): Map<String, Any?> = AccessibilityTreeDumper.dumpSnapshot(this)

    /** Encuentra nodos cuyo texto o descripción contenga [query] (case-insensitive). */
    fun findText(query: String, maxResults: Int = 10): List<Map<String, Any?>> =
        AccessibilityNodeFinder.findText(this, query, maxResults)

    /** Tap sobre el centro real del primer nodo clickable coincidente con [text]. */
    fun tapOnText(text: String): Boolean = AccessibilityActionExecutor.tapOnText(this, text)

    /** Tap en coordenadas absolutas de pantalla. */
    fun tapAt(x: Int, y: Int): Boolean = AccessibilityActionExecutor.gestureTap(this, x, y)

    /** Click ligado al target reidentificado por paquete, id, clase, texto y bounds. */
    fun clickTarget(
        packageName: String,
        resourceId: String,
        className: String,
        text: String,
        description: String,
        targetBounds: IntArray,
    ): Map<String, Any?> = AccessibilityTargetActions.clickTarget(
        this, packageName, resourceId, className, text, description, targetBounds,
    )

    /** Pulsación prolongada en `(x, y)` durante al menos 400 ms. */
    fun longPressAt(x: Int, y: Int, durationMs: Int = 600): Boolean =
        AccessibilityActionExecutor.gestureTap(this, x, y, durationMs.coerceAtLeast(400))

    /** Deslizamiento lineal entre `(x1, y1)` y `(x2, y2)`. */
    fun swipe(x1: Int, y1: Int, x2: Int, y2: Int, durationMs: Int = 300): Boolean =
        AccessibilityActionExecutor.swipe(this, x1, y1, x2, y2, durationMs)

    /** Scroll semántico en el mayor contenedor scrollable con fallback a swipe. */
    fun scrollNode(direction: String): Boolean =
        AccessibilityUniversalGestures.scrollNode(this, direction)

    /** Gesto de pellizco (zoom in/out) centrado en `(cx, cy)`. */
    fun pinchZoom(cx: Int, cy: Int, zoomIn: Boolean, spanPx: Int = 220, durationMs: Int = 320): Boolean =
        AccessibilityUniversalGestures.pinchZoom(this, cx, cy, zoomIn, spanPx, durationMs)

    /** Ajusta el primer slider visible (`ACTION_SET_PROGRESS`, API 24+). */
    fun setSliderProgress(progress: Float): Boolean =
        AccessibilityUniversalGestures.setSliderProgress(this, progress)

    /** Escribe texto únicamente si el nodo objetivo sigue enfocado y conserva sus bounds. */
    fun inputText(text: String, targetResourceId: String, targetBounds: IntArray): Boolean =
        NanoAccessibilityInput.write(this, text, targetResourceId, targetBounds)

    /** Envía la acción Enter declarada por el IME sobre el único campo editable enfocado. */
    fun submitFocusedInput(expectedPackageName: String): Map<String, Any?> =
        AccessibilityTargetActions.submitFocusedInput(this, expectedPackageName)

    /** Ejecuta una acción global del sistema (`back`, `home`, `recents`, etc.). */
    fun globalAction(action: String): Boolean = AccessibilityActionExecutor.globalAction(this, action)

    /** Lanza una aplicación instalada por su `packageName` (opcionalmente limpiando su pila). */
    fun launchPackage(packageName: String, clearTask: Boolean = false): Boolean =
        AccessibilityActionExecutor.launchPackage(this, packageName, clearTask)

    /** Captura pantalla detallada reportando el [Bitmap] y el código de error nativo. */
    fun takeScreenshotDetailed(callback: (Bitmap?, Int) -> Unit) =
        AccessibilityScreenshotHelper.takeScreenshotDetailed(this, callback)

    /** Captura pantalla simple (API 30+), devolviendo `null` si falla o no está soportada. */
    fun takeScreenshot(callback: (Bitmap?) -> Unit) =
        takeScreenshotDetailed { bitmap, _ -> callback(bitmap) }

    /** Estado ligero del servicio para el handshake sin tocar `rootInActiveWindow`. */
    fun status(): Map<String, Any> = mapOf(
        "connected" to true,
        "canRetrieveWindowContent" to true,
    )

    /** Delega el auto-envío de WhatsApp y retorno opcional a Nano en [WhatsAppAutoSendController]. */
    fun performAutoSendAndReturn(
        targetPkg: String? = null,
        targetContact: String? = null,
        expectedAlias: String? = null,
        expectedText: String? = null,
        documentName: String? = null,
        returnToNano: Boolean = true,
    ): Boolean = WhatsAppAutoSendController.performAutoSendAndReturn(
        this, targetPkg, targetContact, expectedAlias, expectedText, documentName, returnToNano,
    )
}

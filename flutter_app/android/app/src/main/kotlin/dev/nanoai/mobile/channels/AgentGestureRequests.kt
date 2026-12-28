package dev.nanoai.mobile.channels

import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * QUÉ HACE: atiende los métodos de lectura de UI y gestos del canal `com.nanoai/agent`
 * (findText, tapOnText, tapAt, clickTarget, longPressAt, swipe, inputText,
 * submitFocusedInput, globalAction, launchPackage).
 * CÓMO FUNCIONA: valida argumentos y delega la acción en [AgentServiceDispatcher],
 * que la ejecuta en el hilo del AccessibilityService.
 * POR QUÉ EXISTE: separa validación de argumentos de gestos del enrutador principal (SRP).
 */
internal object AgentGestureRequests {

    /** Devuelve `true` si [call] era un método de gestos (respondido o rechazado). */
    fun handle(call: MethodCall, result: MethodChannel.Result, d: AgentServiceDispatcher): Boolean {
        when (call.method) {
            // Busca nodos cuyo texto contenga `query`; limita la respuesta a `maxResults`.
            "findText" -> {
                val query = call.argument<String>("query")
                if (query.isNullOrBlank()) return badArg(result, "query requerido")
                val max = intArg(call, "maxResults") ?: 10
                d.run(result) { it.findText(query, max) }
            }
            // Toca el primer nodo visible cuyo texto coincide.
            "tapOnText" -> {
                val text = call.argument<String>("text")
                if (text.isNullOrBlank()) return badArg(result, "text requerido")
                d.run(result) { it.tapOnText(text) }
            }
            // Toque por coordenadas absolutas de pantalla.
            "tapAt" -> {
                val x = intArg(call, "x")
                val y = intArg(call, "y")
                if (x == null || y == null) return badArg(result, "x e y requeridos")
                d.run(result) { it.tapAt(x, y) }
            }
            // Clic por identidad del nodo (ACTION_CLICK) con respaldo verificado.
            "clickTarget" -> {
                val pkg = call.argument<String>("packageName") ?: ""
                val bounds = boundsArg(call, "bounds")
                if (pkg.isBlank() || bounds == null) return badArg(result, "packageName y bounds requeridos")
                d.run(result) {
                    it.clickTarget(
                        pkg,
                        call.argument<String>("resourceId") ?: "",
                        call.argument<String>("className") ?: "",
                        call.argument<String>("text") ?: "",
                        call.argument<String>("description") ?: "",
                        bounds,
                    )
                }
            }
            // Pulsación larga; 600 ms por defecto (umbral típico de menú contextual).
            "longPressAt" -> {
                val x = intArg(call, "x")
                val y = intArg(call, "y")
                if (x == null || y == null) return badArg(result, "x e y requeridos")
                val duration = intArg(call, "durationMs") ?: 600
                d.run(result) { it.longPressAt(x, y, duration) }
            }
            // Deslizamiento entre dos puntos; 300 ms por defecto.
            "swipe" -> {
                val x1 = intArg(call, "x1")
                val y1 = intArg(call, "y1")
                val x2 = intArg(call, "x2")
                val y2 = intArg(call, "y2")
                if (x1 == null || y1 == null || x2 == null || y2 == null) {
                    return badArg(result, "x1,y1,x2,y2 requeridos")
                }
                val duration = intArg(call, "durationMs") ?: 300
                d.run(result) { it.swipe(x1, y1, x2, y2, duration) }
            }
            // Scroll semántico nativo con fallback a swipe proporcional.
            "scrollNode" -> {
                val dir = call.argument<String>("direction") ?: "down"
                d.run(result) { it.scrollNode(dir) }
            }
            // Zoom multi-trazo (pinch) centrado en `(cx, cy)`.
            "pinchZoom" -> {
                val cx = intArg(call, "cx") ?: return badArg(result, "cx requerido")
                val cy = intArg(call, "cy") ?: return badArg(result, "cy requerido")
                val zoomIn = call.argument<Boolean>("zoomIn") ?: true
                val spanPx = intArg(call, "spanPx") ?: 220
                val duration = intArg(call, "durationMs") ?: 320
                d.run(result) { it.pinchZoom(cx, cy, zoomIn, spanPx, duration) }
            }
            // Ajusta el primer slider/seekbar visible (API 24+).
            "setSliderProgress" -> {
                val value = call.argument<Number>("progress")?.toFloat()
                    ?: return badArg(result, "progress requerido")
                d.run(result) { it.setSliderProgress(value) }
            }
            // Escribe en el editor identificado por id + bounds (o [0,0,0,0] = cursor activo).
            "inputText" -> {
                val text = call.argument<String>("text") ?: return badArg(result, "text requerido")
                val bounds = boundsArg(call, "targetBounds")
                    ?: return badArg(result, "targetBounds [left,top,right,bottom] requerido")
                val id = call.argument<String>("targetResourceId") ?: ""
                d.run(result) { it.inputText(text, id, bounds) }
            }
            // Acción IME (Enviar/Ir) sobre el editor enfocado del paquete esperado.
            "submitFocusedInput" -> {
                val pkg = call.argument<String>("expectedPackageName") ?: ""
                d.run(result) { it.submitFocusedInput(pkg) }
            }
            // back | home | recents | notifications | quick_settings.
            "globalAction" -> {
                val action = call.argument<String>("action")
                if (action.isNullOrBlank()) return badArg(result, "action requerido")
                d.run(result) { it.globalAction(action) }
            }
            // Abre una app por packageName desde el servicio (`clearTask` reinicia desde raíz).
            "launchPackage" -> {
                val pkg = call.argument<String>("packageName")
                if (pkg.isNullOrBlank()) return badArg(result, "packageName requerido")
                val clearTask = call.argument<Boolean>("clearTask") ?: false
                d.run(result) { it.launchPackage(pkg, clearTask) }
            }
            else -> return false
        }
        return true
    }

    /** Lee un número opcional de los argumentos y lo convierte a Int. */
    private fun intArg(call: MethodCall, key: String): Int? = call.argument<Number>(key)?.toInt()

    /** Lee `[left, top, right, bottom]`; `null` si falta o no son cuatro números. */
    private fun boundsArg(call: MethodCall, key: String): IntArray? {
        val raw = call.argument<List<*>>(key) ?: return null
        val ints = raw.map { (it as? Number)?.toInt() }
        if (ints.size != 4 || ints.any { it == null }) return null
        return ints.filterNotNull().toIntArray()
    }

    /** Responde BAD_ARG y marca el método como atendido. */
    private fun badArg(result: MethodChannel.Result, message: String): Boolean {
        result.error("BAD_ARG", message, null)
        return true
    }
}

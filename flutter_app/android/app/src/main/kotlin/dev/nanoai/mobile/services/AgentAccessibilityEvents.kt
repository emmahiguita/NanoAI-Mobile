package dev.nanoai.mobile.services

/**
 * Snapshot inmutable de un evento de ventana o cambio de UI emitido por [AgentAccessibilityService].
 *
 * Se utiliza para notificar de forma reactiva a observadores Dart/Kotlin sin recurrir
 * a polling ciego sobre el árbol de accesibilidad.
 */
data class WindowEventSnapshot(
    val eventType: Int,
    val packageName: String,
    val className: String,
    val timestamp: Long,
)

/**
 * Contrato de escucha reactiva para eventos de accesibilidad reenviados por [AgentAccessibilityBridge].
 */
fun interface AccessibilityEventListener {
    fun onEvent(event: WindowEventSnapshot)
}

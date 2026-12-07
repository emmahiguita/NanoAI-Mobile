package dev.nanoai.mobile.services

import android.graphics.Rect
import android.os.Build
import android.view.accessibility.AccessibilityEvent
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo

/**
 * QUÉ HACE: Traduce un [AccessibilityEvent] y su [AccessibilityNodeInfo] a un mapa normalizado de paso QA.
 * CÓMO FUNCIONA: Filtra paquetes propios, teclados IME y paquetes bancarios/claves; redacta secretos mediante
 *                [AccessibilitySecurityGuard] sin retener referencias al árbol nativo.
 * POR QUÉ EXISTE: Separa la extracción/privacidad de nodos Android del buffer de sesión (SRP, < 200 líneas).
 */
internal object FlowScanEventMapper {
    private const val NANO_PKG = "dev.nanoai.mobile"

    data class ExtractedStep(
        val action: String,
        val targetKey: String,
        val payload: MutableMap<String, Any?>,
    )

    /** Devuelve `true` si el paquete debe ignorarse durante el escaneo QA. */
    fun shouldIgnorePackage(pkg: String): Boolean {
        if (pkg.isBlank() || pkg == NANO_PKG) return true
        if (AccessibilitySecurityGuard.isExcludedPackage(pkg)) return true
        val lower = pkg.lowercase()
        return lower.contains("inputmethod") || lower.contains(".keyboard") || lower.endsWith(".latin")
    }

    /** Verifica si el nodo pertenece a una ventana de teclado IME y recicla la ventana consultada. */
    fun isImeWindow(node: AccessibilityNodeInfo): Boolean {
        val win = node.window ?: return false
        return try {
            win.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD
        } finally {
            runCatching { win.recycle() }
        }
    }

    /** Valida, extrae y recicla de forma segura cualquier [AccessibilityEvent] soportado por el escáner. */
    fun extractFromEvent(event: AccessibilityEvent): ExtractedStep? {
        val type = event.eventType
        val pkg = event.packageName?.toString().orEmpty()
        if (shouldIgnorePackage(pkg)) return null
        if (type == AccessibilityEvent.TYPE_WINDOW_STATE_CHANGED) {
            return extractScreenChange(pkg, event)
        }
        val isFocusOrSelect = type == AccessibilityEvent.TYPE_VIEW_FOCUSED ||
            type == AccessibilityEvent.TYPE_VIEW_SELECTED
        if (!isFocusOrSelect &&
            type != AccessibilityEvent.TYPE_VIEW_CLICKED &&
            type != AccessibilityEvent.TYPE_VIEW_LONG_CLICKED &&
            type != AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED &&
            type != AccessibilityEvent.TYPE_VIEW_SCROLLED
        ) return null

        val source = event.source ?: return null
        return try {
            if (isImeWindow(source)) return null
            if (isFocusOrSelect && !source.isEditable && !source.isClickable) return null
            extract(type, pkg, event, source)
        } finally {
            @Suppress("DEPRECATION")
            runCatching { source.recycle() }
        }
    }

    /** Traduce una transición de ventana/actividad (`TYPE_WINDOW_STATE_CHANGED`) para apps híbridas. */
    fun extractScreenChange(pkg: String, event: AccessibilityEvent): ExtractedStep? {
        val cls = event.className?.toString().orEmpty()
        if (cls.isBlank() || cls.endsWith("FrameLayout") || cls.endsWith("LinearLayout")) return null
        val joined = event.text.orEmpty()
            .mapNotNull { it?.toString()?.trim() }
            .filter { it.isNotEmpty() }
            .take(2)
            .joinToString(" · ")
        val safeText = AccessibilitySecurityGuard.redactSensitiveText(joined)
        return ExtractedStep(
            action = "screen",
            targetKey = "$pkg|$cls",
            payload = mutableMapOf(
                "action" to "screen",
                "package" to pkg,
                "className" to cls,
                "text" to safeText,
                "timestampMs" to System.currentTimeMillis(),
            ),
        )
    }

    /** Construye el paso normalizado según el tipo de evento de accesibilidad. */
    fun extract(type: Int, pkg: String, event: AccessibilityEvent, node: AccessibilityNodeInfo): ExtractedStep {
        val b = Rect().also(node::getBoundsInScreen)
        val boundsList = listOf(b.left, b.top, b.right, b.bottom)
        val resId = node.viewIdResourceName.orEmpty()
        val cls = node.className?.toString().orEmpty()
        val targetKey = "$pkg|$resId|${b.left},${b.top},${b.right},${b.bottom}"
        val now = System.currentTimeMillis()

        if (type == AccessibilityEvent.TYPE_VIEW_SCROLLED) {
            val dy = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) event.scrollDeltaY else 1
            val dir = if (dy >= 0) "down" else "up"
            return ExtractedStep(
                action = "scroll",
                targetKey = targetKey,
                payload = mutableMapOf(
                    "action" to "scroll",
                    "package" to pkg,
                    "resourceId" to resId,
                    "className" to cls,
                    "direction" to dir,
                    "bounds" to boundsList,
                    "timestampMs" to now,
                ),
            )
        }

        val emptyEditor = NanoAccessibilityText.isEmptyEditor(node)
        val rawNodeText = node.text?.toString().orEmpty()
        val rawText = if (rawNodeText.isNotEmpty() || type != AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED) {
            rawNodeText
        } else {
            event.text.orEmpty().mapNotNull { it?.toString() }.joinToString("")
        }
        val safeText = AccessibilitySecurityGuard.sanitizeNodeText(
            rawText,
            node.isPassword,
            emptyEditor && rawText.isEmpty(),
        )
        val safeDesc = AccessibilitySecurityGuard.redactSensitiveText(
            node.contentDescription?.toString().orEmpty(),
        )
        val action = when (type) {
            AccessibilityEvent.TYPE_VIEW_TEXT_CHANGED -> "write"
            AccessibilityEvent.TYPE_VIEW_LONG_CLICKED -> "long_press"
            else -> "tap"
        }
        val requiresInput = action == "write" && node.isPassword

        return ExtractedStep(
            action = action,
            targetKey = targetKey,
            payload = mutableMapOf(
                "action" to action,
                "package" to pkg,
                "resourceId" to resId,
                "className" to cls,
                "text" to if (node.isPassword) "" else safeText,
                "description" to safeDesc,
                "bounds" to boundsList,
                "requiresInput" to requiresInput,
                "targetKey" to targetKey,
                "timestampMs" to now,
            ),
        )
    }
}

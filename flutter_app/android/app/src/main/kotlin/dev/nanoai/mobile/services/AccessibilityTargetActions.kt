package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.graphics.Rect
import android.os.Build
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo

/**
 * Ejecuta acciones verificadas sobre nodos concretos (`clickTarget` y `submitFocusedInput`).
 *
 * Responsabilidad única (SRP): reidentificar de forma estricta un nodo objetivo antes de
 * ejecutar `ACTION_CLICK` / `ACTION_IME_ENTER` para impedir acciones sobre pantallas cambiadas.
 */
internal object AccessibilityTargetActions {

    /**
     * Reidentifica un nodo por paquete/id/clase/texto/bounds y ejecuta `ACTION_CLICK`
     * (con fallback a gesto verificado en su centro).
     */
    fun clickTarget(
        service: AccessibilityService,
        packageName: String,
        resourceId: String,
        className: String,
        text: String,
        description: String,
        targetBounds: IntArray,
    ): Map<String, Any?> {
        if (targetBounds.size != 4) return mapOf("ok" to false, "code" to "BAD_BOUNDS")
        val matches = mutableListOf<AccessibilityNodeInfo>()
        val roots = service.windows.orEmpty().mapNotNull { it.root }.ifEmpty {
            listOfNotNull(service.rootInActiveWindow)
        }
        val expected = TargetIdentity(packageName, resourceId, className, text, description, targetBounds)
        for (root in roots) {
            val stack = ArrayDeque<AccessibilityNodeInfo>()
            stack.add(root)
            while (stack.isNotEmpty()) {
                val node = stack.removeLast()
                val bounds = Rect().also(node::getBoundsInScreen)
                val actual = TargetIdentity(
                    packageName = node.packageName?.toString().orEmpty(),
                    resourceId = node.viewIdResourceName.orEmpty(),
                    className = node.className?.toString().orEmpty(),
                    text = node.text?.toString().orEmpty(),
                    description = node.contentDescription?.toString().orEmpty(),
                    bounds = intArrayOf(bounds.left, bounds.top, bounds.right, bounds.bottom),
                )
                if (TargetMatchPolicy.matches(actual, expected)) {
                    matches.add(AccessibilityNodeInfo.obtain(node))
                }
                for (i in 0 until node.childCount) node.getChild(i)?.let(stack::add)
                if (node !== root) node.recycle()
            }
            root.recycle()
        }
        if (matches.size != 1) {
            matches.forEach(AccessibilityNodeInfo::recycle)
            return mapOf(
                "ok" to false,
                "code" to if (matches.isEmpty()) "TARGET_CHANGED" else "TARGET_AMBIGUOUS",
            )
        }
        val node = matches.single()
        if (!node.isVisibleToUser || !node.isEnabled || !node.isClickable) {
            node.recycle()
            return mapOf("ok" to false, "code" to "NOT_ACTIONABLE")
        }
        val bounds = Rect().also(node::getBoundsInScreen)
        // Dentro de WebView, ACTION_CLICK suele devolver true sin disparar el DOM;
        // forzamos un gesto táctil real sobre el centro visible.
        val inWebView = AccessibilityUniversalGestures.isInsideWebView(node)
        val nativeClicked = if (inWebView) false else node.performAction(AccessibilityNodeInfo.ACTION_CLICK)
        node.recycle()
        if (nativeClicked) return mapOf("ok" to true, "method" to "node")
        val gestured = AccessibilityActionExecutor.gestureTap(service, bounds.centerX(), bounds.centerY())
        return mapOf(
            "ok" to gestured,
            "method" to when {
                !gestured -> "none"
                inWebView -> "webViewGesture"
                else -> "verifiedGesture"
            },
            "code" to if (gestured) "OK" else "GESTURE_REJECTED",
        )
    }

    /** Ejecuta `ACTION_IME_ENTER` (API 30+) sobre el único campo editable y enfocado válido. */
    fun submitFocusedInput(
        service: AccessibilityService,
        expectedPackageName: String,
    ): Map<String, Any?> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) {
            return mapOf("ok" to false, "code" to "IME_ACTION_UNSUPPORTED")
        }
        val roots = service.windows.orEmpty()
            .filter { it.type == AccessibilityWindowInfo.TYPE_APPLICATION }
            .mapNotNull { it.root }
            .ifEmpty { listOfNotNull(service.rootInActiveWindow) }
        if (roots.isEmpty()) return mapOf("ok" to false, "code" to "NO_ACTIVE_WINDOW")

        val candidates = mutableListOf<AccessibilityNodeInfo>()
        for (root in roots) {
            val stack = ArrayDeque<AccessibilityNodeInfo>()
            stack.add(root)
            while (stack.isNotEmpty()) {
                val node = stack.removeLast()
                val packageMatches = expectedPackageName.isBlank() ||
                    node.packageName?.toString() == expectedPackageName
                if (packageMatches && node.isEditable && node.isFocused &&
                    node.isVisibleToUser && node.isEnabled
                ) {
                    candidates.add(AccessibilityNodeInfo.obtain(node))
                }
                for (i in 0 until node.childCount) node.getChild(i)?.let(stack::add)
                if (node !== root) node.recycle()
            }
            root.recycle()
        }
        if (candidates.size != 1) {
            candidates.forEach(AccessibilityNodeInfo::recycle)
            return mapOf(
                "ok" to false,
                "code" to if (candidates.isEmpty()) "NO_FOCUSED_EDITABLE" else "FOCUSED_EDITABLE_AMBIGUOUS",
            )
        }
        val node = candidates.single()
        val actualPackage = node.packageName?.toString().orEmpty()
        if (expectedPackageName.isNotBlank() && actualPackage != expectedPackageName) {
            node.recycle()
            return mapOf("ok" to false, "code" to "PACKAGE_CHANGED", "packageName" to actualPackage)
        }
        val accepted = node.performAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_IME_ENTER.id)
        node.recycle()
        return mapOf(
            "ok" to accepted,
            "code" to if (accepted) "OK" else "IME_ACTION_REJECTED",
            "packageName" to actualPackage,
        )
    }
}

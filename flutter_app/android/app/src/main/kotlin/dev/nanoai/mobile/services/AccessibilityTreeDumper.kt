package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.graphics.Rect
import android.os.Build
import android.view.Display
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo

/**
 * Recorre y serializa el árbol de accesibilidad de las ventanas visibles para Dart/LLM.
 *
 * Responsabilidad única (SRP): lectura segura de nodos, control de límites de profundidad
 * y cantidad ([MAX_DEPTH], [MAX_NODES]), resolución del paquete activo (evitando que el IME
 * eclipse a la app real) y reciclado estricto de [AccessibilityNodeInfo].
 */
internal object AccessibilityTreeDumper {

    private const val MAX_DEPTH = 24
    private const val MAX_NODES = 800

    private data class TraversalState(
        var nodeLimitReached: Boolean = false,
        var depthLimitReached: Boolean = false,
    )

    /** Dump plano de la ventana activa en formato compatible con JSON. */
    fun dumpScreen(service: AccessibilityService): List<Map<String, Any?>> {
        val root = service.rootInActiveWindow ?: return emptyList()
        val pkg = root.packageName?.toString().orEmpty()
        if (AccessibilitySecurityGuard.isExcludedPackage(pkg)) {
            root.recycle()
            return emptyList()
        }
        val result = mutableListOf<Map<String, Any?>>()
        walk(root, 0, result)
        root.recycle()
        return result
    }

    /** Snapshot enriquecido de ventanas visibles (con `rootInActiveWindow` como fallback). */
    fun dumpSnapshot(service: AccessibilityService): Map<String, Any?> {
        val availableWindows = service.windows.orEmpty()
        val imeOpen = availableWindows.any { it.type == AccessibilityWindowInfo.TYPE_INPUT_METHOD }
        val roots = mutableListOf<Pair<AccessibilityWindowInfo?, AccessibilityNodeInfo>>()
        for (window in availableWindows) {
            window.root?.let { roots.add(window to it) }
        }
        if (roots.isEmpty()) {
            service.rootInActiveWindow?.let { roots.add(null to it) }
        }
        if (roots.isEmpty()) {
            return mapOf(
                "package" to "",
                "nodes" to emptyList<Map<String, Any?>>(),
                "windows" to emptyList<Map<String, Any?>>(),
                "truncated" to false,
                "nodeLimitReached" to false,
                "depthLimitReached" to false,
            )
        }

        val result = mutableListOf<Map<String, Any?>>()
        val windowRows = mutableListOf<Map<String, Any?>>()
        val traversal = TraversalState()
        var activeAppPkg = ""
        var focusedAppPkg = ""
        var anyAppPkg = ""
        var activeOverlayPkg = ""
        var fallbackPkg = ""

        for ((window, root) in roots) {
            val windowId = window?.id ?: root.windowId
            val windowType = window?.type ?: AccessibilityWindowInfo.TYPE_APPLICATION
            val displayId = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                window?.displayId ?: Display.DEFAULT_DISPLAY
            } else {
                Display.DEFAULT_DISPLAY
            }
            val pkg = root.packageName?.toString().orEmpty()
            if (AccessibilitySecurityGuard.isExcludedPackage(pkg)) {
                root.recycle()
                continue
            }
            if (pkg.isNotEmpty()) {
                if (fallbackPkg.isEmpty()) fallbackPkg = pkg
                if (windowType == AccessibilityWindowInfo.TYPE_APPLICATION) {
                    if (anyAppPkg.isEmpty()) anyAppPkg = pkg
                    if (window?.isFocused == true) focusedAppPkg = pkg
                    if (window?.isActive == true) activeAppPkg = pkg
                } else if (window?.isActive == true) {
                    activeOverlayPkg = pkg
                }
            }
            val rootId = nodeIdentity(root, windowId)
            windowRows.add(
                mapOf(
                    "windowId" to windowId,
                    "windowType" to windowType,
                    "displayId" to displayId,
                    "package" to pkg,
                    "rootIdentity" to rootId,
                    "active" to (window?.isActive ?: true),
                    "focused" to (window?.isFocused ?: true),
                ),
            )
            walk(
                node = root,
                depth = 0,
                out = result,
                withDepth = true,
                traversal = traversal,
                windowId = windowId,
                windowType = windowType,
                displayId = displayId,
                rootIdentity = rootId,
            )
            root.recycle()
        }

        val activePackage = activeAppPkg.ifEmpty {
            focusedAppPkg.ifEmpty { anyAppPkg.ifEmpty { activeOverlayPkg.ifEmpty { fallbackPkg } } }
        }
        return mapOf(
            "package" to activePackage,
            "imeOpen" to imeOpen,
            "nodes" to result,
            "windows" to windowRows,
            "truncated" to (traversal.nodeLimitReached || traversal.depthLimitReached),
            "nodeLimitReached" to traversal.nodeLimitReached,
            "depthLimitReached" to traversal.depthLimitReached,
        )
    }

    private fun walk(
        node: AccessibilityNodeInfo?,
        depth: Int,
        out: MutableList<Map<String, Any?>>,
        withDepth: Boolean = false,
        traversal: TraversalState? = null,
        windowId: Int = 0,
        windowType: Int = AccessibilityWindowInfo.TYPE_APPLICATION,
        displayId: Int = Display.DEFAULT_DISPLAY,
        rootIdentity: String = "",
        parentIndex: Int? = null,
        siblingIndex: Int = 0,
    ) {
        if (node == null) return
        if (depth > MAX_DEPTH) {
            traversal?.depthLimitReached = true
            return
        }
        if (out.size >= MAX_NODES) {
            traversal?.nodeLimitReached = true
            return
        }
        val keepNode = depth <= 2 || hasSemanticSignal(node)
        val currentIndex = if (keepNode) {
            val idx = out.size
            out.add(
                if (withDepth) {
                    NanoAccessibilityNodeSnapshot.toMap(
                        node, depth, windowId, windowType, displayId, rootIdentity, parentIndex, siblingIndex,
                    )
                } else {
                    NanoAccessibilityNodeSnapshot.toMap(node)
                },
            )
            idx
        } else {
            parentIndex
        }
        for (i in 0 until node.childCount) {
            val child = node.getChild(i)
            walk(child, depth + 1, out, withDepth, traversal, windowId, windowType, displayId, rootIdentity, currentIndex, i)
            child?.recycle()
        }
    }

    /** Evita gastar el cupo de 800 nodos en contenedores vacíos sin texto ni interacción. */
    private fun hasSemanticSignal(node: AccessibilityNodeInfo): Boolean =
        !node.text.isNullOrBlank() ||
            !node.contentDescription.isNullOrBlank() ||
            !node.viewIdResourceName.isNullOrBlank() ||
            node.isClickable ||
            node.isEditable ||
            node.isCheckable ||
            node.isScrollable ||
            node.isFocusable ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P && !node.paneTitle.isNullOrBlank()) ||
            (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O && !node.hintText.isNullOrBlank())

    private fun nodeIdentity(node: AccessibilityNodeInfo, windowId: Int): String {
        val bounds = Rect().also(node::getBoundsInScreen)
        return "$windowId|${node.viewIdResourceName ?: ""}|${node.className ?: ""}|" +
            "${bounds.left},${bounds.top},${bounds.right},${bounds.bottom}"
    }
}

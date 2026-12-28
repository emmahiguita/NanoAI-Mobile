package dev.nanoai.mobile.services

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.graphics.Rect
import android.os.Build
import android.os.Bundle
import android.view.accessibility.AccessibilityNodeInfo
import android.view.accessibility.AccessibilityWindowInfo

/**
 * QUÉ HACE: provee gestos y acciones universales de pantalla para cualquier app Android:
 * detección de nodos dentro de WebView, scroll semántico con fallback a swipe,
 * zoom multi-trazo (pinch) y ajuste directo de sliders (`ACTION_SET_PROGRESS`).
 *
 * CÓMO FUNCIONA: inspecciona el árbol de ventanas `TYPE_APPLICATION` reciclando cada
 * [AccessibilityNodeInfo] y despacha gestos protegidos por [NanoOverlayTouchPassthrough].
 *
 * POR QUÉ EXISTE: cierra las brechas de control universal (WebViews que ignoran
 * `ACTION_CLICK`, listas scrollables, zooms y controles deslizantes) en un módulo SRP.
 */
internal object AccessibilityUniversalGestures {

    /** Devuelve `true` si [node] o alguno de sus ancestros (máx. 16 niveles) es un WebView. */
    fun isInsideWebView(node: AccessibilityNodeInfo): Boolean {
        if (isWebViewClass(node.className)) return true
        var current = node.parent
        var depth = 0
        while (current != null && depth < 16) {
            if (isWebViewClass(current.className)) {
                current.recycle()
                return true
            }
            val next = current.parent
            current.recycle()
            current = next
            depth++
        }
        return false
    }

    private fun isWebViewClass(className: CharSequence?): Boolean {
        val name = className?.toString() ?: return false
        return name == "android.webkit.WebView" || name.endsWith(".WebView")
    }

    /**
     * Desplaza el mayor contenedor scrollable visible en [direction] (`up`, `down`, `left`, `right`)
     * mediante acción semántica nativa y recurre a `swipe` proporcional si no hay scrollable.
     */
    fun scrollNode(service: AccessibilityService, direction: String): Boolean {
        val dir = direction.lowercase().trim()
        val target = findLargestScrollable(service)
        if (target != null) {
            val acted = try {
                performDirectionalScroll(target, dir)
            } finally {
                target.recycle()
            }
            if (acted) return true
        }
        return fallbackSwipe(service, dir)
    }

    /** Ejecuta un gesto de pellizco (pinch zoom) centrado en `(cx, cy)`. */
    fun pinchZoom(
        service: AccessibilityService,
        cx: Int,
        cy: Int,
        zoomIn: Boolean,
        spanPx: Int = 220,
        durationMs: Int = 320,
    ): Boolean {
        val span = spanPx.coerceIn(60, 600)
        val inner = (span * 0.25f).coerceAtLeast(24f)
        val outer = span.toFloat()
        val startOffset = if (zoomIn) inner else outer
        val endOffset = if (zoomIn) outer else inner

        val p1 = Path().apply {
            moveTo((cx - startOffset).coerceAtLeast(1f), cy.toFloat())
            lineTo((cx - endOffset).coerceAtLeast(1f), cy.toFloat())
        }
        val p2 = Path().apply {
            moveTo(cx + startOffset, cy.toFloat())
            lineTo(cx + endOffset, cy.toFloat())
        }
        val dur = durationMs.coerceIn(120, 1200).toLong()
        val area = Rect(
            (cx - outer).toInt().coerceAtLeast(0),
            (cy - 40).coerceAtLeast(0),
            (cx + outer).toInt(),
            cy + 40,
        )
        NanoOverlayTouchPassthrough.prepareForGesture(area, dur.toInt())
        val gesture = GestureDescription.Builder()
            .addStroke(GestureDescription.StrokeDescription(p1, 0, dur))
            .addStroke(GestureDescription.StrokeDescription(p2, 0, dur))
            .build()
        return service.dispatchGesture(gesture, null, null)
    }

    /** Ajusta el primer slider/barra de progreso visible mediante `ACTION_SET_PROGRESS` (API 24+). */
    fun setSliderProgress(service: AccessibilityService, progress: Float): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.N) return false
        val root = activeAppRoot(service) ?: return false
        val slider = try { findFirstRangeNode(root) } finally { root.recycle() } ?: return false
        return try {
            val range = slider.rangeInfo
            val value = if (range != null) {
                progress.coerceIn(range.min, range.max)
            } else {
                progress
            }
            val args = Bundle().apply {
                putFloat(AccessibilityNodeInfo.ACTION_ARGUMENT_PROGRESS_VALUE, value)
            }
            slider.performAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_SET_PROGRESS.id, args)
        } finally {
            slider.recycle()
        }
    }

    private fun performDirectionalScroll(node: AccessibilityNodeInfo, dir: String): Boolean {
        val actionId = when (dir) {
            "down" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_DOWN.id
            "up" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_UP.id
            "right" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_RIGHT.id
            "left" -> AccessibilityNodeInfo.AccessibilityAction.ACTION_SCROLL_LEFT.id
            else -> AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
        }
        if (node.performAction(actionId)) return true
        val fallback = if (dir == "up" || dir == "left") {
            AccessibilityNodeInfo.ACTION_SCROLL_BACKWARD
        } else {
            AccessibilityNodeInfo.ACTION_SCROLL_FORWARD
        }
        return node.performAction(fallback)
    }

    private fun findLargestScrollable(service: AccessibilityService): AccessibilityNodeInfo? {
        val root = activeAppRoot(service) ?: return null
        var best: AccessibilityNodeInfo? = null
        var bestArea = 0L
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.add(root)
        var visited = 0
        try {
            while (stack.isNotEmpty() && visited++ < 1500) {
                val n = stack.removeLast()
                if (n.isVisibleToUser && n.isScrollable) {
                    val r = Rect().also(n::getBoundsInScreen)
                    val area = r.width().toLong() * r.height().toLong()
                    if (area > bestArea) {
                        best?.recycle()
                        best = AccessibilityNodeInfo.obtain(n)
                        bestArea = area
                    }
                }
                for (i in 0 until n.childCount) n.getChild(i)?.let(stack::addLast)
                if (n !== root) n.recycle()
            }
        } finally {
            stack.forEach { if (it !== root) it.recycle() }
            root.recycle()
        }
        return best
    }

    private fun findFirstRangeNode(root: AccessibilityNodeInfo): AccessibilityNodeInfo? {
        val stack = ArrayDeque<AccessibilityNodeInfo>()
        stack.add(root)
        var visited = 0
        while (stack.isNotEmpty() && visited++ < 1200) {
            val n = stack.removeLast()
            if (n.isVisibleToUser && n.isEnabled && n.rangeInfo != null) {
                val found = AccessibilityNodeInfo.obtain(n)
                if (n !== root) n.recycle()
                stack.forEach { if (it !== root) it.recycle() }
                return found
            }
            for (i in 0 until n.childCount) n.getChild(i)?.let(stack::addLast)
            if (n !== root) n.recycle()
        }
        return null
    }

    private fun activeAppRoot(service: AccessibilityService): AccessibilityNodeInfo? {
        for (w in service.windows.orEmpty()) {
            if (w.type == AccessibilityWindowInfo.TYPE_APPLICATION && (w.isActive || w.isFocused)) {
                w.root?.let { return it }
            }
        }
        return service.rootInActiveWindow
    }

    private fun fallbackSwipe(service: AccessibilityService, dir: String): Boolean {
        val dm = service.resources.displayMetrics
        val w = dm.widthPixels.coerceAtLeast(320)
        val h = dm.heightPixels.coerceAtLeast(480)
        val cx = w / 2
        val cy = h / 2
        return when (dir) {
            "up" -> AccessibilityActionExecutor.swipe(service, cx, (h * 0.25f).toInt(), cx, (h * 0.75f).toInt(), 300)
            "left" -> AccessibilityActionExecutor.swipe(service, (w * 0.2f).toInt(), cy, (w * 0.8f).toInt(), cy, 300)
            "right" -> AccessibilityActionExecutor.swipe(service, (w * 0.8f).toInt(), cy, (w * 0.2f).toInt(), cy, 300)
            else -> AccessibilityActionExecutor.swipe(service, cx, (h * 0.75f).toInt(), cx, (h * 0.25f).toInt(), 300)
        }
    }
}

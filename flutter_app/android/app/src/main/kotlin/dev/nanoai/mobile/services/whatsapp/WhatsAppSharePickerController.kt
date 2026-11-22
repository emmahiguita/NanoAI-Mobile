package dev.nanoai.mobile.services.whatsapp

import android.graphics.Rect
import android.os.Bundle
import android.util.Log
import android.view.accessibility.AccessibilityNodeInfo

internal enum class SharePickerProgress {
    NOT_PICKER, SEARCH_STARTED, WAITING_RESULTS, RECIPIENT_SELECTED, AMBIGUOUS
}

/** Automatiza únicamente el selector externo de WhatsApp con coincidencia exacta y soporte multi-contacto. */
internal object WhatsAppSharePickerController {
    private const val TAG = "nanoagent_picker"

    private val pickerTitles = setOf("enviar a", "send to", "compartir con", "share with")
    private val searchLabels = setOf("buscar", "search")
    private val advanceLabels = setOf("siguiente", "next", "continuar", "continue", "enviar", "send")
    private val advanceResourceIds = arrayOf(
        "com.whatsapp:id/send", "com.whatsapp.w4b:id/send",
        "com.whatsapp:id/next_btn", "com.whatsapp.w4b:id/next_btn",
        "com.whatsapp:id/fab", "com.whatsapp.w4b:id/fab",
    )
    private val pickerSearchHints = setOf("nombre numero o nombre de usuario", "name number or username")

    private val selectedCandidates = mutableSetOf<String>()

    fun resetSession() = selectedCandidates.clear()

    fun isPicker(root: AccessibilityNodeInfo, windowClassName: String? = null): Boolean {
        if (isPickerWindowClass(windowClassName)) return true

        val rootBounds = Rect().also(root::getBoundsInScreen)
        if (rootBounds.height() <= 0) return false
        return WhatsAppPickerInteractionHelper.walk(root) { node ->
            val bounds = Rect().also(node::getBoundsInScreen)
            if (bounds.isEmpty || bounds.centerY() > rootBounds.top + (rootBounds.height() * 0.30f)) {
                return@walk false
            }
            val values = WhatsAppPickerInteractionHelper.nodeValues(node).map(WhatsAppPickerInteractionHelper::normalizeLabel)
            values.any(pickerTitles::contains) ||
                (node.isEditable && values.any(pickerSearchHints::contains))
        }
    }

    fun prepareRecipient(
        root: AccessibilityNodeInfo,
        targetContact: String?,
        expectedAlias: String?,
        pickerPreviouslyDetected: Boolean = false,
    ): SharePickerProgress {
        if (!pickerPreviouslyDetected && !isPicker(root)) return SharePickerProgress.NOT_PICKER
        val candidates = (expectedAlias?.takeIf { it.isNotBlank() } ?: targetContact.orEmpty())
            .split(",")
            .map(String::trim)
            .filter(String::isNotEmpty)
            .map(WhatsAppPickerInteractionHelper::normalizeIdentity)
            .distinct()
        if (candidates.isEmpty()) return SharePickerProgress.AMBIGUOUS

        val pendingCandidates = candidates.filter { it !in selectedCandidates }
        if (pendingCandidates.isEmpty()) {
            Log.i(TAG, "Todos los destinatarios están seleccionados (${selectedCandidates.size})")
            return SharePickerProgress.RECIPIENT_SELECTED
        }

        val matchedRows = linkedMapOf<String, String>()
        val rootBounds = Rect().also(root::getBoundsInScreen)
        WhatsAppPickerInteractionHelper.walk(root) { node ->
            val bounds = Rect().also(node::getBoundsInScreen)
            val isRowArea = rootBounds.height() > 0 &&
                bounds.centerY() > rootBounds.top + (rootBounds.height() * 0.12f)
            if (!node.isEditable && isRowArea && isContactTitleNode(node)) {
                val nodeValues = WhatsAppPickerInteractionHelper.nodeValues(node)
                for (cand in pendingCandidates) {
                    if (nodeValues.any { WhatsAppPickerInteractionHelper.normalizeIdentity(it) == cand }) {
                        val rowKey = WhatsAppPickerInteractionHelper.rowBoundsKey(node)
                        if (rowKey != null) matchedRows[cand] = rowKey
                    }
                }
            }
            false
        }

        if (matchedRows.isNotEmpty()) {
            var anyClicked = false
            for ((cand, rowKey) in matchedRows) {
                val clicked = WhatsAppPickerInteractionHelper.walk(root) { node ->
                    !node.isEditable && isContactTitleNode(node) &&
                        WhatsAppPickerInteractionHelper.nodeValues(node).any {
                            WhatsAppPickerInteractionHelper.normalizeIdentity(it) == cand
                        } &&
                        WhatsAppPickerInteractionHelper.rowBoundsKey(node) == rowKey &&
                        WhatsAppPickerInteractionHelper.performClickOrTap(node)
                }
                if (clicked) {
                    selectedCandidates.add(cand)
                    anyClicked = true
                    Log.i(TAG, "Destinatario seleccionado con éxito: $cand")
                    break
                }
            }
            if (candidates.all { it in selectedCandidates }) {
                Log.i(TAG, "Selección completada para todos los destinatarios (${selectedCandidates.size})")
                return SharePickerProgress.RECIPIENT_SELECTED
            }
            if (anyClicked) {
                // Espera al siguiente ciclo de UI antes de buscar el próximo contacto para no colisionar con el tap
                return SharePickerProgress.WAITING_RESULTS
            }
        }

        val nextPending = candidates.firstOrNull { it !in selectedCandidates }
        if (nextPending != null) {
            Log.i(TAG, "Buscando contacto pendiente uno a uno en WhatsApp: $nextPending")
            if (setSearchQuery(root, nextPending)) return SharePickerProgress.WAITING_RESULTS
            if (clickSearch(root)) return SharePickerProgress.SEARCH_STARTED
        }

        return if (candidates.all { it in selectedCandidates }) SharePickerProgress.RECIPIENT_SELECTED else SharePickerProgress.WAITING_RESULTS
    }

    fun clickAdvance(root: AccessibilityNodeInfo): Boolean {
        for (id in advanceResourceIds) {
            val nodes = root.findAccessibilityNodeInfosByViewId(id).orEmpty()
            try {
                for (node in nodes) {
                    if (WhatsAppPickerInteractionHelper.isBottomControl(root, node) &&
                        WhatsAppPickerInteractionHelper.performClickOrTap(node)) {
                        Log.i(TAG, "Selección confirmada vía resource ID: $id")
                        return true
                    }
                }
            } finally {
                nodes.forEach(AccessibilityNodeInfo::recycle)
            }
        }
        val clicked = WhatsAppPickerInteractionHelper.walk(root) { node ->
            WhatsAppPickerInteractionHelper.nodeValues(node)
                .map(WhatsAppPickerInteractionHelper::normalizeLabel)
                .any(advanceLabels::contains) &&
                WhatsAppPickerInteractionHelper.isBottomControl(root, node) &&
                WhatsAppPickerInteractionHelper.performClickOrTap(node)
        }
        if (clicked) {
            Log.i(TAG, "Selección confirmada; avanzando o enviando en WhatsApp")
        }
        return clicked
    }

    private fun setSearchQuery(root: AccessibilityNodeInfo, query: String): Boolean {
        if (query.isBlank()) return false
        val rootBounds = Rect().also(root::getBoundsInScreen)
        return WhatsAppPickerInteractionHelper.walk(root) { node ->
            val bounds = Rect().also(node::getBoundsInScreen)
            val isTopSearchField = rootBounds.height() > 0 &&
                bounds.centerY() <= rootBounds.top + (rootBounds.height() * 0.35f)
            if (!node.isEditable || !node.isVisibleToUser || !isTopSearchField) return@walk false
            if (WhatsAppPickerInteractionHelper.normalizeIdentity(node.text?.toString().orEmpty()) ==
                WhatsAppPickerInteractionHelper.normalizeIdentity(query)) {
                return@walk true
            }
            node.performAction(AccessibilityNodeInfo.ACTION_FOCUS)
            val updated = node.performAction(
                AccessibilityNodeInfo.ACTION_SET_TEXT,
                Bundle().apply {
                    putCharSequence(AccessibilityNodeInfo.ACTION_ARGUMENT_SET_TEXT_CHARSEQUENCE, query)
                },
            )
            if (updated) Log.i(TAG, "Búsqueda exacta iniciada en el selector de WhatsApp: $query")
            updated
        }
    }

    /** Evita seleccionar subtítulos de miembros de grupo; prioriza el título principal de la fila. */
    private fun isContactTitleNode(node: AccessibilityNodeInfo): Boolean {
        val id = node.viewIdResourceName.orEmpty()
        if (id.isNotEmpty()) {
            return id.endsWith(":id/contactpicker_row_name") ||
                id.endsWith(":id/conversations_row_contact_name") ||
                id.endsWith(":id/name")
        }
        return node.className?.toString()?.endsWith("TextView") == true
    }

    private fun clickSearch(root: AccessibilityNodeInfo): Boolean =
        WhatsAppPickerInteractionHelper.walk(root) { node ->
            WhatsAppPickerInteractionHelper.nodeValues(node)
                .map(WhatsAppPickerInteractionHelper::normalizeLabel)
                .any(searchLabels::contains) &&
                WhatsAppPickerInteractionHelper.performClickOrTap(node)
        }

    private fun isPickerWindowClass(value: String?): Boolean =
        value.orEmpty().let { it.contains("ExternalShare", true) || it.contains("ContactPicker", true) }
}

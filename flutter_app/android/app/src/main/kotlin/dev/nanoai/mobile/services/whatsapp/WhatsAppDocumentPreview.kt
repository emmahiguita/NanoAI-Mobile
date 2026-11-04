package dev.nanoai.mobile.services.whatsapp

import android.util.Log
import android.view.accessibility.AccessibilityNodeInfo

/**
 * QUÉ HACE: Validador de vista previa para documentos (PDF) y multimedia (fotos/videos) en WhatsApp.
 * CÓMO FUNCIONA: Inspecciona chips de destinatarios y nodos visibles en MediaComposerActivity y DocumentPreviewActivity.
 * POR QUÉ: Permite autorizar con certeza el clic de envío en ventanas de vista previa (< 130 líneas).
 */
internal object WhatsAppDocumentPreview {
    private const val TAG = "nanoagent_verif"

    private val RECIPIENT_CHIP_IDS = arrayOf(
        "recipients_scroller",
        "media_recipients",
        "recipient_chip",
        "recipients_chip",
        "recipient_name",
        "recipient_text",
        "caption_recipient",
        "title_recipient"
    )

    fun matchesFile(root: AccessibilityNodeInfo, expectedName: String): Boolean {
        val nodes = root.findAccessibilityNodeInfosByViewId("${root.packageName}:id/document_file_name").orEmpty()
        return try {
            val matched = nodes.size == 1 &&
                nodes.single().isVisibleToUser &&
                nodes.single().text?.toString() == expectedName
            Log.i(TAG, "matchesFile ('$expectedName'): resultado=$matched (encontrados=${nodes.size})")
            matched
        } finally {
            nodes.forEach(AccessibilityNodeInfo::recycle)
        }
    }

    fun matchesRecipient(root: AccessibilityNodeInfo, candidates: List<String>): Boolean {
        val expectedSet = candidates
            .flatMap { it.split(",") }
            .map(WhatsAppPickerInteractionHelper::normalizeIdentity)
            .filter(String::isNotEmpty)
            .toSet()
        if (expectedSet.isEmpty()) return false

        Log.i(TAG, "matchesRecipient buscando en preview con expectedSet: $expectedSet")

        for (idSuffix in RECIPIENT_CHIP_IDS) {
            val chipId = "${root.packageName}:id/$idSuffix"
            val chips = root.findAccessibilityNodeInfosByViewId(chipId).orEmpty()
            try {
                for (chip in chips) {
                    if (!chip.isVisibleToUser) continue
                    val names = linkedSetOf<String>()
                    collectNames(chip, names)
                    val actualNames = names
                        .flatMap { it.split(",") }
                        .map(WhatsAppPickerInteractionHelper::normalizeIdentity)
                        .filter(String::isNotEmpty)
                        .toSet()
                    Log.i(TAG, "Chip '$chipId' nombres encontrados: $actualNames vs esperados: $expectedSet")
                    if (actualNames.isNotEmpty() && actualNames.all { actual ->
                            expectedSet.any { exp -> actual == exp || actual.contains(exp) || exp.contains(actual) }
                        }) {
                        Log.i(TAG, "Destinatario confirmado vía chip ID '$chipId'")
                        return true
                    }
                }
            } finally {
                chips.forEach(AccessibilityNodeInfo::recycle)
            }
        }

        // Inspección profunda de MediaComposerActivity
        if (WhatsAppMediaVerifier.verifyMediaPreview(root)) {
            var matchedNode = false
            WhatsAppPickerInteractionHelper.walk(root) { node ->
                if (node.isEditable || !node.isVisibleToUser) return@walk false
                val values = WhatsAppPickerInteractionHelper.nodeValues(node)
                    .flatMap { it.split(",") }
                    .map(WhatsAppPickerInteractionHelper::normalizeIdentity)
                    .filter(String::isNotEmpty)
                if (values.isNotEmpty()) {
                    val hit = values.any { actual ->
                        expectedSet.any { exp -> actual == exp || actual.contains(exp) || exp.contains(actual) }
                    }
                    if (hit) {
                        Log.i(TAG, "Destinatario confirmado en nodo libre de preview: values=$values, class=${node.className}")
                        matchedNode = true
                        return@walk true
                    }
                }
                false
            }
            if (matchedNode) return true
        }

        Log.d(TAG, "matchesRecipient: no hubo coincidencia en vista previa")
        return false
    }

    private fun collectNames(node: AccessibilityNodeInfo, names: MutableSet<String>) {
        node.text?.toString()?.trim()?.takeIf(String::isNotBlank)?.let(names::add)
        node.contentDescription?.toString()?.trim()?.takeIf(String::isNotBlank)?.let(names::add)
        for (index in 0 until node.childCount) {
            val child = node.getChild(index) ?: continue
            try {
                collectNames(child, names)
            } finally {
                child.recycle()
            }
        }
    }
}

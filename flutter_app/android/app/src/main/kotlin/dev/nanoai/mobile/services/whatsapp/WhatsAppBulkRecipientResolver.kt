package dev.nanoai.mobile.services.whatsapp

import android.content.Context

/**
 * Resuelve en lote (fuera del hilo UI) destinatarios de difusión hacia JIDs válidos de WhatsApp,
 * aplicando fallback por teléfono exacto cuando hay ambigüedad o falta vínculo directo.
 */
internal object WhatsAppBulkRecipientResolver {
    data class Unresolved(val recipient: String, val status: String, val detail: String)

    data class BatchResult(
        val resolved: List<Pair<String, WhatsAppContactLink>>,
        val unresolved: List<Unresolved>,
    )

    fun resolveAll(context: Context, unique: List<String>, pkg: String): BatchResult {
        val links = mutableListOf<Pair<String, WhatsAppContactLink>>()
        val unresolved = mutableListOf<Unresolved>()
        for (query in unique) {
            when (val r = WhatsAppContactLinkResolver.resolve(context, query, pkg)) {
                is WhatsAppLinkResult.Found -> links += query to r.link
                is WhatsAppLinkResult.Ambiguous -> {
                    val phone = ExactPhoneContactResolver.resolve(context, query)
                    if (!phone.isNullOrBlank()) {
                        links += query to WhatsAppContactLink(0L, 0L, "$phone@s.whatsapp.net", query)
                    } else {
                        unresolved += Unresolved(query, "ambiguous", "${r.count} cuentas con ese nombre.")
                    }
                }
                WhatsAppLinkResult.NotFound -> {
                    val digits = query.filter(Char::isDigit)
                    val phone = if (digits.length in 7..15) digits else ExactPhoneContactResolver.resolve(context, query)
                    if (!phone.isNullOrBlank()) {
                        links += query to WhatsAppContactLink(0L, 0L, "$phone@s.whatsapp.net", query)
                    } else {
                        unresolved += Unresolved(query, "not_linked", "Sin vínculo ni número de WhatsApp en la agenda.")
                    }
                }
            }
        }
        return BatchResult(links, unresolved)
    }
}

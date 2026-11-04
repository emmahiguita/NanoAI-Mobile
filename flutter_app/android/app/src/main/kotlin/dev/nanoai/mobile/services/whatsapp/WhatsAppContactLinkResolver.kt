package dev.nanoai.mobile.services.whatsapp

import android.content.Context
import android.provider.ContactsContract
import android.util.Log
import java.text.Normalizer

/** Vínculo nativo que WhatsApp publicó en ContactsProvider para un contacto. */
data class WhatsAppContactLink(
    val dataId: Long,
    val contactId: Long,
    val jid: String,
    val displayName: String,
) {
    /** Dígitos internacionales del JID; sirven para abrir el chat exacto. */
    val phoneDigits: String get() = jid.substringBefore("@").filter(Char::isDigit)
}

/** Resultado de resolución: vínculo único, ausente o ambiguo (fail-closed). */
sealed class WhatsAppLinkResult {
    data class Found(val link: WhatsAppContactLink) : WhatsAppLinkResult()
    data class Ambiguous(val count: Int) : WhatsAppLinkResult()
    object NotFound : WhatsAppLinkResult()
}

/**
 * Nivel 1 de identificación: lee las filas `vnd.com.whatsapp(.w4b).profile`
 * de ContactsContract.Data. Solo acepta igualdad exacta normalizada del nombre
 * o del número; varios JID distintos con el mismo nombre se reportan como
 * ambiguos para que nunca se elija un destinatario por aproximación.
 * Requiere READ_CONTACTS; sin permiso devuelve NotFound.
 */
internal object WhatsAppContactLinkResolver {
    private const val TAG = "nanoagent_links"
    private const val MIME_PERSONAL = "vnd.android.cursor.item/vnd.com.whatsapp.profile"
    private const val MIME_BUSINESS = "vnd.android.cursor.item/vnd.com.whatsapp.w4b.profile"

    /**
     * Resuelve [query] (nombre visible o número) para el paquete [pkg].
     * Personal y Business se mantienen separados: un vínculo w4b no autoriza
     * enviar desde la cuenta personal ni al revés.
     */
    fun resolve(context: Context, query: String, pkg: String): WhatsAppLinkResult {
        val clean = query.trim()
        if (clean.isEmpty()) return WhatsAppLinkResult.NotFound
        val mime = if (pkg == "com.whatsapp.w4b") MIME_BUSINESS else MIME_PERSONAL
        val queryDigits = clean.filter(Char::isDigit)
        val isPhone = Regex("^[+0-9 ().-]+$").matches(clean) && queryDigits.length >= 7
        val wantedName = normalize(clean)

        val matches = linkedMapOf<String, WhatsAppContactLink>()
        try {
            context.contentResolver.query(
                ContactsContract.Data.CONTENT_URI,
                arrayOf(
                    ContactsContract.Data._ID,
                    ContactsContract.Data.CONTACT_ID,
                    ContactsContract.Data.DATA1,
                    ContactsContract.Data.DISPLAY_NAME,
                ),
                "${ContactsContract.Data.MIMETYPE} = ?",
                arrayOf(mime),
                null,
            )?.use { c ->
                while (c.moveToNext()) {
                    val jid = c.getString(2)?.trim().orEmpty()
                    if (!jid.endsWith("@s.whatsapp.net", ignoreCase = true)) continue
                    val name = c.getString(3)?.trim().orEmpty()
                    val jidDigits = jid.substringBefore("@")
                    val hit = if (isPhone) samePhone(jidDigits, queryDigits)
                    else normalize(name) == wantedName
                    if (hit) {
                        // Un mismo JID aparece en varias cuentas sincronizadas: se deduplica por JID.
                        matches.putIfAbsent(jid.lowercase(), WhatsAppContactLink(c.getLong(0), c.getLong(1), jid, name))
                    }
                }
            }
        } catch (e: SecurityException) {
            Log.w(TAG, "READ_CONTACTS no concedido; no se usa el vínculo nativo")
            return WhatsAppLinkResult.NotFound
        } catch (e: Exception) {
            Log.e(TAG, "Error leyendo vínculos de WhatsApp: ${e.message}")
            return WhatsAppLinkResult.NotFound
        }
        return when (matches.size) {
            0 -> WhatsAppLinkResult.NotFound
            1 -> WhatsAppLinkResult.Found(matches.values.first())
            else -> WhatsAppLinkResult.Ambiguous(matches.size)
        }
    }

    /** Número exacto o número nacional (≥10 dígitos) contenido al final del JID internacional. */
    private fun samePhone(jidDigits: String, queryDigits: String): Boolean =
        jidDigits == queryDigits || (queryDigits.length >= 10 && jidDigits.endsWith(queryDigits))

    private fun normalize(value: String): String = Normalizer
        .normalize(value.replace(Regex("\\p{Cf}"), "").trim().lowercase(), Normalizer.Form.NFD)
        .replace(Regex("\\p{M}+"), "")
        .replace(Regex("\\s+"), " ")
}

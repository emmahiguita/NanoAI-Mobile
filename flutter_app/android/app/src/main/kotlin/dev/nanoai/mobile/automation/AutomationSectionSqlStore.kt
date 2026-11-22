package dev.nanoai.mobile.automation

import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject

/**
 * Almacén SQL de secciones JSON atómicas (`store_sections`), bitácora
 * `pipeline_events` e ingestión por lotes desde WhatsApp Web.
 */
internal class AutomationSectionSqlStore(
    private val readable: () -> SQLiteDatabase,
    private val writable: () -> SQLiteDatabase,
) {
    fun loadAll(): Map<String, String> {
        val out = mutableMapOf<String, String>()
        readable().query(
            AutomationDbSchema.TABLE,
            arrayOf(AutomationDbSchema.COL_KEY, AutomationDbSchema.COL_DATA),
            null, null, null, null, null,
        ).use { c ->
            while (c.moveToNext()) out[c.getString(0)] = c.getString(1)
        }
        return out
    }

    fun section(key: String): String? {
        if (key !in AutomationDbSchema.VALID_SECTIONS) return null
        return readable().query(
            AutomationDbSchema.TABLE,
            arrayOf(AutomationDbSchema.COL_DATA),
            "${AutomationDbSchema.COL_KEY} = ?",
            arrayOf(key),
            null, null, null,
        ).use { c -> if (c.moveToFirst()) c.getString(0) else null }
    }

    fun putSection(key: String, json: String): Boolean {
        if (key !in AutomationDbSchema.VALID_SECTIONS) return false
        if (json.length > AutomationDbSchema.MAX_SECTION_CHARS) return false
        val db = writable()
        db.beginTransaction()
        try {
            db.delete(AutomationDbSchema.TABLE, "${AutomationDbSchema.COL_KEY} = ?", arrayOf(key))
            db.execSQL(
                "INSERT INTO ${AutomationDbSchema.TABLE} (${AutomationDbSchema.COL_KEY}, ${AutomationDbSchema.COL_DATA}) VALUES (?, ?)",
                arrayOf(key, json),
            )
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return true
    }

    fun deleteSection(key: String) {
        if (key !in AutomationDbSchema.VALID_SECTIONS) return
        writable().delete(AutomationDbSchema.TABLE, "${AutomationDbSchema.COL_KEY} = ?", arrayOf(key))
    }

    fun appendEvent(convId: String, kind: String, detail: String): Boolean {
        if (kind !in AutomationDbSchema.VALID_EVENT_KINDS) return false
        if (detail.length > AutomationDbSchema.MAX_EVENT_DETAIL) return false
        writable().execSQL(
            "INSERT INTO pipeline_events (at_ms, conv_id, kind, detail) VALUES (?, ?, ?, ?)",
            arrayOf<Any?>(System.currentTimeMillis(), convId.take(120), kind, detail),
        )
        return true
    }

    fun appendWebCanonicalMessages(
        canonicalMessages: CanonicalMessageSqlStore,
        account: String,
        chat: String,
        alias: String,
        rows: List<Map<String, Any?>>,
    ) {
        val targetConvId = alias.ifBlank { chat }
        val batchDb = writable()
        batchDb.beginTransaction()
        try {
            rows.forEach { row ->
                val eventId = row["eventId"] as? String ?: return@forEach
                val body = row["body"] as? String ?: return@forEach
                val time = (row["atMs"] as? Number)?.toLong() ?: return@forEach
                if (time <= 0 || !Regex("^(true|false)_.+").matches(eventId)) return@forEach
                val isSelf = row["isSelf"] == true
                val sender = (row["sender"] as? String).orEmpty()
                canonicalMessages.upsert(
                    mapOf(
                        "id" to "waweb:$account/$chat:$eventId",
                        "conversationId" to targetConvId,
                        "provider" to "whatsapp_web",
                        "providerMessageId" to eventId,
                        "direction" to if (isSelf) "outbound" else "inbound",
                        "sender" to sender,
                        "body" to body,
                        "mediaType" to "",
                        "mediaUri" to "",
                        "occurredAtMs" to time,
                        "observedAtMs" to System.currentTimeMillis(),
                        "deliveryState" to "observed",
                        "fingerprint" to eventId,
                        "rawMetadata" to JSONObject().put("account", account)
                            .put("chat", chat).put("alias", alias)
                            .put("source", "dom_verified_v1").toString(),
                    ),
                )
            }
            batchDb.setTransactionSuccessful()
        } finally {
            batchDb.endTransaction()
        }
    }
}

package dev.nanoai.mobile.automation

import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import org.json.JSONArray
import org.json.JSONObject

/** Importación por lotes, resumen y limpieza de batches en Personalization Studio. */
internal class AutomationImportSqlStore(
    private val readable: () -> SQLiteDatabase,
    private val writable: () -> SQLiteDatabase,
    private val examples: AutomationExampleSqlStore,
    private val memories: AutomationMemorySqlStore,
) {
    fun importPersonalization(payload: String): Map<String, Any> {
        require(payload.length <= 4_000_000)
        val data = JSONObject(payload)
        val batch = data.getString("batchId")
        require(batch.matches(Regex("[a-f0-9]{64}")))
        val batchScope = data.optString("scopeKey", "owner")
        require(batchScope.length in 1..80 && batchScope.isNotBlank())
        val exArray = data.optJSONArray("examples") ?: JSONArray()
        val memArray = data.optJSONArray("memories") ?: JSONArray()
        require(exArray.length() + memArray.length() in 1..1000)
        val history = data.optString("history")
        require(history.toByteArray(Charsets.UTF_8).size <= 2_000_000)

        val db = writable()
        var added = 0
        var duplicates = 0
        db.beginTransaction()
        try {
            for (i in 0 until exArray.length()) {
                val e = exArray.getJSONObject(i)
                val scope = e.optString("personaKey", "owner")
                require(scope == batchScope) { "Import cannot mix contact scopes" }
                val metadata = e.optJSONObject("tone") ?: JSONObject()
                val kind = metadata.optString("kind", "paired")
                require(kind in setOf("paired", "style", "template"))
                require(e.optString("source") in setOf("manual", "owner_import", "template")) {
                    "Generated output is not owner evidence"
                }
                if (kind != "template") require(metadata.optString("ownerVerified") == "true")
                metadata.put("importBatch", batch).put("enabled", "true")
                val fp = metadata.getString("fingerprint")
                require(fp.matches(Regex("[a-f0-9]{64}")))
                val exists = db.rawQuery(
                    "SELECT id FROM persona_examples WHERE persona_key = ? AND tone_json LIKE ? LIMIT 1",
                    arrayOf(scope, "%\"fingerprint\":\"$fp\"%"),
                ).use { it.moveToFirst() }
                if (exists) { duplicates++; continue }
                require(examples.addExample(scope, e.getString("body"), metadata.toString(), e.getString("source"), e.optString("incomingText")) > 0)
                added++
            }
            for (i in 0 until memArray.length()) {
                val mem = memArray.getJSONObject(i)
                require(mem.optString("scopeKey", "owner") == batchScope) { "Import cannot mix contact scopes" }
                mem.remove("id")
                val metadata = mem.optJSONObject("metadata") ?: JSONObject()
                val fp = metadata.getString("fingerprint")
                require(fp.matches(Regex("[a-f0-9]{64}")))
                metadata.put("importBatch", batch).put("enabled", "true")
                mem.put("metadata", metadata)
                val exists = db.rawQuery(
                    "SELECT id FROM conversation_episodes WHERE conv_id = ? AND summary LIKE ? LIMIT 1",
                    arrayOf(mem.optString("scopeKey", "owner"), "%\"fingerprint\":\"$fp\"%"),
                ).use { it.moveToFirst() }
                if (exists) { duplicates++; continue }
                memories.savePersonalMemory(mem)
                added++
            }
            upsertImportHistory(db, batchScope, batch, history, data.optString("fileName").take(200), added)
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return mapOf("added" to added, "duplicates" to duplicates, "batchId" to batch)
    }

    private fun upsertImportHistory(
        db: SQLiteDatabase,
        batchScope: String,
        batch: String,
        history: String,
        fileName: String,
        added: Int,
    ) {
        if (added <= 0) return
        val existing = db.rawQuery(
            "SELECT id, summary FROM conversation_episodes WHERE intent = 'importHistory' AND sender = ? LIMIT 1",
            arrayOf(batch),
        ).use { if (it.moveToFirst()) Pair(it.getLong(0), it.getString(1)) else null }
        if (existing == null) {
            val values = ContentValues().apply {
                put("conv_id", batchScope)
                put("sender", batch)
                put("body", history)
                put("at_ms", System.currentTimeMillis())
                put("intent", "importHistory")
                put("summary", JSONObject().put("fileName", fileName).put("importBatch", batch).put("accepted", added).toString())
            }
            db.insertOrThrow("conversation_episodes", null, values)
        } else {
            val metadata = JSONObject(existing.second)
            metadata.put("accepted", metadata.optInt("accepted") + added)
            val values = ContentValues().apply { put("summary", metadata.toString()) }
            db.update("conversation_episodes", values, "id = ?", arrayOf(existing.first.toString()))
        }
    }

    fun deleteImportBatch(batch: String): Int {
        require(batch.matches(Regex("[a-f0-9]{64}")))
        val db = writable()
        val marker = "%\"importBatch\":\"$batch\"%"
        db.beginTransaction()
        try {
            val removed = db.delete("persona_examples", "tone_json LIKE ?", arrayOf(marker)) +
                db.delete(
                    "conversation_episodes",
                    "summary LIKE ? AND (intent IN (${AutomationDbSchema.MEMORY_KIND_SQL}) OR intent = 'importHistory')",
                    arrayOf(marker),
                )
            db.setTransactionSuccessful()
            return removed
        } finally {
            db.endTransaction()
        }
    }

    fun personalizationSummary(): Map<String, Any> {
        val db = readable()
        fun count(table: String, where: String = "1=1") =
            db.rawQuery("SELECT COUNT(*) FROM $table WHERE $where", null).use { it.moveToFirst(); it.getInt(0) }
        val batches = db.query(
            "conversation_episodes",
            arrayOf("id", "sender", "at_ms", "summary"),
            "intent = ?", arrayOf("importHistory"),
            null, null, "at_ms DESC", "100",
        ).use { c ->
            buildList {
                while (c.moveToNext()) {
                    add(mapOf("id" to c.getLong(0), "batchId" to c.getString(1), "atMs" to c.getLong(2), "metadata" to c.getString(3)))
                }
            }
        }
        val scopes = db.rawQuery(
            "SELECT persona_key AS scope_key FROM persona_examples UNION " +
                "SELECT conv_id AS scope_key FROM conversation_episodes WHERE intent IN (${AutomationDbSchema.MEMORY_KIND_SQL}) OR intent = 'importHistory' ORDER BY scope_key",
            null,
        ).use { c ->
            buildList { while (c.moveToNext()) if (!c.getString(0).isNullOrBlank()) add(c.getString(0)) }
        }
        return mapOf(
            "examples" to count("persona_examples", "tone_json NOT LIKE '%\"kind\":\"template\"%'"),
            "templates" to count("persona_examples", "tone_json LIKE '%\"kind\":\"template\"%'"),
            "contacts" to count("relationship_profiles", "relationship_key NOT LIKE 'role:%'"),
            "memories" to count("conversation_episodes", "intent IN (${AutomationDbSchema.MEMORY_KIND_SQL})"),
            "batches" to batches,
            "scopeKeys" to scopes,
        )
    }

    fun importHistory(id: Long): String? = readable().rawQuery(
        "SELECT body FROM conversation_episodes WHERE id = ? AND intent = 'importHistory'",
        arrayOf(id.toString()),
    ).use { if (it.moveToFirst()) it.getString(0) else null }
}

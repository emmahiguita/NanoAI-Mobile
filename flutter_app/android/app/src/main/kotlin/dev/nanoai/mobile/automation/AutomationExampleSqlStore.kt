package dev.nanoai.mobile.automation

import android.content.ContentValues
import android.database.Cursor
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject

/** Gestión SQL + FTS4 de ejemplos de estilo y pares condicionados (`persona_examples`). */
internal class AutomationExampleSqlStore(
    private val readable: () -> SQLiteDatabase,
    private val writable: () -> SQLiteDatabase,
) {
    fun addExample(
        personaKey: String,
        body: String,
        toneJson: String,
        source: String,
        incomingText: String = "",
    ): Long {
        if (personaKey.isBlank() || personaKey.length > 80 || body.isBlank() ||
            body.length > AutomationDbSchema.MAX_EXAMPLE_CHARS ||
            toneJson.length > 4_000 || source.length > 80 ||
            incomingText.length > AutomationDbSchema.MAX_EXAMPLE_CHARS
        ) return -1L
        val metadata = JSONObject(toneJson.ifBlank { "{}" }).toString()
        val db = writable()
        if (source.startsWith("ai_candidate:")) {
            db.execSQL(
                "CREATE UNIQUE INDEX IF NOT EXISTS persona_ai_candidate_dedupe " +
                    "ON persona_examples(persona_key, source) WHERE source LIKE 'ai_candidate:%'",
            )
        }
        val values = ContentValues().apply {
            put("persona_key", personaKey)
            put("body", body)
            put("tone_json", metadata)
            put("source", source)
            put("incoming_text", incomingText)
            put("created_at_ms", System.currentTimeMillis())
        }
        return if (source.startsWith("ai_candidate:")) {
            db.insertWithOnConflict("persona_examples", null, values, SQLiteDatabase.CONFLICT_IGNORE)
        } else {
            db.insert("persona_examples", null, values)
        }
    }

    fun listExamples(limit: Int = 200, offset: Int = 0, scopeKey: String? = null): List<Map<String, String>> =
        readable().query(
            "persona_examples",
            arrayOf("id", "persona_key", "incoming_text", "body", "tone_json", "source"),
            if (scopeKey.isNullOrEmpty()) null else "persona_key = ?",
            if (scopeKey.isNullOrEmpty()) null else arrayOf(scopeKey),
            null, null, "id DESC", "${offset.coerceAtLeast(0)},${limit.coerceIn(1, 200)}",
        ).use(::readExampleRows)

    fun deleteExample(id: Long): Boolean {
        if (id <= 0) return false
        return writable().delete("persona_examples", "id = ?", arrayOf(id.toString())) > 0
    }

    fun updateExample(id: Long, body: String, incoming: String, toneJson: String, scopeKey: String? = null): Boolean {
        require(
            body.isNotBlank() && body.length <= AutomationDbSchema.MAX_EXAMPLE_CHARS &&
                incoming.length <= AutomationDbSchema.MAX_EXAMPLE_CHARS && toneJson.length <= 4000,
        )
        val metadata = JSONObject(toneJson).toString()
        val cv = ContentValues().apply {
            put("body", body)
            put("incoming_text", incoming)
            put("tone_json", metadata)
            if (scopeKey != null) {
                require(scopeKey.length in 1..80)
                put("persona_key", scopeKey)
            }
        }
        return writable().update("persona_examples", cv, "id = ?", arrayOf(id.toString())) == 1
    }

    fun searchExamples(
        query: String,
        limit: Int,
        scopeKey: String = "owner",
        roleKey: String = "role:personal",
    ): List<Map<String, String>> {
        val terms = query.split(Regex("[^\\p{L}\\p{N}]+")).filter { it.isNotBlank() }.take(8)
        if (terms.isEmpty()) return emptyList()
        val match = terms.joinToString(" OR ") { "\"${it.replace("\"", "\"\"")}\"" }
        val cap = limit.coerceIn(1, 40)
        val out = mutableListOf<Map<String, String>>()
        val db = readable()
        db.rawQuery(
            "SELECT e.id, e.persona_key, e.incoming_text, e.body, e.tone_json, e.source " +
                "FROM persona_examples_fts f JOIN persona_examples e ON e.id = f.docid " +
                "WHERE f.incoming_text MATCH ? AND e.incoming_text != '' AND e.persona_key IN (?, ?, 'owner') " +
                "AND ${AutomationDbSchema.RETRIEVABLE_EXAMPLE_SQL} " +
                "ORDER BY CASE WHEN e.persona_key = ? THEN 0 WHEN e.persona_key = ? THEN 1 ELSE 2 END, e.id DESC LIMIT ?",
            arrayOf(match, scopeKey, roleKey, scopeKey, roleKey, cap.toString()),
        ).use { out.addAll(readExampleRows(it)) }

        if (out.size < cap) {
            db.rawQuery(
                "SELECT e.id, e.persona_key, e.incoming_text, e.body, e.tone_json, e.source " +
                    "FROM persona_examples e " +
                    "WHERE e.incoming_text = '' AND e.persona_key IN (?, ?, 'owner') AND ${AutomationDbSchema.RETRIEVABLE_EXAMPLE_SQL} " +
                    "ORDER BY CASE WHEN e.persona_key = ? THEN 0 WHEN e.persona_key = ? THEN 1 ELSE 2 END, e.id DESC LIMIT ?",
                arrayOf(scopeKey, roleKey, scopeKey, roleKey, (cap - out.size).toString()),
            ).use { out.addAll(readExampleRows(it)) }
        }
        return out
    }

    private fun readExampleRows(c: Cursor): List<Map<String, String>> = buildList {
        while (c.moveToNext()) {
            add(
                mapOf(
                    "id" to c.getLong(0).toString(),
                    "personaKey" to c.getString(1),
                    "incomingText" to c.getString(2),
                    "body" to c.getString(3),
                    "toneJson" to c.getString(4),
                    "source" to c.getString(5),
                ),
            )
        }
    }
}

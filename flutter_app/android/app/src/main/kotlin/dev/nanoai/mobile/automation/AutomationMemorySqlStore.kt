package dev.nanoai.mobile.automation

import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject

/** Gestión SQL de memorias personales y estado conversacional (`conversation_episodes`). */
internal class AutomationMemorySqlStore(
    private val readable: () -> SQLiteDatabase,
    private val writable: () -> SQLiteDatabase,
) {
    fun savePersonalMemory(row: JSONObject): Long {
        val kind = row.optString("kind")
        require(kind in AutomationDbSchema.MEMORY_KINDS) { "Invalid memory kind" }
        val scope = row.optString("scopeKey", "owner")
        val key = row.optString("key")
        val body = row.optString("value")
        require(scope.length in 1..200 && key.length in 1..120 && body.length in 1..2000)
        val meta = row.optJSONObject("metadata") ?: JSONObject()
        require(meta.toString().length <= 4000)
        val at = row.optLong("observedAt", System.currentTimeMillis())
        require(at > 0)
        if (kind == "temporaryFact") {
            require(meta.optLong("expiresAt") > at) { "Temporary memory needs expiry" }
        }
        val cv = ContentValues().apply {
            put("conv_id", scope)
            put("sender", key)
            put("body", body)
            put("at_ms", at)
            put("intent", kind)
            put("summary", meta.toString())
        }
        val id = row.optLong("id", -1)
        val db = writable()
        return if (id > 0) {
            require(
                db.update(
                    "conversation_episodes",
                    cv,
                    "id = ? AND intent IN (${AutomationDbSchema.MEMORY_KIND_SQL})",
                    arrayOf(id.toString()),
                ) == 1,
            )
            id
        } else {
            db.insertOrThrow("conversation_episodes", null, cv)
        }
    }

    fun upsertPersonalTurnState(scope: String, value: String, observedAt: Long): Long {
        require(scope.length in 1..200)
        require(value.isNotBlank() && value.length <= 12_000)
        require(observedAt > 0)
        val db = writable()
        db.beginTransaction()
        try {
            val existingIds = buildList {
                db.query(
                    "conversation_episodes",
                    arrayOf("id"),
                    "conv_id = ? AND sender = ? AND intent = ?",
                    arrayOf(scope, AutomationDbSchema.PERSONAL_TURN_STATE_KEY, AutomationDbSchema.PERSONAL_TURN_STATE_KIND),
                    null, null, "at_ms DESC, id DESC",
                ).use { cursor -> while (cursor.moveToNext()) add(cursor.getLong(0)) }
            }
            val values = ContentValues().apply {
                put("conv_id", scope)
                put("sender", AutomationDbSchema.PERSONAL_TURN_STATE_KEY)
                put("body", value)
                put("at_ms", observedAt)
                put("intent", AutomationDbSchema.PERSONAL_TURN_STATE_KIND)
                put("summary", "{}")
            }
            val canonicalId = existingIds.firstOrNull()?.also { id ->
                require(db.update("conversation_episodes", values, "id = ?", arrayOf(id.toString())) == 1)
            } ?: db.insertOrThrow("conversation_episodes", null, values)
            if (existingIds.size > 1) {
                db.delete(
                    "conversation_episodes",
                    "conv_id = ? AND sender = ? AND intent = ? AND id != ?",
                    arrayOf(
                        scope,
                        AutomationDbSchema.PERSONAL_TURN_STATE_KEY,
                        AutomationDbSchema.PERSONAL_TURN_STATE_KIND,
                        canonicalId.toString(),
                    ),
                )
            }
            db.setTransactionSuccessful()
            return canonicalId
        } finally {
            db.endTransaction()
        }
    }

    fun getPersonalTurnState(scope: String): Map<String, Any?>? {
        if (scope.isBlank() || scope.length > 200) return null
        return readable().query(
            "conversation_episodes",
            arrayOf("id", "conv_id", "sender", "body", "at_ms", "intent", "summary"),
            "conv_id = ? AND sender = ? AND intent = ?",
            arrayOf(scope, AutomationDbSchema.PERSONAL_TURN_STATE_KEY, AutomationDbSchema.PERSONAL_TURN_STATE_KIND),
            null, null, "at_ms DESC, id DESC", "1",
        ).use { c ->
            if (!c.moveToFirst()) return@use null
            mapOf(
                "id" to c.getLong(0), "scopeKey" to c.getString(1), "key" to c.getString(2),
                "value" to c.getString(3), "observedAt" to c.getLong(4),
                "kind" to c.getString(5), "metadata" to c.getString(6),
            )
        }
    }

    fun listPersonalMemories(scopeKey: String?, limit: Int, offset: Int): List<Map<String, Any?>> =
        readable().query(
            "conversation_episodes",
            arrayOf("id", "conv_id", "sender", "body", "at_ms", "intent", "summary"),
            "intent IN (${AutomationDbSchema.MEMORY_KIND_SQL})" +
                if (scopeKey.isNullOrEmpty()) "" else " AND conv_id IN (?, 'owner')",
            if (scopeKey.isNullOrEmpty()) null else arrayOf(scopeKey),
            null, null, "at_ms DESC, id DESC", "${offset.coerceAtLeast(0)},${limit.coerceIn(1, 200)}",
        ).use { c ->
            buildList {
                while (c.moveToNext()) {
                    add(
                        mapOf(
                            "id" to c.getLong(0), "scopeKey" to c.getString(1), "key" to c.getString(2),
                            "value" to c.getString(3), "observedAt" to c.getLong(4),
                            "kind" to c.getString(5), "metadata" to c.getString(6),
                        ),
                    )
                }
            }
        }

    fun deletePersonalMemory(id: Long): Boolean = writable().delete(
        "conversation_episodes",
        "id = ? AND intent IN (${AutomationDbSchema.MEMORY_KIND_SQL})",
        arrayOf(id.toString()),
    ) > 0
}

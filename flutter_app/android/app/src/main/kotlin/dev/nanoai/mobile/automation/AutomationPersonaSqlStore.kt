package dev.nanoai.mobile.automation

import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject

/** Gestión SQL de perfiles de persona (`persona_profiles`) y contactos (`relationship_profiles`). */
internal class AutomationPersonaSqlStore(
    private val readable: () -> SQLiteDatabase,
    private val writable: () -> SQLiteDatabase,
) {
    fun upsertPersona(personaKey: String, displayName: String, factsJson: String): Long {
        if (personaKey.length > 80 || displayName.length > 200 || factsJson.length > AutomationDbSchema.MAX_PERSONA_FACTS) {
            return -1L
        }
        val values = ContentValues().apply {
            put("persona_key", personaKey)
            put("display_name", displayName)
            put("facts_json", factsJson)
            put("created_at_ms", System.currentTimeMillis())
        }
        return writable().insertWithOnConflict("persona_profiles", null, values, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun listPersonas(): List<Map<String, String>> = readable().query(
        "persona_profiles",
        arrayOf("persona_key", "display_name", "facts_json"),
        null, null, null, null, null,
    ).use { c ->
        buildList {
            while (c.moveToNext()) {
                add(mapOf("personaKey" to c.getString(0), "displayName" to c.getString(1), "factsJson" to c.getString(2)))
            }
        }
    }

    fun upsertRelationship(relationshipKey: String, displayName: String, factsJson: String): Long {
        if (relationshipKey.length > 200 || displayName.length > 200 || factsJson.length > AutomationDbSchema.MAX_PERSONA_FACTS) {
            return -1L
        }
        val values = ContentValues().apply {
            put("relationship_key", relationshipKey)
            put("display_name", displayName)
            put("facts_json", factsJson)
            put("updated_at_ms", System.currentTimeMillis())
        }
        return writable().insertWithOnConflict("relationship_profiles", null, values, SQLiteDatabase.CONFLICT_REPLACE)
    }

    fun listRelationships(): List<Map<String, String>> = readable().query(
        "relationship_profiles",
        arrayOf("relationship_key", "display_name", "facts_json"),
        null, null, null, null, null,
    ).use { c ->
        buildList {
            while (c.moveToNext()) {
                add(mapOf("relationshipKey" to c.getString(0), "displayName" to c.getString(1), "factsJson" to c.getString(2)))
            }
        }
    }

    fun deleteRelationship(relationshipKey: String): Boolean {
        if (relationshipKey.length > 200) return false
        return writable().delete("relationship_profiles", "relationship_key = ?", arrayOf(relationshipKey)) > 0
    }

    fun bindRelationshipScope(oldKey: String, newKey: String, conversationId: String): Boolean {
        require(
            oldKey.isNotBlank() && oldKey != "owner" &&
                !oldKey.startsWith("role:") && !oldKey.startsWith("contact:") &&
                oldKey.length <= 200 && newKey.matches(Regex("contact:[a-f0-9]{64}")) &&
                conversationId.isNotBlank() && conversationId.length <= 2000,
        )
        val db = writable()
        db.beginTransaction()
        try {
            require(
                !db.rawQuery("SELECT id FROM relationship_profiles WHERE relationship_key = ?", arrayOf(newKey))
                    .use { it.moveToFirst() },
            ) { "Target already has a profile" }
            val profile = db.rawQuery(
                "SELECT display_name, facts_json FROM relationship_profiles WHERE relationship_key = ?",
                arrayOf(oldKey),
            ).use { c ->
                require(c.moveToFirst()) { "Source profile missing" }
                Pair(c.getString(0), c.getString(1))
            }
            val facts = JSONObject(profile.second).put("conversationId", conversationId)
            require(upsertRelationship(newKey, profile.first, facts.toString()) > 0)
            val example = ContentValues().apply { put("persona_key", newKey) }
            val memory = ContentValues().apply { put("conv_id", newKey) }
            db.update("persona_examples", example, "persona_key = ?", arrayOf(oldKey))
            db.update(
                "conversation_episodes",
                memory,
                "conv_id = ? AND (intent IN (${AutomationDbSchema.MEMORY_KIND_SQL}) OR intent = 'importHistory')",
                arrayOf(oldKey),
            )
            db.delete("relationship_profiles", "relationship_key = ?", arrayOf(oldKey))
            db.setTransactionSuccessful()
            return true
        } finally {
            db.endTransaction()
        }
    }
}

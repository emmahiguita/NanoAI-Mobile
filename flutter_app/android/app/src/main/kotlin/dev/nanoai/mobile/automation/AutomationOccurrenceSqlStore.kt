package dev.nanoai.mobile.automation

import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase

/** Gestión durable de ocurrencias programadas (`scheduled_occurrences`). */
internal class AutomationOccurrenceSqlStore(
    private val readable: () -> SQLiteDatabase,
    private val writable: () -> SQLiteDatabase,
) {
    fun upsertOccurrence(ruleId: String, occurrenceId: String, scheduledAtMs: Long): Boolean {
        val values = ContentValues().apply {
            put("rule_id", ruleId)
            put("occurrence_id", occurrenceId)
            put("scheduled_at_ms", scheduledAtMs)
            put("status", "PENDING")
        }
        return writable().insertWithOnConflict(
            "scheduled_occurrences", null, values, SQLiteDatabase.CONFLICT_IGNORE,
        ) != -1L
    }

    fun claimOccurrence(occurrenceId: String): Boolean {
        val values = ContentValues().apply {
            put("status", "CLAIMED")
            put("claimed_at_ms", System.currentTimeMillis())
        }
        return writable().update(
            "scheduled_occurrences",
            values,
            "occurrence_id = ? AND status IN ('PENDING', 'OUTCOME_UNKNOWN')",
            arrayOf(occurrenceId),
        ) > 0
    }

    fun updateOccurrenceStatus(occurrenceId: String, status: String, reason: String? = null): Boolean {
        val values = ContentValues().apply {
            put("status", status)
            if (reason != null) put("reason", reason)
            if (status == "EXECUTING") put("started_at_ms", System.currentTimeMillis())
            if (status in setOf("SUCCEEDED", "FAILED", "OUTCOME_UNKNOWN", "EXPIRED")) {
                put("finished_at_ms", System.currentTimeMillis())
            }
        }
        return writable().update("scheduled_occurrences", values, "occurrence_id = ?", arrayOf(occurrenceId)) > 0
    }

    fun recoverOccurrences(): List<Map<String, Any>> = readable().query(
        "scheduled_occurrences",
        arrayOf("occurrence_id", "rule_id", "scheduled_at_ms", "status"),
        "status IN ('CLAIMED', 'EXECUTING', 'OUTCOME_UNKNOWN')",
        null, null, null, "scheduled_at_ms ASC",
    ).use { c ->
        buildList {
            while (c.moveToNext()) {
                add(
                    mapOf(
                        "occurrenceId" to c.getString(0),
                        "ruleId" to c.getString(1),
                        "scheduledAtMs" to c.getLong(2),
                        "status" to c.getString(3),
                    ),
                )
            }
        }
    }
}

package dev.nanoai.mobile.automation

import android.content.ContentValues
import android.content.Context
import android.database.sqlite.SQLiteDatabase

/**
 * QUÉ HACE:
 * Cola transaccional persistente y recuperable para eventos de notificación.
 *
 * CÓMO FUNCIONA:
 * Gestiona la máquina de estados `QUEUED → PROCESSING → GENERATED → SENDING → SENT`
 * con leases de 30 s, idempotencia por `eventId` y recuperación tras cierre de proceso.
 * Los mensajes en `GENERATED`, `SEND_UNCERTAIN` o `FAILED_FINAL` corresponden a
 * borradores/eventos creados que aún no han sido entregados.
 *
 * POR QUÉ:
 * Evita pérdida de mensajes o dobles envíos ante reinicios; esquema delegado a [DurableInboxDb] (< 200 líneas).
 */
class DurableInbox(context: Context) {
    private val helper = DurableInboxDb(context.applicationContext)

    @Synchronized
    fun insert(packageName: String, notificationKey: String, postTimeMs: Long): Boolean {
        val db = helper.writableDatabase
        val id = eventId(packageName, notificationKey, postTimeMs)
        val now = System.currentTimeMillis()
        val row = ContentValues().apply {
            put(DurableInboxDb.COL_EVENT_ID, id)
            put(DurableInboxDb.COL_PACKAGE, packageName)
            put(DurableInboxDb.COL_KEY, notificationKey)
            put(DurableInboxDb.COL_POST_TIME, postTimeMs)
            put(DurableInboxDb.COL_STATE, STATE_QUEUED)
            put(DurableInboxDb.COL_ATTEMPTS, 0)
            put(DurableInboxDb.COL_RECEIVED_AT, now)
            put(DurableInboxDb.COL_UPDATED_AT, now)
            put(DurableInboxDb.COL_LEASE_UNTIL, 0L)
        }
        return db.insertWithOnConflict(DurableInboxDb.TABLE, null, row, SQLiteDatabase.CONFLICT_IGNORE) != -1L
    }

    @Synchronized
    fun claim(limit: Int, staleClaimMs: Long): List<DurableInboxEvent> =
        claim(limit, "worker-${System.currentTimeMillis()}", staleClaimMs)

    @Synchronized
    fun claim(
        limit: Int,
        workerId: String = "worker-${System.currentTimeMillis()}",
        leaseDurationMs: Long = LEASE_DURATION_MS,
    ): List<DurableInboxEvent> {
        val db = helper.writableDatabase
        val now = System.currentTimeMillis()
        val leaseUntil = now + leaseDurationMs
        db.beginTransaction()
        try {
            val claimable = db.query(
                DurableInboxDb.TABLE,
                arrayOf(
                    DurableInboxDb.COL_EVENT_ID, DurableInboxDb.COL_PACKAGE,
                    DurableInboxDb.COL_KEY, DurableInboxDb.COL_POST_TIME,
                    DurableInboxDb.COL_RECEIVED_AT, DurableInboxDb.COL_ATTEMPTS,
                    DurableInboxDb.COL_STATE, DurableInboxDb.COL_DRAFT_TEXT,
                ),
                "(${DurableInboxDb.COL_STATE} = ? OR (${DurableInboxDb.COL_STATE} = ? AND ${DurableInboxDb.COL_LEASE_UNTIL} < ?)) AND ${DurableInboxDb.COL_ATTEMPTS} < ?",
                arrayOf(STATE_QUEUED, STATE_PROCESSING, now.toString(), MAX_ATTEMPTS.toString()),
                null, null, "${DurableInboxDb.COL_RECEIVED_AT} ASC", limit.toString(),
            ).use { c ->
                buildList {
                    while (c.moveToNext()) {
                        add(DurableInboxEvent(c.getString(0), c.getString(1), c.getString(2), c.getLong(3), c.getLong(4), c.getInt(5), c.getString(6), c.getString(7)))
                    }
                }
            }
            for (e in claimable) {
                val cv = ContentValues().apply {
                    put(DurableInboxDb.COL_STATE, STATE_PROCESSING)
                    put(DurableInboxDb.COL_WORKER_ID, workerId)
                    put(DurableInboxDb.COL_ATTEMPTS, e.attempts + 1)
                    put(DurableInboxDb.COL_UPDATED_AT, now)
                    put(DurableInboxDb.COL_LEASE_UNTIL, leaseUntil)
                }
                db.update(DurableInboxDb.TABLE, cv, "${DurableInboxDb.COL_EVENT_ID} = ?", arrayOf(e.eventId))
            }
            db.setTransactionSuccessful()
            return claimable
        } finally {
            db.endTransaction()
        }
    }

    @Synchronized
    fun markGenerated(eventId: String, draftText: String) = updateState(eventId, STATE_GENERATED) {
        put(DurableInboxDb.COL_DRAFT_TEXT, draftText)
    }

    @Synchronized fun markSending(eventId: String) = updateState(eventId, STATE_SENDING)
    @Synchronized fun markSent(eventId: String) = updateState(eventId, STATE_SENT)
    @Synchronized fun complete(eventId: String) = markSent(eventId)

    @Synchronized
    fun recordFailure(eventId: String, category: String, message: String?) {
        val db = helper.writableDatabase
        db.beginTransaction()
        try {
            var currentAttempts = 1
            db.query(DurableInboxDb.TABLE, arrayOf(DurableInboxDb.COL_ATTEMPTS), "${DurableInboxDb.COL_EVENT_ID} = ?", arrayOf(eventId), null, null, null).use { c ->
                if (c.moveToFirst()) currentAttempts = c.getInt(0)
            }
            val finalState = if (currentAttempts >= MAX_ATTEMPTS) STATE_FAILED_FINAL else STATE_QUEUED
            val cv = ContentValues().apply {
                put(DurableInboxDb.COL_STATE, finalState)
                put(DurableInboxDb.COL_LAST_ERROR, "$category: ${message ?: "Unknown"}")
                put(DurableInboxDb.COL_LEASE_UNTIL, 0L)
                put(DurableInboxDb.COL_UPDATED_AT, System.currentTimeMillis())
            }
            db.update(DurableInboxDb.TABLE, cv, "${DurableInboxDb.COL_EVENT_ID} = ?", arrayOf(eventId))
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
    }

    @Synchronized
    fun recoverExpiredLeases(now: Long = System.currentTimeMillis()): Int {
        val db = helper.writableDatabase
        var recovered = 0
        db.beginTransaction()
        try {
            val cvQueued = ContentValues().apply {
                put(DurableInboxDb.COL_STATE, STATE_QUEUED)
                put(DurableInboxDb.COL_LEASE_UNTIL, 0L)
                put(DurableInboxDb.COL_UPDATED_AT, now)
            }
            recovered += db.update(
                DurableInboxDb.TABLE, cvQueued,
                "(${DurableInboxDb.COL_STATE} = ? OR ${DurableInboxDb.COL_STATE} = ?) AND ${DurableInboxDb.COL_LEASE_UNTIL} < ? AND ${DurableInboxDb.COL_ATTEMPTS} < ?",
                arrayOf(STATE_PROCESSING, STATE_GENERATED, now.toString(), MAX_ATTEMPTS.toString()),
            )
            val cvUncertain = ContentValues().apply {
                put(DurableInboxDb.COL_STATE, STATE_SEND_UNCERTAIN)
                put(DurableInboxDb.COL_LEASE_UNTIL, 0L)
                put(DurableInboxDb.COL_LAST_ERROR, "CRASH_DURING_SEND: Lease expirado en tránsito de RemoteInput")
                put(DurableInboxDb.COL_UPDATED_AT, now)
            }
            recovered += db.update(DurableInboxDb.TABLE, cvUncertain, "${DurableInboxDb.COL_STATE} = ? AND ${DurableInboxDb.COL_LEASE_UNTIL} < ?", arrayOf(STATE_SENDING, now.toString()))
            db.setTransactionSuccessful()
        } finally {
            db.endTransaction()
        }
        return recovered
    }

    @Synchronized
    fun isAlreadySent(eventId: String): Boolean = helper.readableDatabase.query(
        DurableInboxDb.TABLE, arrayOf(DurableInboxDb.COL_STATE),
        "${DurableInboxDb.COL_EVENT_ID} = ? AND ${DurableInboxDb.COL_STATE} = ?",
        arrayOf(eventId, STATE_SENT), null, null, null,
    ).use { it.moveToFirst() }

    /** Incluye STATE_GENERATED para no subestimar mensajes creados pero aún no enviados. */
    @Synchronized
    fun pendingCount(): Int = helper.readableDatabase.query(
        DurableInboxDb.TABLE, arrayOf("COUNT(*)"),
        "${DurableInboxDb.COL_STATE} IN (?, ?, ?)",
        arrayOf(STATE_QUEUED, STATE_PROCESSING, STATE_GENERATED), null, null, null,
    ).use { c -> if (c.moveToFirst()) c.getInt(0) else 0 }

    @Synchronized
    fun cleanup(maxAgeMs: Long = 86_400_000L): Int = helper.writableDatabase.delete(
        DurableInboxDb.TABLE,
        "${DurableInboxDb.COL_STATE} IN (?, ?) OR ${DurableInboxDb.COL_RECEIVED_AT} < ?",
        arrayOf(STATE_SENT, STATE_FAILED_FINAL, (System.currentTimeMillis() - maxAgeMs).toString()),
    )

    private fun updateState(eventId: String, state: String, extra: ContentValues.() -> Unit = {}) {
        val cv = ContentValues().apply {
            put(DurableInboxDb.COL_STATE, state)
            put(DurableInboxDb.COL_UPDATED_AT, System.currentTimeMillis())
            extra()
        }
        helper.writableDatabase.update(DurableInboxDb.TABLE, cv, "${DurableInboxDb.COL_EVENT_ID} = ?", arrayOf(eventId))
    }

    companion object {
        const val STATE_QUEUED = DurableInboxDb.STATE_QUEUED
        const val STATE_PROCESSING = DurableInboxDb.STATE_PROCESSING
        const val STATE_GENERATED = DurableInboxDb.STATE_GENERATED
        const val STATE_SENDING = DurableInboxDb.STATE_SENDING
        const val STATE_SEND_UNCERTAIN = DurableInboxDb.STATE_SEND_UNCERTAIN
        const val STATE_SENT = DurableInboxDb.STATE_SENT
        const val STATE_FAILED_FINAL = DurableInboxDb.STATE_FAILED_FINAL
        const val LEASE_DURATION_MS = DurableInboxDb.LEASE_DURATION_MS
        const val MAX_ATTEMPTS = DurableInboxDb.MAX_ATTEMPTS
        fun eventId(packageName: String, notificationKey: String, postTimeMs: Long): String =
            DurableInboxDb.eventId(packageName, notificationKey, postTimeMs)
    }
}

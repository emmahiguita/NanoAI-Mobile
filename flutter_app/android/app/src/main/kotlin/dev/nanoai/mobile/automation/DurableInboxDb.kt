package dev.nanoai.mobile.automation

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper
import java.security.MessageDigest

/**
 * QUÉ HACE:
 * Define el esquema SQLite, índices, constantes de estado y helper de apertura
 * para la cola durable [DurableInbox].
 *
 * CÓMO FUNCIONA:
 * Administra la tabla `inbox_events` (v2) con columnas para estado de ciclo de
 * vida (`QUEUED`, `PROCESSING`, `GENERATED`, `SENDING`, `SEND_UNCERTAIN`, `SENT`,
 * `FAILED_FINAL`), lease temporal y borrador generado (`draft_text`).
 *
 * POR QUÉ:
 * Aplica SRP separando el DDL/migración SQLite de la lógica transaccional de
 * [DurableInbox] para mantener ambos archivos por debajo de 200 líneas.
 */
data class DurableInboxEvent(
    val eventId: String,
    val packageName: String,
    val notificationKey: String,
    val postTimeMs: Long,
    val receivedAtMs: Long,
    val attempts: Int = 0,
    val state: String = DurableInboxDb.STATE_QUEUED,
    val generatedText: String? = null,
)

internal class DurableInboxDb(context: Context) :
    SQLiteOpenHelper(context, DB_NAME, null, DB_VERSION) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            """
            CREATE TABLE $TABLE (
                $COL_EVENT_ID TEXT PRIMARY KEY,
                $COL_PACKAGE TEXT NOT NULL,
                $COL_KEY TEXT NOT NULL,
                $COL_POST_TIME INTEGER NOT NULL,
                $COL_STATE TEXT NOT NULL,
                $COL_ATTEMPTS INTEGER NOT NULL DEFAULT 0,
                $COL_WORKER_ID TEXT,
                $COL_LEASE_UNTIL INTEGER NOT NULL DEFAULT 0,
                $COL_DRAFT_TEXT TEXT,
                $COL_LAST_ERROR TEXT,
                $COL_RECEIVED_AT INTEGER NOT NULL,
                $COL_UPDATED_AT INTEGER NOT NULL
            )
            """.trimIndent(),
        )
        db.execSQL("CREATE INDEX idx_inbox_state ON $TABLE ($COL_STATE, $COL_RECEIVED_AT)")
        db.execSQL("CREATE INDEX idx_inbox_lease ON $TABLE ($COL_LEASE_UNTIL, $COL_ATTEMPTS)")
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) {
            db.execSQL("ALTER TABLE $TABLE ADD COLUMN $COL_ATTEMPTS INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE $TABLE ADD COLUMN $COL_WORKER_ID TEXT")
            db.execSQL("ALTER TABLE $TABLE ADD COLUMN $COL_LEASE_UNTIL INTEGER NOT NULL DEFAULT 0")
            db.execSQL("ALTER TABLE $TABLE ADD COLUMN $COL_DRAFT_TEXT TEXT")
            db.execSQL("ALTER TABLE $TABLE ADD COLUMN $COL_LAST_ERROR TEXT")
            db.execSQL("CREATE INDEX IF NOT EXISTS idx_inbox_lease ON $TABLE ($COL_LEASE_UNTIL, $COL_ATTEMPTS)")
        }
    }

    companion object {
        const val DB_NAME = "nano_automation.db"
        const val DB_VERSION = 2
        const val TABLE = "inbox_events"

        const val COL_EVENT_ID = "event_id"
        const val COL_PACKAGE = "package_name"
        const val COL_KEY = "notification_key"
        const val COL_POST_TIME = "post_time"
        const val COL_STATE = "state"
        const val COL_ATTEMPTS = "attempts"
        const val COL_WORKER_ID = "worker_id"
        const val COL_LEASE_UNTIL = "lease_until"
        const val COL_DRAFT_TEXT = "draft_text"
        const val COL_LAST_ERROR = "last_error"
        const val COL_RECEIVED_AT = "received_at"
        const val COL_UPDATED_AT = "updated_at"

        const val STATE_QUEUED = "QUEUED"
        const val STATE_PROCESSING = "PROCESSING"
        const val STATE_GENERATED = "GENERATED"
        const val STATE_SENDING = "SENDING"
        const val STATE_SEND_UNCERTAIN = "SEND_UNCERTAIN"
        const val STATE_SENT = "SENT"
        const val STATE_FAILED_FINAL = "FAILED_FINAL"

        const val LEASE_DURATION_MS = 30_000L
        const val MAX_ATTEMPTS = 3

        fun eventId(packageName: String, notificationKey: String, postTimeMs: Long): String {
            val raw = "$packageName|$notificationKey|$postTimeMs"
            val digest = MessageDigest.getInstance("SHA-256")
                .digest(raw.toByteArray(Charsets.UTF_8))
            return digest.take(12).joinToString("") { "%02x".format(it) }
        }
    }
}

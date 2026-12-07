package dev.nanoai.mobile.automation

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.database.sqlite.SQLiteOpenHelper

/** Esquema SQLite, whitelists y helper de migración para [AutomationStoreDb]. */
internal object AutomationDbSchema {
    const val DB_NAME = "nano_automation_store.db"
    const val DB_VERSION = 9
    const val TABLE = "store_sections"
    const val COL_KEY = "section_key"
    const val COL_DATA = "data"
    const val MAX_SECTION_CHARS = 2_000_000
    const val MAX_PERSONA_FACTS = 20_000
    const val MAX_EXAMPLE_CHARS = 2_000
    const val MAX_EVENT_DETAIL = 400
    const val PERSONAL_TURN_STATE_KIND = "personalTurnState"
    const val PERSONAL_TURN_STATE_KEY = "turnState"

    val MEMORY_KINDS = setOf(
        "stablePreference", "stableRelationshipFact", "businessFact",
        "episodicMemory", "temporaryFact", "stylePreference",
    )
    val MEMORY_KIND_SQL = MEMORY_KINDS.joinToString(",") { "'$it'" }

    private const val COMPACT_TONE_SQL =
        "REPLACE(REPLACE(REPLACE(REPLACE(e.tone_json, ' ', ''), char(9), ''), char(10), ''), char(13), '')"
    const val RETRIEVABLE_EXAMPLE_SQL =
        "$COMPACT_TONE_SQL NOT LIKE '%\"enabled\":\"false\"%' AND " +
            "$COMPACT_TONE_SQL NOT LIKE '%\"enabled\":false%' AND " +
            "lower(e.source) NOT LIKE '%nano%' AND lower(e.source) NOT LIKE '%assistant%' AND lower(e.source) != 'generated' AND " +
            "(e.source = 'manual' OR $COMPACT_TONE_SQL LIKE '%\"ownerVerified\":\"true\"%' OR " +
            "$COMPACT_TONE_SQL LIKE '%\"kind\":\"template\"%')"

    const val EVENTS_DDL =
        "CREATE TABLE IF NOT EXISTS pipeline_events (" +
            "id INTEGER PRIMARY KEY AUTOINCREMENT, at_ms INTEGER NOT NULL, " +
            "conv_id TEXT NOT NULL DEFAULT '', kind TEXT NOT NULL, detail TEXT NOT NULL DEFAULT '')"

    const val OCCURRENCES_DDL =
        "CREATE TABLE IF NOT EXISTS scheduled_occurrences (" +
            "id INTEGER PRIMARY KEY AUTOINCREMENT, rule_id TEXT NOT NULL, " +
            "occurrence_id TEXT NOT NULL UNIQUE, scheduled_at_ms INTEGER NOT NULL, " +
            "claimed_at_ms INTEGER, started_at_ms INTEGER, finished_at_ms INTEGER, " +
            "status TEXT NOT NULL, attempt INTEGER NOT NULL DEFAULT 0, reason TEXT)"

    val PERSONA_DDL_STATEMENTS = listOf(
        "CREATE TABLE IF NOT EXISTS persona_profiles (" +
            "id INTEGER PRIMARY KEY AUTOINCREMENT, persona_key TEXT NOT NULL UNIQUE, " +
            "display_name TEXT NOT NULL DEFAULT '', facts_json TEXT NOT NULL DEFAULT '{}', created_at_ms INTEGER NOT NULL)",
        "CREATE TABLE IF NOT EXISTS relationship_profiles (" +
            "id INTEGER PRIMARY KEY AUTOINCREMENT, relationship_key TEXT NOT NULL UNIQUE, " +
            "display_name TEXT NOT NULL DEFAULT '', facts_json TEXT NOT NULL DEFAULT '{}', updated_at_ms INTEGER NOT NULL)",
        "CREATE TABLE IF NOT EXISTS persona_examples (" +
            "id INTEGER PRIMARY KEY AUTOINCREMENT, persona_key TEXT NOT NULL, body TEXT NOT NULL, " +
            "incoming_text TEXT NOT NULL DEFAULT '', tone_json TEXT NOT NULL DEFAULT '{}', " +
            "source TEXT NOT NULL DEFAULT '', created_at_ms INTEGER NOT NULL)",
        "CREATE TABLE IF NOT EXISTS conversation_episodes (" +
            "id INTEGER PRIMARY KEY AUTOINCREMENT, conv_id TEXT NOT NULL, sender TEXT NOT NULL DEFAULT '', " +
            "body TEXT NOT NULL, at_ms INTEGER NOT NULL, intent TEXT NOT NULL DEFAULT '', summary TEXT NOT NULL DEFAULT '')",
        "CREATE INDEX IF NOT EXISTS persona_examples_scope_id ON persona_examples(persona_key, id)",
        "CREATE INDEX IF NOT EXISTS conversation_episodes_scope_type_time ON conversation_episodes(conv_id, intent, at_ms)",
        "CREATE INDEX IF NOT EXISTS conversation_episodes_type_sender ON conversation_episodes(intent, sender)",
    )

    const val FTS_DDL =
        "CREATE VIRTUAL TABLE IF NOT EXISTS persona_examples_fts USING fts4(incoming_text, body, content='persona_examples')"
    const val FTS_TRIGGER_AI =
        "CREATE TRIGGER IF NOT EXISTS persona_examples_ai AFTER INSERT ON persona_examples BEGIN " +
            "INSERT INTO persona_examples_fts(docid, incoming_text, body) VALUES (new.id, new.incoming_text, new.body); END"
    const val FTS_TRIGGER_BD =
        "CREATE TRIGGER IF NOT EXISTS persona_examples_bd BEFORE DELETE ON persona_examples BEGIN " +
            "DELETE FROM persona_examples_fts WHERE docid = old.id; END"
    const val FTS_TRIGGER_BU =
        "CREATE TRIGGER IF NOT EXISTS persona_examples_bu BEFORE UPDATE ON persona_examples BEGIN " +
            "DELETE FROM persona_examples_fts WHERE docid = old.id; END"
    const val FTS_TRIGGER_AU =
        "CREATE TRIGGER IF NOT EXISTS persona_examples_au AFTER UPDATE ON persona_examples BEGIN " +
            "INSERT INTO persona_examples_fts(docid, incoming_text, body) VALUES (new.id, new.incoming_text, new.body); END"

    val VALID_SECTIONS = setOf(
        "owl_exports_v1", "owl_qa_scenarios_v1", "owl_qa_runs_v1",
        "flow_scan_suites_v1", "flow_scan_runs_v1",
        "dedupe", "rate", "memory", "business", "tone", "convstate",
        "ownership", "pending_replies", "automation.pending_replies",
        "conversation_hub_state", "business_durable_inbox", "business_durable_outbox",
        "burst_shadow_v1", "automation_action_history_v1",
    )

    val VALID_EVENT_KINDS = setOf("received", "terminal", "echo")
}

/** Helper SQLiteOpenHelper para la base única `nano_automation_store.db`. */
internal class AutomationStoreOpenHelper(context: Context) :
    SQLiteOpenHelper(context, AutomationDbSchema.DB_NAME, null, AutomationDbSchema.DB_VERSION) {

    override fun onCreate(db: SQLiteDatabase) {
        db.execSQL(
            "CREATE TABLE ${AutomationDbSchema.TABLE} (" +
                "${AutomationDbSchema.COL_KEY} TEXT PRIMARY KEY, " +
                "${AutomationDbSchema.COL_DATA} TEXT NOT NULL)",
        )
        ensureAuxTables(db)
        ensureFts(db)
    }

    override fun onOpen(db: SQLiteDatabase) {
        super.onOpen(db)
        ensureAuxTables(db)
        db.execSQL(AutomationDbSchema.FTS_DDL)
    }

    override fun onUpgrade(db: SQLiteDatabase, oldVersion: Int, newVersion: Int) {
        if (oldVersion < 2) db.execSQL(AutomationDbSchema.EVENTS_DDL)
        if (oldVersion < 8) db.execSQL(AutomationDbSchema.OCCURRENCES_DDL)
        if (oldVersion < 9) ConversationSqlStore.ensureSchema(db)
        CanonicalMessageSqlStore.ensureSchema(db)
        for (ddl in AutomationDbSchema.PERSONA_DDL_STATEMENTS) db.execSQL(ddl)
        val hasIncoming = db.rawQuery("PRAGMA table_info(persona_examples)", null).use { c ->
            var found = false
            while (c.moveToNext()) if (c.getString(1) == "incoming_text") found = true
            found
        }
        if (!hasIncoming) {
            db.execSQL("ALTER TABLE persona_examples ADD COLUMN incoming_text TEXT NOT NULL DEFAULT ''")
        }
        if (oldVersion < 6) {
            dropFtsTriggers(db)
            db.execSQL("DROP TABLE IF EXISTS persona_examples_fts")
        }
        ensureFts(db)
    }

    private fun ensureAuxTables(db: SQLiteDatabase) {
        db.execSQL(AutomationDbSchema.EVENTS_DDL)
        db.execSQL(AutomationDbSchema.OCCURRENCES_DDL)
        for (ddl in AutomationDbSchema.PERSONA_DDL_STATEMENTS) db.execSQL(ddl)
        ConversationSqlStore.ensureSchema(db)
        CanonicalMessageSqlStore.ensureSchema(db)
        NotificationHistorySqlStore.ensureSchema(db)
    }

    private fun dropFtsTriggers(db: SQLiteDatabase) {
        for (name in listOf(
            "persona_examples_ai", "persona_examples_ad",
            "persona_examples_au", "persona_examples_bd", "persona_examples_bu",
        )) {
            db.execSQL("DROP TRIGGER IF EXISTS $name")
        }
    }

    private fun ensureFts(db: SQLiteDatabase) {
        db.execSQL(AutomationDbSchema.FTS_DDL)
        dropFtsTriggers(db)
        db.execSQL(AutomationDbSchema.FTS_TRIGGER_BD)
        db.execSQL(AutomationDbSchema.FTS_TRIGGER_BU)
        db.execSQL(AutomationDbSchema.FTS_TRIGGER_AI)
        db.execSQL(AutomationDbSchema.FTS_TRIGGER_AU)
        db.execSQL("INSERT INTO persona_examples_fts(persona_examples_fts) VALUES('rebuild')")
    }
}

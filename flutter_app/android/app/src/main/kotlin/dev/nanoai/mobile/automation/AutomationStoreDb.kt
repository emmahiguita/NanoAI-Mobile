package dev.nanoai.mobile.automation

import android.content.Context
import org.json.JSONObject

/**
 * Facade durable de automatización sobre `nano_automation_store.db`.
 *
 * Mantiene la serialización `@Synchronized` por proceso y delega cada dominio
 * a stores SQL especializados (< 200 líneas cada uno).
 */
class AutomationStoreDb(context: Context) {
    private val helper = AutomationStoreOpenHelper(context.applicationContext)
    private val readable = { helper.readableDatabase }
    private val writable = { helper.writableDatabase }

    private val conversations by lazy { ConversationSqlStore(readable, writable) }
    private val canonicalMessages by lazy { CanonicalMessageSqlStore(readable, writable) }
    private val notificationHistory by lazy { NotificationHistorySqlStore(readable, writable) }
    private val sections by lazy { AutomationSectionSqlStore(readable, writable) }
    private val personas by lazy { AutomationPersonaSqlStore(readable, writable) }
    private val examples by lazy { AutomationExampleSqlStore(readable, writable) }
    private val memories by lazy { AutomationMemorySqlStore(readable, writable) }
    private val imports by lazy { AutomationImportSqlStore(readable, writable, examples, memories) }
    private val occurrences by lazy { AutomationOccurrenceSqlStore(readable, writable) }

    @Synchronized fun loadAll(): Map<String, String> = sections.loadAll()
    @Synchronized fun section(key: String): String? = sections.section(key)
    @Synchronized fun putSection(key: String, json: String): Boolean = sections.putSection(key, json)
    @Synchronized fun deleteSection(key: String) = sections.deleteSection(key)
    @Synchronized fun appendEvent(convId: String, kind: String, detail: String): Boolean = sections.appendEvent(convId, kind, detail)

    @Synchronized fun listConversationAssignments(): List<Map<String, Any>> = conversations.listAssignments()
    @Synchronized fun assignConversation(
        addressKey: String, scopeId: String, ownerId: String, agentId: String, previousAgentId: String?,
        channel: String, appPackage: String, channelAccountId: String, conversationId: String,
        assignedAtMs: Long, reason: String, minimalContext: String,
    ): Boolean = conversations.assign(
        addressKey, scopeId, ownerId, agentId, previousAgentId, channel, appPackage,
        channelAccountId, conversationId, assignedAtMs, reason, minimalContext,
    )

    @Synchronized fun appendConversationMessage(
        scopeId: String, eventId: String, direction: String, deliveryState: String,
        sender: String, body: String, atMs: Long, ruleId: String,
    ): Boolean = conversations.appendMessage(scopeId, eventId, direction, deliveryState, sender, body, atMs, ruleId)

    @Synchronized fun putConversationDialogueState(scopeId: String, stateJson: String, updatedAtMs: Long): Boolean =
        conversations.putDialogueState(scopeId, stateJson, updatedAtMs)

    @Synchronized fun listConversationMessages(scopeId: String, limit: Int): List<Map<String, Any>> =
        conversations.listMessages(scopeId, limit)

    @Synchronized fun upsertCanonicalMessage(row: Map<String, Any?>): Boolean = canonicalMessages.upsert(row)
    @Synchronized fun listCanonicalMessages(conversationId: String, limit: Int): List<Map<String, Any>> =
        canonicalMessages.list(conversationId, limit)

    @Synchronized fun recordConversationCoverage(conversationId: String, provider: String, fromMs: Long, toMs: Long, gapBefore: Boolean): Boolean =
        canonicalMessages.recordCoverage(conversationId, provider, fromMs, toMs, gapBefore)

    @Synchronized fun listConversationCoverage(conversationId: String): List<Map<String, Any>> =
        canonicalMessages.coverage(conversationId)

    internal fun getCanonicalStore(): CanonicalMessageSqlStore = canonicalMessages

    @Synchronized fun getSyncCursor(stream: String): Map<String, Any> =
        CanonicalMcpDeltaSync.getCursor(helper.readableDatabase, stream)

    @Synchronized fun applyMcpDeltaBatch(
        stream: String, nextCursor: Long, snapshotSeq: Long, rows: List<Map<String, Any?>>,
    ): Map<String, Any> = CanonicalMcpDeltaSync.applyBatch(
        helper.writableDatabase, canonicalMessages, stream, nextCursor, snapshotSeq, rows,
    )

    @Synchronized fun listPendingConversations(lookbackMs: Long, limit: Int): List<Map<String, Any>> =
        CanonicalMcpDeltaSync.listPendingConversations(helper.readableDatabase, lookbackMs, limit)

    @Synchronized fun appendWebCanonicalMessages(account: String, chat: String, alias: String, rows: List<Map<String, Any?>>) =
        sections.appendWebCanonicalMessages(canonicalMessages, account, chat, alias, rows)

    @Synchronized fun pageCanonicalMessages(
        conversationIds: List<String>, provider: String?, beforeMs: Long?, beforeId: String?, limit: Int = 200,
    ): Map<String, Any> = canonicalMessages.page(conversationIds, provider, beforeMs, beforeId, limit)

    @Synchronized fun migrateWebHistory(context: Context) =
        canonicalMessages.migrateFromWebHistoryDb(context, helper.writableDatabase)

    @Synchronized internal fun appendNotificationHistory(events: List<NotificationHistoryEvent>) =
        notificationHistory.append(events)

    @Synchronized fun listNotificationConversations(limit: Int): List<Map<String, Any?>> =
        notificationHistory.listConversations(limit)

    @Synchronized fun listNotificationMessages(historyId: String, limit: Int): List<Map<String, Any?>> =
        notificationHistory.listMessages(historyId, limit)

    @Synchronized fun clearConversationData(scopeId: String, memoryJson: String): Boolean =
        ConversationCleanupSql.clear(
            helper.writableDatabase, scopeId, memoryJson,
            AutomationDbSchema.TABLE, AutomationDbSchema.COL_KEY, AutomationDbSchema.COL_DATA,
        )

    @Synchronized fun upsertPersona(personaKey: String, displayName: String, factsJson: String): Long =
        personas.upsertPersona(personaKey, displayName, factsJson)

    @Synchronized fun listPersonas(): List<Map<String, String>> = personas.listPersonas()
    @Synchronized fun upsertRelationship(relationshipKey: String, displayName: String, factsJson: String): Long =
        personas.upsertRelationship(relationshipKey, displayName, factsJson)

    @Synchronized fun listRelationships(): List<Map<String, String>> = personas.listRelationships()
    @Synchronized fun deleteRelationship(relationshipKey: String): Boolean = personas.deleteRelationship(relationshipKey)
    @Synchronized fun bindRelationshipScope(oldKey: String, newKey: String, conversationId: String): Boolean =
        personas.bindRelationshipScope(oldKey, newKey, conversationId)

    @Synchronized fun addExample(personaKey: String, body: String, toneJson: String, source: String, incomingText: String = ""): Long =
        examples.addExample(personaKey, body, toneJson, source, incomingText)

    @Synchronized fun listExamples(limit: Int = 200, offset: Int = 0, scopeKey: String? = null): List<Map<String, String>> =
        examples.listExamples(limit, offset, scopeKey)

    @Synchronized fun deleteExample(id: Long): Boolean = examples.deleteExample(id)
    @Synchronized fun updateExample(id: Long, body: String, incoming: String, toneJson: String, scopeKey: String? = null): Boolean =
        examples.updateExample(id, body, incoming, toneJson, scopeKey)

    @Synchronized fun searchExamples(query: String, limit: Int, scopeKey: String = "owner", roleKey: String = "role:personal"): List<Map<String, String>> =
        examples.searchExamples(query, limit, scopeKey, roleKey)

    @Synchronized fun savePersonalMemory(row: JSONObject): Long = memories.savePersonalMemory(row)
    @Synchronized fun upsertPersonalTurnState(scope: String, value: String, observedAt: Long): Long =
        memories.upsertPersonalTurnState(scope, value, observedAt)

    @Synchronized fun getPersonalTurnState(scope: String): Map<String, Any?>? = memories.getPersonalTurnState(scope)
    @Synchronized fun listPersonalMemories(scopeKey: String?, limit: Int, offset: Int): List<Map<String, Any?>> =
        memories.listPersonalMemories(scopeKey, limit, offset)

    @Synchronized fun deletePersonalMemory(id: Long): Boolean = memories.deletePersonalMemory(id)
    @Synchronized fun importPersonalization(payload: String): Map<String, Any> = imports.importPersonalization(payload)
    @Synchronized fun deleteImportBatch(batch: String): Int = imports.deleteImportBatch(batch)
    @Synchronized fun personalizationSummary(): Map<String, Any> = imports.personalizationSummary()
    @Synchronized fun importHistory(id: Long): String? = imports.importHistory(id)

    @Synchronized fun upsertOccurrence(ruleId: String, occurrenceId: String, scheduledAtMs: Long): Boolean =
        occurrences.upsertOccurrence(ruleId, occurrenceId, scheduledAtMs)

    @Synchronized fun claimOccurrence(occurrenceId: String): Boolean = occurrences.claimOccurrence(occurrenceId)
    @Synchronized fun updateOccurrenceStatus(occurrenceId: String, status: String, reason: String? = null): Boolean =
        occurrences.updateOccurrenceStatus(occurrenceId, status, reason)

    @Synchronized fun recoverOccurrences(): List<Map<String, Any>> = occurrences.recoverOccurrences()
}

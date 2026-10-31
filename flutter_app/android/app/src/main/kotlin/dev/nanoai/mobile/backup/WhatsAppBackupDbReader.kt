package dev.nanoai.mobile.backup

import android.database.sqlite.SQLiteDatabase
import dev.nanoai.mobile.automation.CanonicalMessageSqlStore
import java.io.File
import java.security.MessageDigest

/**
 * QUÉ HACE:
 * Lee la base de datos SQLite 'msgstore.db' de WhatsApp en modo sólo lectura e ingesta los mensajes
 * en el almacén canónico [CanonicalMessageSqlStore] con proveedor 'whatsapp_backup'.
 *
 * CÓMO FUNCIONA:
 * - Resuelve el mapeo de JIDs y chats (tablas jid y chat).
 * - Extrae mensajes históricos con key_id inmutable, dirección, remitente, texto y timestamp.
 * - Inserta mediante upsert idempotente y registra la cobertura temporal verificada en SQLite.
 *
 * POR QUÉ:
 * Permite acceder a meses de historial previo sin Root ni colisiones con mensajes en vivo (< 180 líneas).
 */
internal object WhatsAppBackupDbReader {
    private const val BATCH_SIZE = 500

    fun importDatabase(
        sqliteFile: File,
        canonicalStore: CanonicalMessageSqlStore,
        onProgress: (importedCount: Int) -> Unit,
    ): Int {
        var totalImported = 0
        SQLiteDatabase.openDatabase(
            sqliteFile.absolutePath,
            null,
            SQLiteDatabase.OPEN_READONLY,
        ).use { db ->
            val jidMap = loadJidMap(db)
            val chatMap = loadChatMap(db, jidMap)

            val query = "SELECT key_id, chat_row_id, from_me, timestamp, text_data FROM message WHERE text_data IS NOT NULL AND text_data != '' ORDER BY timestamp ASC"
            db.rawQuery(query, null).use { cursor ->
                val keyIdCol = cursor.getColumnIndex("key_id")
                val chatRowIdCol = cursor.getColumnIndex("chat_row_id")
                val fromMeCol = cursor.getColumnIndex("from_me")
                val tsCol = cursor.getColumnIndex("timestamp")
                val textCol = cursor.getColumnIndex("text_data")

                val coverageMap = mutableMapOf<String, Pair<Long, Long>>() // convId -> (minTs, maxTs)

                while (cursor.moveToNext()) {
                    val keyId = if (keyIdCol >= 0) cursor.getString(keyIdCol).orEmpty() else ""
                    val chatRowId = if (chatRowIdCol >= 0) cursor.getLong(chatRowIdCol) else 0L
                    val fromMe = if (fromMeCol >= 0) cursor.getInt(fromMeCol) == 1 else false
                    val timestamp = if (tsCol >= 0) cursor.getLong(tsCol) else 0L
                    val body = if (textCol >= 0) cursor.getString(textCol).orEmpty() else ""

                    if (keyId.isBlank() || body.isBlank() || timestamp <= 0L) continue

                    val conversationId = chatMap[chatRowId] ?: "whatsapp:unknown"
                    val sender = if (fromMe) "Yo" else conversationId.removePrefix("whatsapp:")
                    val fingerprint = computeFingerprint(conversationId, sender, body, timestamp)

                    val row = mapOf<String, Any?>(
                        "id" to "backup-$keyId",
                        "conversationId" to conversationId,
                        "provider" to "whatsapp_backup",
                        "providerMessageId" to keyId,
                        "direction" to if (fromMe) "outbound" else "inbound",
                        "sender" to sender,
                        "body" to body,
                        "mediaType" to "",
                        "mediaUri" to "",
                        "occurredAtMs" to timestamp,
                        "observedAtMs" to System.currentTimeMillis(),
                        "deliveryState" to "delivered",
                        "fingerprint" to fingerprint,
                        "rawMetadata" to "{\"source\":\"whatsapp_backup\",\"key_id\":\"$keyId\"}",
                    )

                    val inserted = canonicalStore.upsert(row)
                    if (inserted) {
                        totalImported++
                        val currentRange = coverageMap[conversationId]
                        if (currentRange == null) {
                            coverageMap[conversationId] = Pair(timestamp, timestamp)
                        } else {
                            coverageMap[conversationId] = Pair(
                                minOf(currentRange.first, timestamp),
                                maxOf(currentRange.second, timestamp),
                            )
                        }
                    }

                    if (totalImported % BATCH_SIZE == 0) {
                        onProgress(totalImported)
                    }
                }

                // Registrar cobertura temporal honesta por conversación
                for ((convId, range) in coverageMap) {
                    canonicalStore.recordCoverage(
                        conversationId = convId,
                        provider = "whatsapp_backup",
                        fromMs = range.first,
                        toMs = range.second,
                        // Una copia no prueba que no falten mensajes anteriores.
                        gapBefore = true,
                    )
                }
            }
        }
        onProgress(totalImported)
        return totalImported
    }

    private fun loadJidMap(db: SQLiteDatabase): Map<Long, String> {
        val map = mutableMapOf<Long, String>()
        try {
            db.rawQuery("SELECT _id, raw_string FROM jid", null).use { c ->
                val idCol = c.getColumnIndex("_id")
                val strCol = c.getColumnIndex("raw_string")
                while (c.moveToNext()) {
                    if (idCol >= 0 && strCol >= 0) {
                        map[c.getLong(idCol)] = c.getString(strCol).orEmpty()
                    }
                }
            }
        } catch (_: Exception) {}
        return map
    }

    private fun loadChatMap(db: SQLiteDatabase, jidMap: Map<Long, String>): Map<Long, String> {
        val map = mutableMapOf<Long, String>()
        try {
            db.rawQuery("SELECT _id, jid_row_id FROM chat", null).use { c ->
                val idCol = c.getColumnIndex("_id")
                val jidRowCol = c.getColumnIndex("jid_row_id")
                while (c.moveToNext()) {
                    if (idCol >= 0 && jidRowCol >= 0) {
                        val jidRowId = c.getLong(jidRowCol)
                        val rawJid = jidMap[jidRowId] ?: ""
                        if (rawJid.isNotBlank()) {
                            val cleanPhone = rawJid.substringBefore("@")
                            map[c.getLong(idCol)] = "whatsapp:$cleanPhone"
                        }
                    }
                }
            }
        } catch (_: Exception) {}
        return map
    }

    private fun computeFingerprint(conversationId: String, sender: String, body: String, atMs: Long): String {
        val raw = "$conversationId|$sender|$body|$atMs"
        val md = MessageDigest.getInstance("SHA-256")
        return md.digest(raw.toByteArray(Charsets.UTF_8)).joinToString("") { "%02x".format(it) }
    }
}

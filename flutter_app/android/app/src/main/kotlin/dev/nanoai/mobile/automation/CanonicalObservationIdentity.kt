package dev.nanoai.mobile.automation

import android.content.ContentValues
import android.database.sqlite.SQLiteDatabase

/** Correlación estricta: conserva cada fuente y cada repetición legítima.
 * Un texto parecido dentro de una ventana no prueba identidad del mensaje. */
internal object CanonicalObservationIdentity {
    fun exists(
        db: SQLiteDatabase, conversationId: String, provider: String,
        direction: String, sender: String, body: String, atMs: Long,
    ): Boolean {
        // Los proveedores con IDs reales se reconcilian por ese ID, nunca aquí.
        if (provider != "android_notification" || direction != "inbound" ||
            atMs <= 0L || body.isBlank()) return false
        return db.rawQuery(
            "SELECT 1 FROM canonical_messages WHERE conversation_id=? AND provider=? " +
                "AND direction=? AND sender=? AND body=? AND occurred_at_ms=? LIMIT 1",
            arrayOf(conversationId, provider, direction, sender, body, atMs.toString()),
        ).use { it.moveToFirst() }
    }

    /** Refresca la fila de su propia fuente, sin mezclar proveedores. */
    fun promoteNotificationIfPresent(db: SQLiteDatabase, values: ContentValues): Boolean {
        val provider = values.getAsString("provider").orEmpty()
        if (provider == "android_notification") return reconcileAndroidObservation(db, values)
        if (provider != "whatsapp_mcp" && provider != "meta_cloud") return false
        val providerId = values.getAsString("provider_message_id").orEmpty()
        val conversation = values.getAsString("conversation_id").orEmpty()
        if (providerId.isBlank() || conversation.isBlank()) return false
        val update = ContentValues(values).apply { remove("canonical_id") }
        return db.update("canonical_messages", update,
            "provider=? AND conversation_id=? AND provider_message_id=?",
            arrayOf(provider, conversation, providerId)) > 0
    }

    /** Un replay del panel puede llegar después del espejo SQL del mismo mensaje. */
    private fun reconcileAndroidObservation(db: SQLiteDatabase, values: ContentValues): Boolean {
        val providerId = values.getAsString("provider_message_id").orEmpty()
        val conversation = values.getAsString("conversation_id").orEmpty()
        if (!providerId.startsWith("android:") || conversation.isBlank()) return false
        val mediaUri = values.getAsString("media_uri").orEmpty()
        val update = ContentValues(values).apply { remove("canonical_id") }
        val source = "provider='android_notification' AND conversation_id=?"
        if (mediaUri.isNotBlank() && db.update(
                "canonical_messages", update, "$source AND provider_message_id=? AND media_uri=''",
                arrayOf(conversation, providerId),
            ) > 0) return true
        if (values.getAsString("direction") != "inbound" ||
            values.getAsString("body").isNullOrBlank() || values.getAsLong("occurred_at_ms") <= 0L
        ) return false
        // Solo un espejo evt: inequívoco con mismo instante, autor y texto exactos.
        // IGNORE respeta la fila de la fuente si otro escritor ya la insertó.
        return db.updateWithOnConflict(
            "canonical_messages", update,
            "id = (SELECT MIN(id) FROM canonical_messages WHERE $source " +
                "AND provider_message_id GLOB 'evt:*' AND direction='inbound' " +
                "AND delivery_state='observed' AND sender=? AND body=? AND occurred_at_ms=? " +
                "HAVING COUNT(*)=1)",
            arrayOf(conversation, values.getAsString("sender"), values.getAsString("body"),
                values.getAsLong("occurred_at_ms").toString()),
            SQLiteDatabase.CONFLICT_IGNORE,
        ) > 0
    }
}

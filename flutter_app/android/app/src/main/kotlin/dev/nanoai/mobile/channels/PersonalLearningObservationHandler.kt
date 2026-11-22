package dev.nanoai.mobile.channels

import android.util.Base64
import dev.nanoai.mobile.automation.AutomationStoreDb
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.security.MessageDigest
import org.json.JSONArray
import org.json.JSONException
import org.json.JSONObject

/**
 * Persiste señales de aprendizaje pasivo en la fila privada de estado SQLite.
 * Guarda huellas con caducidad, separadas de los recuerdos y ejemplos editables.
 */
internal class PersonalLearningObservationHandler(private val db: AutomationStoreDb) {
    /** Serializa lectura y escritura entre los motores de UI y segundo plano. */
    fun handle(call: MethodCall, result: MethodChannel.Result): Boolean {
        when (call.method) {
            "personalLearningObserve" -> {
                val prompt = digest(call.argument<String>("pattern").orEmpty())
                val reply = digest(call.argument<String>("response").orEmpty())
                result.success(synchronized(db) { observe(prompt, reply) })
            }
            "personalLearningClear" -> {
                val prompt = digest(call.argument<String>("pattern").orEmpty())
                synchronized(db) { clear(prompt) }
                result.success(null)
            }
            else -> return false
        }
        return true
    }

    /** Una segunda coincidencia permite consolidar y conserva la primera para reintentos. */
    private fun observe(prompt: String, reply: String): Int {
        val now = System.currentTimeMillis()
        val rows = activeRows(now)
        if (rows[prompt]?.optString(0) == reply) return 2

        rows[prompt] = JSONArray().put(reply).put(now + TTL_MS)
        val retained = rows.entries.sortedByDescending { it.value.optLong(1) }
            .take(MAX_PENDING).associate { it.key to it.value }
        persist(retained, now)
        return 1
    }

    /** Elimina la huella solo después de guardar el ejemplo consolidado. */
    private fun clear(prompt: String) {
        val now = System.currentTimeMillis()
        val rows = activeRows(now)
        if (rows.remove(prompt) != null) persist(rows, now)
    }

    /** Recupera exclusivamente huellas vigentes de la fila interna. */
    private fun activeRows(now: Long): MutableMap<String, JSONArray> {
        val payload = db.getPersonalTurnState(SCOPE)?.get("value") as? String
            ?: return linkedMapOf()
        val json = try {
            JSONObject(payload)
        } catch (_: JSONException) {
            return linkedMapOf()
        }
        return buildMap {
            for (key in json.keys()) {
                val row = json.optJSONArray(key) ?: continue
                if (row.optLong(1) > now) put(key, row)
            }
        }.toMutableMap()
    }

    /** Reutiliza la escritura atómica existente y sus límites de almacenamiento. */
    private fun persist(rows: Map<String, JSONArray>, now: Long) {
        val json = JSONObject()
        for ((key, row) in rows) json.put(key, row)
        db.upsertPersonalTurnState(SCOPE, json.toString(), now)
    }

    /** Conserva solo una huella de longitud fija del mensaje normalizado. */
    private fun digest(value: String): String {
        require(value.isNotBlank() && value.length <= 2_000)
        val bytes = MessageDigest.getInstance("SHA-256").digest(value.toByteArray(Charsets.UTF_8))
        return Base64.encodeToString(bytes, Base64.URL_SAFE or Base64.NO_WRAP or Base64.NO_PADDING)
    }

    private companion object {
        const val SCOPE = "learning_observation"
        const val TTL_MS = 14L * 24 * 60 * 60 * 1_000
        const val MAX_PENDING = 90
    }
}

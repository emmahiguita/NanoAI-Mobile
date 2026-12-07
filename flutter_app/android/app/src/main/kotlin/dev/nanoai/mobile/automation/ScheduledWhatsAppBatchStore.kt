package dev.nanoai.mobile.automation

import android.content.Context
import org.json.JSONObject

/**
 * QUÉ HACE: Persiste, consulta y elimina lotes [ScheduledWhatsAppBatch] en
 * `SharedPreferences` de forma síncrona (`commit`) para garantizar durabilidad ante reinicios.
 *
 * CÓMO FUNCIONA: Serializa cada lote bajo la clave `batch:<ruleId>` en
 * `nano_scheduled_whatsapp_v1` y descarta registros corruptos de forma segura al leer.
 *
 * POR QUÉ EXISTE: Separa el almacenamiento durable fuera de
 * [ScheduledWhatsAppAlarmScheduler] para respetar SRP y mantener ambos archivos `< 200` líneas.
 */
internal object ScheduledWhatsAppBatchStore {
    private const val PREFS = "nano_scheduled_whatsapp_v1"
    private const val KEY_PREFIX = "batch:"

    /** Carga un lote programado por `ruleId`, o `null` si no existe o está corrupto. */
    fun load(context: Context, ruleId: String): ScheduledWhatsAppBatch? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString("$KEY_PREFIX$ruleId", null) ?: return null
        return runCatching { ScheduledWhatsAppBatch.fromJson(JSONObject(raw)) }.getOrNull()
    }

    /** Carga todos los lotes válidos persistidos para restaurar alarmas tras reinicio. */
    fun loadAll(context: Context): List<ScheduledWhatsAppBatch> =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .all
            .filterKeys { it.startsWith(KEY_PREFIX) }
            .values
            .mapNotNull { raw ->
                runCatching { ScheduledWhatsAppBatch.fromJson(JSONObject(raw as String)) }.getOrNull()
            }

    /** Guarda un lote de forma durable (`commit()`) antes de agendar alarmas. */
    fun save(context: Context, batch: ScheduledWhatsAppBatch): Boolean =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString("$KEY_PREFIX${batch.ruleId}", batch.toJson().toString())
            .commit()

    /** Elimina un lote persistido por `ruleId`. */
    fun remove(context: Context, ruleId: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .remove("$KEY_PREFIX$ruleId")
            .commit()
    }
}

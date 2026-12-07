package dev.nanoai.mobile

import android.content.Context
import android.content.Intent
import java.security.SecureRandom

/**
 * QUÉ HACE: Emite y valida un secreto privado por instalación para autenticar
 *   [Intent]s y [PendingIntent]s generados por componentes internos de NanoAI.
 *
 * CÓMO FUNCIONA: Almacena un token aleatorio de 192 bits en `SharedPreferences`
 *   privadas (`MODE_PRIVATE`) y lo adjunta/verifica mediante [EXTRA_INTERNAL_TOKEN].
 *
 * POR QUÉ EXISTE: Impide que apps externas sin privilegios envíen Intents a `MainActivity`
 *   para inyectar rutas sensibles (`/terminal/shell?cmd=...`) o prompts al agente IA.
 */
internal object NanoInternalIntentGuard {

    private const val PREFS_NAME = "nano_internal_intent_guard"
    private const val KEY_TOKEN = "token_v1"
    const val EXTRA_INTERNAL_TOKEN = "dev.nanoai.mobile.INTERNAL_TOKEN"

    @Volatile
    private var cachedToken: String? = null

    private fun token(context: Context): String {
        cachedToken?.let { return it }
        synchronized(this) {
            cachedToken?.let { return it }
            val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val existing = prefs.getString(KEY_TOKEN, null)
            if (!existing.isNullOrEmpty()) {
                cachedToken = existing
                return existing
            }
            val bytes = ByteArray(24)
            SecureRandom().nextBytes(bytes)
            val created = bytes.joinToString("") { "%02x".format(it) }
            prefs.edit().putString(KEY_TOKEN, created).apply()
            cachedToken = created
            return created
        }
    }

    /** Marca un [Intent] propio de NanoAI antes de crear un PendingIntent o lanzarlo. */
    fun stamp(context: Context, intent: Intent): Intent {
        intent.putExtra(EXTRA_INTERNAL_TOKEN, token(context))
        return intent
    }

    /** Verifica que el [Intent] entrante porte el token privado de esta instalación. */
    fun isTrusted(context: Context, intent: Intent?): Boolean {
        if (intent == null) return false
        val provided = intent.getStringExtra(EXTRA_INTERNAL_TOKEN) ?: return false
        val expected = token(context)
        if (provided.length != expected.length) return false
        var diff = 0
        for (i in expected.indices) {
            diff = diff or (expected[i].code xor provided[i].code)
        }
        return diff == 0
    }
}

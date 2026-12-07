package dev.nanoai.mobile.backup

import android.content.Context
import android.net.Uri
import dev.nanoai.mobile.automation.AutomationStoreDb
import dev.nanoai.mobile.automation.CanonicalMessageSqlStore
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import java.io.File

/**
 * QUÉ HACE:
 * Canal MethodChannel 'com.nanoai/whatsapp_backup' para orquestar la importación segura
 * y el descifrado local de copias .crypt15 sin exponer secretos.
 *
 * CÓMO FUNCIONA:
 * - Recibe la URI del archivo (SAF) y la clave de 64 caracteres.
 * - Despacha el descifrado y descompresión en hilo de fondo (Dispatchers.IO).
 * - Extrae los mensajes hacia CanonicalMessageSqlStore y borra la base temporal en 'finally'.
 *
 * POR QUÉ:
 * Implementa aislamiento estricto garantizando que la clave nunca se almacene en disco (< 150 líneas).
 */
class WhatsAppBackupChannelHandler(
    context: Context,
    private val storeDb: AutomationStoreDb,
) : MethodChannel.MethodCallHandler {
    private val appContext = context.applicationContext
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main)
    private var channel: MethodChannel? = null

    fun register(messenger: BinaryMessenger) {
        val ch = MethodChannel(messenger, CHANNEL_NAME)
        ch.setMethodCallHandler(this)
        channel = ch
    }

    fun unregister() {
        channel?.setMethodCallHandler(null)
        channel = null
        scope.cancel()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "importBackup" -> {
                val uriStr = call.argument<String>("uri")
                val keyHex = call.argument<String>("keyHex")

                if (uriStr.isNullOrBlank() || keyHex.isNullOrBlank()) {
                    result.error("INVALID_ARGS", "Se requiere URI del archivo y clave de 64 hex.", null)
                    return
                }

                scope.launch {
                    val outcome = withContext(Dispatchers.IO) {
                        processBackup(uriStr, keyHex)
                    }
                    if (outcome.isSuccess) {
                        result.success(mapOf("success" to true, "importedCount" to outcome.getOrDefault(0)))
                    } else {
                        result.error("IMPORT_FAILED", outcome.exceptionOrNull()?.message ?: "Error desconocido.", null)
                    }
                }
            }
            else -> result.notImplemented()
        }
    }

    private fun processBackup(uriStr: String, keyHex: String): Result<Int> {
        val tempDb = File(appContext.cacheDir, "temp_wa_backup_${System.currentTimeMillis()}.db")
        return try {
            // FilePicker entrega una ruta local en caché; SAF entrega content://.
            val contentUri = Uri.parse(uriStr)
            val inputStream = when (contentUri.scheme) {
                "content", "file" -> appContext.contentResolver.openInputStream(contentUri)
                else -> File(uriStr).takeIf { it.canRead() }?.inputStream()
            } ?: return Result.failure(IllegalStateException("No se pudo abrir el archivo de respaldo."))

            val decryptedPayload = inputStream.use { stream ->
                WhatsAppCrypt15Engine.decryptPayload(stream, keyHex)
            }

            WhatsAppDecompressStream.decompressToFile(decryptedPayload, tempDb)

            val canonicalStore = storeDb.getCanonicalStore()
            val count = WhatsAppBackupDbReader.importDatabase(tempDb, canonicalStore) { progress ->
                scope.launch(Dispatchers.Main) {
                    channel?.invokeMethod("onImportProgress", mapOf("count" to progress))
                }
            }
            Result.success(count)
        } catch (e: Exception) {
            Result.failure(e)
        } finally {
            if (tempDb.exists()) {
                tempDb.delete()
            }
        }
    }

    companion object {
        const val CHANNEL_NAME = "com.nanoai/whatsapp_backup"
    }
}

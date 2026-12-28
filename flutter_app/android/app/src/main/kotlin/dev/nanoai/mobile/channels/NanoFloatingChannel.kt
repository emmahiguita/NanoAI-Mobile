package dev.nanoai.mobile.channels

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import dev.nanoai.mobile.NanoInternalIntentGuard
import dev.nanoai.mobile.services.NanoFloatingService
import dev.nanoai.mobile.services.NanoMediaDownloader
import dev.nanoai.mobile.services.NanoMediaResolver
import dev.nanoai.mobile.services.NanoMusicRangeDownloader
import dev.nanoai.mobile.services.whatsapp.NanoWhatsAppWindowRequest
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * NanoFloatingChannel — Canal Flutter↔Kotlin para el overlay flotante y descargas multimedia.
 *
 * QUÉ: Expone hasPermission, requestPermission, show, hide,
 *      takePendingPrompt, takePendingEntry, resolveMedia y downloadMedia.
 * CÓMO: MethodChannel 'dev.nanoai/floating'; delega show/hide a NanoFloatingService
 *       y resolveMedia/downloadMedia a NanoMediaResolver y NanoMediaDownloader.
 * POR QUÉ: Conecta tanto el panel Flutter como la burbuja nativa al mismo motor Snaptube.
 */
class NanoFloatingChannel(private val activity: Activity, messenger: BinaryMessenger) {

    private val whatsAppWindow = NanoWhatsAppWindowRequest(activity)
    private val channel = MethodChannel(messenger, "dev.nanoai/floating")
    private val mediaResolver by lazy { NanoMediaResolver(activity) }
    private val mediaDownloader by lazy { NanoMediaDownloader(activity) }
    private val musicRangeDownloader by lazy { NanoMusicRangeDownloader(activity) }

    init {
        channel.setMethodCallHandler { call, result ->
            when (call.method) {
                // Apertura explícita, sin envíos; el resultado distingue soporte y observación.
                "openWhatsAppWindow" -> whatsAppWindow.open(
                    call.argument<String>("packageName") ?: "com.whatsapp",
                    result,
                )

                // Kit v2: devuelve {prompt, mode} solo si el Intent proviene de un componente confiable.
                "takePendingEntry" -> {
                    val original = activity.intent
                    val trusted = NanoInternalIntentGuard.isTrusted(activity, original)
                    val prompt = if (trusted) original?.getStringExtra("nano.entry.prompt") else null
                    val mode = if (trusted) (original?.getStringExtra("nano.entry.mode") ?: "quick") else "quick"
                    original?.removeExtra("nano.entry.prompt")
                    original?.removeExtra("nano.entry.mode")
                    result.success(
                        if (prompt == null) null
                        else mapOf("prompt" to prompt, "mode" to mode),
                    )
                }

                // Compat v1: devuelve solo el String del prompt si proviene de componente confiable.
                "takePendingPrompt" -> {
                    val original = activity.intent
                    val prompt = if (NanoInternalIntentGuard.isTrusted(activity, original)) {
                        original?.getStringExtra("nano.entry.prompt")
                    } else null
                    original?.removeExtra("nano.entry.prompt")
                    result.success(prompt)
                }

                // Verifica si SYSTEM_ALERT_WINDOW está concedido.
                "hasPermission" -> result.success(Settings.canDrawOverlays(activity))
                // Ajustes consulta el ciclo de vida del servicio, no un booleano local.
                "isActive" -> result.success(NanoFloatingService.isActive)

                // Abre la pantalla del sistema para otorgar el permiso.
                "requestPermission" -> {
                    activity.startActivity(
                        Intent(
                            Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                            Uri.parse("package:${activity.packageName}"),
                        ),
                    )
                    result.success(null)
                }

                // Inicia el servicio de overlay (requiere SYSTEM_ALERT_WINDOW).
                "show" -> {
                    if (!Settings.canDrawOverlays(activity)) {
                        result.error("permission_required", "Autoriza superposición", null)
                    } else {
                        activity.startService(Intent(activity, NanoFloatingService::class.java))
                        result.success(true)
                    }
                }

                // Detiene el servicio de overlay.
                "hide" -> {
                    activity.stopService(Intent(activity, NanoFloatingService::class.java))
                    result.success(true)
                }

                // Resuelve enlaces de YouTube, Facebook, X, Instagram, TikTok a stream MP4/MP3 directo.
                "resolveMedia" -> {
                    val url = call.argument<String>("url")?.trim().orEmpty()
                    val audioOnly = call.argument<Boolean>("audioOnly") ?: false
                    if (url.isEmpty()) {
                        result.success(mapOf("ok" to false, "error" to "URL vacía"))
                        return@setMethodCallHandler
                    }
                    mediaResolver.resolveMedia(url, audioOnly) { media, err ->
                        if (media != null) {
                            result.success(
                                mapOf(
                                    "ok" to true,
                                    "downloadUrl" to media.downloadUrl,
                                    "filename" to media.filename,
                                    "isAudioOnly" to media.isAudioOnly,
                                    "sourceService" to media.sourceService,
                                    "formats" to media.formats.map { it.toMap() },
                                ),
                            )
                        } else {
                            result.success(mapOf("ok" to false, "error" to (err ?: "No se pudo resolver el enlace")))
                        }
                    }
                }

                // El detector Flutter ya verificó el enlace directo antes de descargar.
                "downloadMedia" -> {
                    val url = call.argument<String>("url")?.trim().orEmpty()
                    val audioOnly = call.argument<Boolean>("audioOnly") ?: false
                    if (url.isEmpty()) {
                        result.success(mapOf("ok" to false, "error" to "URL vacía"))
                        return@setMethodCallHandler
                    }
                    val filename = call.argument<String>("filename")
                    val category = call.argument<String>("category")
                    val token = call.argument<String>("token")
                    val resolved = call.argument<Boolean>("resolved") == true
                    if (!resolved && NanoMediaResolver.isSupportedSocialUrl(url) && !NanoMediaDownloader.isMediaUrl(url)) {
                        mediaResolver.resolveMedia(url, audioOnly) { media, err ->
                            if (media != null) {
                                mediaDownloader.download(media.downloadUrl) { ok, path ->
                                    result.success(mapOf("ok" to ok, "path" to path, "filename" to media.filename))
                                }
                            } else {
                                result.success(mapOf("ok" to false, "error" to (err ?: "Error al extraer stream")))
                            }
                        }
                    } else {
                        mediaDownloader.download(url, filename, category, token) { ok, path ->
                            result.success(mapOf("ok" to ok, "path" to path))
                        }
                    }
                }

                "downloadMusicDirect" -> {
                    val url = call.argument<String>("url")?.trim().orEmpty()
                    val filename = call.argument<String>("filename")?.trim().orEmpty()
                    val mimeType = call.argument<String>("mimeType")?.trim().orEmpty()
                    val isAudio = call.argument<Boolean>("isAudio") ?: true
                    val referer = call.argument<String>("referer")?.trim()
                    if (url.isEmpty()) {
                        result.success(mapOf("ok" to false, "error" to "URL vacía"))
                        return@setMethodCallHandler
                    }
                    musicRangeDownloader.download(url, filename, mimeType, isAudio, referer) { ok, path, contentUri, bytes, err ->
                        result.success(mapOf("ok" to ok, "path" to path, "contentUri" to contentUri, "sizeBytes" to bytes, "error" to err))
                    }
                }

                "openMediaFile" -> {
                    val target = call.argument<String>("path")?.trim().orEmpty()
                    val mime = call.argument<String>("mimeType")?.trim().orEmpty().ifEmpty { "*/*" }
                    val authority = "${activity.packageName}.fileprovider"
                    val opened = target.isNotEmpty() && runCatching {
                        val uri = if (target.startsWith("content://")) {
                            Uri.parse(target).takeIf { it.authority == "media" || it.authority == authority } ?: return@runCatching false
                        } else androidx.core.content.FileProvider.getUriForFile(activity, authority, java.io.File(target).canonicalFile)
                        activity.startActivity(Intent(Intent.ACTION_VIEW).setDataAndType(uri, mime).addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK))
                        true
                    }.getOrDefault(false)
                    result.success(opened)
                }

                "cancelMediaDownload" -> result.success(
                    mediaDownloader.cancel(call.argument<String>("token")),
                )

                else -> result.notImplemented()
            }
        }
    }

    /** Llamar en cleanupFlutterEngine para evitar leaks de canal. */
    fun detach() {
        channel.setMethodCallHandler(null)
        whatsAppWindow.close()
        mediaResolver.destroy()
        mediaDownloader.detach()
        musicRangeDownloader.destroy()
    }
}

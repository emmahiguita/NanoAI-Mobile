package dev.nanoai.mobile.notifications

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import dev.nanoai.mobile.R
import java.io.File
import java.io.FileInputStream
import java.io.InputStream

/**
 * QUÉ HACE: Presenta notificaciones comerciales y promocionales de Nano Negocio en Android (Capa 1).
 * CÓMO FUNCIONA: Si se provee una imagen promocional válida (archivo local, content:// o asset),
 * renderiza un banner publicitario en alta definición mediante `NotificationCompat.BigPictureStyle`.
 * Si no hay imagen, degrada limpiamente a `BigTextStyle` conservando el avatar del Búho y la acción directa.
 * POR QUÉ: Permite enviar publicidad visual de productos y ofertas sin saturar memoria (< 140 líneas).
 */
object NanoPromoNotificationPresenter {
    private const val DEFAULT_PROMO_NOTIFICATION_ID = 0x4E50
    private const val NANO_ACCENT_COLOR = 0xFF6D28D9.toInt()
    private const val MAX_BANNER_DIMENSION_PX = 1024

    fun show(context: Context, payload: Map<String, Any?>): Boolean {
        if (!NanoOwnNotificationChannels.canPostNotifications(context)) return false
        NanoOwnNotificationChannels.ensureChannels(context)

        val promoId = payload["promoId"]?.toString().orEmpty().ifBlank { "promo_${System.currentTimeMillis()}" }
        val title = payload["title"]?.toString().orEmpty().ifBlank { "Nano Negocio" }
        val benefit = payload["benefit"]?.toString().orEmpty().ifBlank { "Nuevo servicio disponible con IA" }
        val details = payload["details"]?.toString().orEmpty()
        val imagePath = payload["imagePath"]?.toString().orEmpty()
        val actionLabel = payload["actionLabel"]?.toString().orEmpty().ifBlank { "Ver oferta" }
        val targetRoute = payload["route"]?.toString().orEmpty().ifBlank { "/promotions" }

        val notifId = (promoId.hashCode() and 0x0FFF) + DEFAULT_PROMO_NOTIFICATION_ID

        val openPending = NanoOwnNotificationChannels.buildRoutePendingIntent(
            context = context,
            requestCode = notifId,
            route = targetRoute,
            extras = mapOf(
                "promoId" to promoId,
                "promoTitle" to title,
                "promoBenefit" to benefit,
                "promoDetails" to details,
                "promoImagePath" to imagePath,
            ),
        )

        val expandedText = if (details.isNotBlank()) "$benefit\n\n$details" else benefit
        val promoBitmap = decodePromoBitmapSafely(context, imagePath)

        val style = if (promoBitmap != null) {
            NotificationCompat.BigPictureStyle()
                .bigPicture(promoBitmap)
                .setBigContentTitle(title)
                .setSummaryText(benefit)
        } else {
            NotificationCompat.BigTextStyle()
                .setBigContentTitle(title)
                .bigText(expandedText)
                .setSummaryText("Nano Promociones")
        }

        val builder = NotificationCompat.Builder(context, NanoOwnNotificationChannels.PROMO_CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_stat_nano_owl)
            .setColor(NANO_ACCENT_COLOR)
            .setLargeIcon(NanoNotificationIconFactory.owlAvatarBitmap(context))
            .setSubText("Nano AI")
            .setContentTitle(title)
            .setContentText(benefit)
            .setStyle(style)
            .setContentIntent(openPending)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_MAX)
            .setDefaults(NotificationCompat.DEFAULT_ALL)
            .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
            .addAction(R.drawable.ic_stat_nano_owl, actionLabel, openPending)

        return try {
            NotificationManagerCompat.from(context).notify(notifId, builder.build())
            true
        } catch (_: SecurityException) {
            false
        }
    }

    /**
     * Decodifica un Bitmap de forma segura para banners promocionales, aplicando submuestreo
     * para limitar dimensiones a un máximo de 1024px y prevenir fugas o TransactionTooLargeException.
     */
    private fun decodePromoBitmapSafely(context: Context, pathOrUri: String): Bitmap? {
        if (pathOrUri.isBlank()) return null
        return runCatching {
            val streamSupplier: () -> InputStream? = when {
                pathOrUri.startsWith("content://") -> {
                    { context.contentResolver.openInputStream(Uri.parse(pathOrUri)) }
                }
                File(pathOrUri).exists() -> {
                    { FileInputStream(File(pathOrUri)) }
                }
                else -> {
                    val clean = pathOrUri.removePrefix("/")
                    val assetPath = if (clean.startsWith("flutter_assets/")) clean else "flutter_assets/$clean"
                    { runCatching { context.assets.open(assetPath) }.getOrNull() }
                }
            }

            // 1. Obtener dimensiones sin cargar memoria
            val boundsOpts = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            streamSupplier()?.use { BitmapFactory.decodeStream(it, null, boundsOpts) } ?: return null
            if (boundsOpts.outWidth <= 0 || boundsOpts.outHeight <= 0) return null

            // 2. Calcular inSampleSize
            var sampleSize = 1
            while (boundsOpts.outWidth / sampleSize > MAX_BANNER_DIMENSION_PX ||
                boundsOpts.outHeight / sampleSize > MAX_BANNER_DIMENSION_PX) {
                sampleSize *= 2
            }

            // 3. Decodificar el Bitmap final con muestra segura
            val decodeOpts = BitmapFactory.Options().apply {
                inSampleSize = sampleSize
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            streamSupplier()?.use { BitmapFactory.decodeStream(it, null, decodeOpts) }
        }.getOrNull()
    }
}

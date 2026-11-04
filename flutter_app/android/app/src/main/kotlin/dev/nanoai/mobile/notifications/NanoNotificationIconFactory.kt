package dev.nanoai.mobile.notifications

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.Rect
import android.graphics.RectF
import androidx.core.graphics.drawable.IconCompat
import dev.nanoai.mobile.R

/**
 * QUÉ HACE: Construye y mantiene en caché el icono circular de alto contraste del Búho
 * de Nano AI (`Bitmap` e `IconCompat`) para notificaciones del sistema (`MessagingStyle` y `largeIcon`).
 * CÓMO FUNCIONA: Dibuja un medallón circular obsidiana-violeta (`#1A1438`) con anillo `#8B5CF6`
 * y centra un recorte ampliado de `R.drawable.nano_owl_idle` para que el búho blanco y sus ojos
 * azules destaquen con nitidez sobre tarjetas de notificación claras y oscuras.
 * POR QUÉ: `nano_owl_idle.png` es blanco sobre fondo transparente; sin medallón oscuro se fundía
 * con el círculo blanco del panel de notificaciones de Android.
 */
object NanoNotificationIconFactory {
    private const val BADGE_SIZE_PX = 144

    @Volatile
    private var cachedOwlBadge: Bitmap? = null

    /**
     * Devuelve el `Bitmap` circular de Nano AI listo para `setLargeIcon` y `Person`.
     */
    fun owlAvatarBitmap(context: Context): Bitmap {
        cachedOwlBadge?.let { if (!it.isRecycled) return it }
        synchronized(this) {
            cachedOwlBadge?.let { if (!it.isRecycled) return it }
            val created = renderOwlBadge(context)
            cachedOwlBadge = created
            return created
        }
    }

    /**
     * Devuelve el `IconCompat` circular de Nano AI para `Person.Builder().setIcon(...)`
     * y `BubbleMetadata`.
     */
    fun owlPersonIcon(context: Context): IconCompat =
        IconCompat.createWithBitmap(owlAvatarBitmap(context))

    private fun renderOwlBadge(context: Context): Bitmap {
        val size = BADGE_SIZE_PX
        val output = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)
        val center = size / 2f
        val radius = center - 2f

        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.FILL
            color = Color.parseColor("#1A1438")
        }
        canvas.drawCircle(center, center, radius, bgPaint)

        val rawOwl = runCatching {
            BitmapFactory.decodeResource(context.resources, R.drawable.nano_owl_idle)
        }.getOrNull()

        if (rawOwl != null) {
            val clipPath = Path().apply {
                addCircle(center, center, radius - 4f, Path.Direction.CW)
            }
            val saveCount = canvas.save()
            canvas.clipPath(clipPath)
            val srcW = rawOwl.width
            val srcH = rawOwl.height
            val cropMarginX = (srcW * 0.14f).toInt()
            val cropTop = (srcH * 0.06f).toInt()
            val cropBottom = (srcH * 0.86f).toInt()
            val srcRect = Rect(cropMarginX, cropTop, srcW - cropMarginX, cropBottom)
            val dstRect = RectF(6f, 6f, size - 6f, size - 6f)
            val bitmapPaint = Paint(Paint.ANTI_ALIAS_FLAG or Paint.FILTER_BITMAP_FLAG)
            canvas.drawBitmap(rawOwl, srcRect, dstRect, bitmapPaint)
            canvas.restoreToCount(saveCount)
        }

        val borderPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 4f
            color = Color.parseColor("#8B5CF6")
        }
        canvas.drawCircle(center, center, radius - 2f, borderPaint)
        return output
    }
}

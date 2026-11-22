package dev.nanoai.mobile.desktop

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.util.Log
import java.io.File

/**
 * Generación procedural de recursos gráficos estáticos (wallpaper e iconos PNG
 * del panel tint2) adaptados a la resolución real del framebuffer VNC.
 */
object DesktopWallpaperGenerator {
    private const val TAG = "desktop-gfx"

    /** Devuelve la ruta del wallpaper generado y el flag para `feh`. */
    fun wallpaperForLaunch(usrDir: File): Pair<File, String> {
        val homeDir = File(usrDir.parentFile, "home")
        return File(homeDir, ".nano-wallpaper.png") to "--bg-scale"
    }

    /** Genera un icono PNG de 112x112px para los lanzadores de `tint2`. */
    fun writeLauncherIcon(target: File, kind: String) {
        target.parentFile?.mkdirs()
        val bitmap = Bitmap.createBitmap(112, 112, Bitmap.Config.ARGB_8888)
        try {
            val canvas = Canvas(bitmap)
            canvas.scale(1.75f, 1.75f)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)
            paint.color = Color.rgb(11, 27, 43)
            canvas.drawRoundRect(RectF(2f, 2f, 62f, 62f), 15f, 15f, paint)
            paint.color = Color.rgb(91, 218, 241)
            paint.style = Paint.Style.STROKE
            paint.strokeWidth = 4.5f
            paint.strokeCap = Paint.Cap.ROUND
            when (kind) {
                "terminal" -> {
                    canvas.drawLine(18f, 22f, 28f, 32f, paint)
                    canvas.drawLine(28f, 32f, 18f, 42f, paint)
                    canvas.drawLine(34f, 42f, 47f, 42f, paint)
                }
                "files" -> {
                    val path = Path().apply {
                        moveTo(14f, 23f); lineTo(28f, 23f); lineTo(33f, 28f)
                        lineTo(50f, 28f); lineTo(47f, 45f); lineTo(14f, 45f)
                        close()
                    }
                    canvas.drawPath(path, paint)
                }
                "editor" -> {
                    canvas.drawLine(20f, 44f, 43f, 21f, paint)
                    canvas.drawLine(18f, 46f, 25f, 44f, paint)
                    canvas.drawLine(43f, 21f, 47f, 25f, paint)
                }
                else -> {
                    canvas.drawCircle(32f, 32f, 18f, paint)
                    canvas.drawCircle(32f, 23f, 1.5f, paint)
                    canvas.drawLine(32f, 31f, 32f, 42f, paint)
                }
            }
            target.outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }
        } finally {
            bitmap.recycle()
        }
    }

    /** Genera `.nano-wallpaper.png` a la resolución [fbWidth] x [fbHeight]. */
    fun setupWallpaper(usrDir: File, fbWidth: Int, fbHeight: Int) {
        val w = if (fbWidth > 0) fbWidth else 1080
        val h = if (fbHeight > 0) fbHeight else 1920
        val bmp = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        try {
            val homeDir = File(usrDir.parentFile, "home").also { it.mkdirs() }
            val png = File(homeDir, ".nano-wallpaper.png")
            val canvas = Canvas(bmp)
            val paint = Paint(Paint.ANTI_ALIAS_FLAG)

            paint.shader = LinearGradient(
                0f, 0f, 0f, h.toFloat(),
                intArrayOf(Color.rgb(6, 11, 19), Color.rgb(12, 24, 38), Color.rgb(5, 9, 14)),
                floatArrayOf(0f, 0.50f, 1f),
                Shader.TileMode.CLAMP,
            )
            canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), paint)

            val minDim = minOf(w, h).toFloat()
            val cx = w / 2f
            val cy = h * 0.24f
            val glowRadius = minDim * 0.45f
            paint.shader = RadialGradient(
                cx, cy, glowRadius,
                intArrayOf(Color.argb(38, 14, 165, 233), Color.TRANSPARENT),
                floatArrayOf(0f, 1f),
                Shader.TileMode.CLAMP,
            )
            canvas.drawCircle(cx, cy, glowRadius, paint)

            drawTechGrid(canvas, paint, w, h, cx, cy, minDim)
            drawEmblemAndTitle(canvas, paint, cx, cy, minDim)

            png.outputStream().use { bmp.compress(Bitmap.CompressFormat.PNG, 100, it) }
            Log.i(TAG, "wallpaper Nano Mobile generado: ${w}x${h} PNG")
        } catch (e: Exception) {
            Log.w(TAG, "setupWallpaper: ${e.message}")
        } finally {
            bmp.recycle()
        }
    }

    private fun drawTechGrid(
        canvas: Canvas,
        paint: Paint,
        w: Int,
        h: Int,
        cx: Float,
        cy: Float,
        minDim: Float,
    ) {
        paint.shader = null
        paint.style = Paint.Style.FILL
        paint.color = Color.argb(26, 148, 163, 184)
        val spacing = (minDim * 0.055f).coerceAtLeast(36f)
        val maxDist = minDim * 0.75f
        var gx = spacing / 2f
        while (gx < w) {
            var gy = spacing / 2f
            while (gy < h) {
                if (Math.hypot((gx - cx).toDouble(), (gy - cy).toDouble()) < maxDist) {
                    canvas.drawCircle(gx, gy, 1.4f, paint)
                }
                gy += spacing
            }
            gx += spacing
        }
    }

    private fun drawEmblemAndTitle(
        canvas: Canvas,
        paint: Paint,
        cx: Float,
        cy: Float,
        minDim: Float,
    ) {
        val emblemR = minDim * 0.060f
        val emblemY = cy - minDim * 0.09f
        val hexPath = Path()
        for (i in 0..5) {
            val angle = Math.toRadians((60.0 * i) - 30.0)
            val px = (cx + emblemR * Math.cos(angle)).toFloat()
            val py = (emblemY + emblemR * Math.sin(angle)).toFloat()
            if (i == 0) hexPath.moveTo(px, py) else hexPath.lineTo(px, py)
        }
        hexPath.close()

        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 3f
        paint.color = Color.argb(180, 56, 189, 248)
        canvas.drawPath(hexPath, paint)

        val chevW = emblemR * 0.35f
        val chevH = emblemR * 0.35f
        paint.strokeWidth = 4f
        paint.strokeCap = Paint.Cap.ROUND
        paint.color = Color.argb(230, 125, 211, 252)
        canvas.drawLine(cx - chevW * 0.7f, emblemY - chevH, cx + chevW * 0.5f, emblemY, paint)
        canvas.drawLine(cx + chevW * 0.5f, emblemY, cx - chevW * 0.7f, emblemY + chevH, paint)
        paint.strokeWidth = 3f
        paint.color = Color.argb(230, 56, 189, 248)
        canvas.drawLine(cx + chevW * 0.8f, emblemY + chevH, cx + chevW * 1.4f, emblemY + chevH, paint)

        paint.style = Paint.Style.FILL
        paint.textAlign = Paint.Align.CENTER
        paint.typeface = Typeface.DEFAULT_BOLD
        paint.textSize = (minDim * 0.072f).coerceIn(40f, 82f)
        paint.letterSpacing = 0.22f
        paint.color = Color.argb(240, 241, 245, 249)
        val titleY = emblemY + emblemR + minDim * 0.075f
        canvas.drawText("N A N O", cx, titleY, paint)

        val lineY = titleY + minDim * 0.022f
        val lineW = minDim * 0.16f
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = 2f
        paint.color = Color.argb(200, 56, 189, 248)
        canvas.drawLine(cx - lineW, lineY, cx + lineW, lineY, paint)

        paint.style = Paint.Style.FILL
        paint.typeface = Typeface.DEFAULT
        paint.textSize = (minDim * 0.022f).coerceIn(16f, 26f)
        paint.letterSpacing = 0.28f
        paint.color = Color.argb(210, 56, 189, 248)
        val subY = lineY + minDim * 0.035f
        canvas.drawText("LINUX MOBILE WORKSPACE", cx, subY, paint)

        paint.textSize = (minDim * 0.015f).coerceIn(12f, 18f)
        paint.letterSpacing = 0.16f
        paint.color = Color.argb(170, 100, 116, 139)
        canvas.drawText("AARCH64  •  OPENBOX X11  •  GTK3", cx, subY + minDim * 0.038f, paint)
    }
}

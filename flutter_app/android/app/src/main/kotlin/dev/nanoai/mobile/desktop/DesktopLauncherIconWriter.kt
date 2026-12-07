package dev.nanoai.mobile.desktop

import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import java.io.File

/**
 * QUÉ HACE: Dibuja y guarda en disco los iconos PNG de 112x112 px usados por los
 * lanzadores del panel `tint2` en el escritorio Linux.
 *
 * CÓMO FUNCIONA: Crea un [Bitmap] ARGB_8888 temporal, renderiza el glifo vectorial
 * correspondiente (`terminal`, `files`, `editor` o genérico) y recicla el bitmap de
 * forma determinista en un bloque `finally`.
 *
 * POR QUÉ EXISTE: Separa la generación de iconos de lanzador de la generación del
 * fondo de pantalla en [DesktopWallpaperGenerator] para respetar SRP y `< 200` líneas.
 */
internal object DesktopLauncherIconWriter {

    /** Genera y escribe un icono PNG de 112x112 px en [target]. */
    fun write(target: File, kind: String) {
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
}

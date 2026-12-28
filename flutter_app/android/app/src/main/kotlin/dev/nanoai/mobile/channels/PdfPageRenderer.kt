package dev.nanoai.mobile.channels

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import java.io.ByteArrayOutputStream
import java.io.File

/**
 * QUÉ HACE: Renderiza una única página de un archivo PDF local a bytes JPEG acotados
 * sin cargar el documento completo en el heap de Dart.
 *
 * CÓMO FUNCIONA: Abre el PDF con `ParcelFileDescriptor` + `PdfRenderer`, escala la
 * página al ancho solicitado (`320..1800 px`) sobre fondo blanco y recicla el `Bitmap`
 * determinísticamente en `finally`.
 *
 * POR QUÉ EXISTE: Permite leer libros PDF de 500–2000+ páginas sin provocar OOM.
 */
internal object PdfPageRenderer {
    fun renderPage(file: File, pageIndex: Int, targetWidth: Int): ByteArray {
        val clampedWidth = targetWidth.coerceIn(320, 1800)
        return ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { pfd ->
            PdfRenderer(pfd).use { renderer ->
                require(renderer.pageCount > 0) { "El PDF no tiene páginas" }
                val safeIndex = pageIndex.coerceIn(0, renderer.pageCount - 1)
                renderer.openPage(safeIndex).use { page ->
                    val ratio = page.height.toDouble() / maxOf(1, page.width)
                    val outW = clampedWidth
                    val outH = maxOf(1, (outW * ratio).toInt().coerceAtMost(3200))
                    val bitmap = Bitmap.createBitmap(outW, outH, Bitmap.Config.ARGB_8888)
                    try {
                        bitmap.eraseColor(Color.WHITE)
                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        ByteArrayOutputStream().use { out ->
                            bitmap.compress(Bitmap.CompressFormat.JPEG, 88, out)
                            out.toByteArray()
                        }
                    } finally {
                        bitmap.recycle()
                    }
                }
            }
        }
    }
}

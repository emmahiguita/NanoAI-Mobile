package dev.nanoai.mobile.channels

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import com.tom_roush.pdfbox.pdmodel.PDDocument
import com.tom_roush.pdfbox.pdmodel.interactive.documentnavigation.outline.PDOutlineItem
import com.tom_roush.pdfbox.text.PDFTextStripper
import java.io.File

/**
 * QUÉ: Lectura paginada de texto/OCR, metadatos e índice TOC y búsqueda incremental en PDFs.
 * CÓMO: Procesa rangos acotados con PDFBox (`startPage..endPage`) respetando interrupciones.
 * POR QUÉ: Habilita libros largos (500–2000+ pág.) sin límites fijos de 15 páginas ni OOM.
 */
internal object MessagePdfReader {
    fun read(file: File, maxPages: Int, withOcr: Boolean): Map<String, Any> =
        readRange(file, startPage = 1, endPage = maxPages, withOcr = withOcr)

    /** Extrae texto de un rango específico de páginas (base 1, inclusivo) con soporte OCR opcional. */
    fun readRange(file: File, startPage: Int, endPage: Int, withOcr: Boolean): Map<String, Any> {
        val deadline = System.nanoTime() + 45_000_000_000L
        PDDocument.load(file).use { document ->
            val total = document.numberOfPages
            if (total <= 0) {
                return mapOf("pages" to emptyList<Any>(), "totalPages" to 0, "partial" to false)
            }
            val from = startPage.coerceIn(1, total)
            val to = endPage.coerceIn(from, total)
            val pages = ArrayList<Map<String, Any>>()
            val stripper = PDFTextStripper()
            var chars = 0
            for (page in from..to) {
                if (Thread.currentThread().isInterrupted) throw InterruptedException()
                if (System.nanoTime() >= deadline || chars >= 250_000) break
                stripper.startPage = page
                stripper.endPage = page
                var text = stripper.getText(document).trim().take(if (withOcr) 24_000 else 40_000)
                val scanned = text.isEmpty() && withOcr
                if (scanned) text = scanPage(file, page - 1)
                chars += text.length
                pages.add(mapOf("page" to page, "text" to text, "ocr" to scanned))
            }
            val expectedCount = (to - from) + 1
            return mapOf(
                "pages" to pages,
                "totalPages" to total,
                "partial" to (pages.size < expectedCount || to < total),
            )
        }
    }

    /** Lee total de páginas, título, autor e índice jerárquico real del PDF (`PDDocumentOutline`). */
    fun readBookInfo(file: File): Map<String, Any> {
        PDDocument.load(file).use { document ->
            val total = document.numberOfPages
            val info = document.documentInformation
            val outline = ArrayList<Map<String, Any>>()
            val root = document.documentCatalog?.documentOutline
            if (root != null) {
                collectOutline(document, root.firstChild, level = 0, out = outline)
            }
            return mapOf(
                "totalPages" to total,
                "title" to (info?.title?.trim().orEmpty()),
                "author" to (info?.author?.trim().orEmpty()),
                "outline" to outline,
            )
        }
    }

    /** Busca [query] (insensible a mayúsculas) recorriendo páginas desde [startPage]. */
    fun searchText(file: File, query: String, startPage: Int, maxMatches: Int): List<Map<String, Any>> {
        val needle = query.trim().lowercase()
        if (needle.isEmpty()) return emptyList()
        val limit = maxMatches.coerceIn(1, 50)
        val hits = ArrayList<Map<String, Any>>()
        val deadline = System.nanoTime() + 25_000_000_000L
        PDDocument.load(file).use { document ->
            val total = document.numberOfPages
            val from = startPage.coerceIn(1, maxOf(1, total))
            val stripper = PDFTextStripper()
            for (page in from..total) {
                if (Thread.currentThread().isInterrupted) throw InterruptedException()
                if (System.nanoTime() >= deadline || hits.size >= limit) break
                stripper.startPage = page
                stripper.endPage = page
                val raw = stripper.getText(document)
                val idx = raw.lowercase().indexOf(needle)
                if (idx >= 0) {
                    val start = maxOf(0, idx - 45)
                    val end = minOf(raw.length, idx + needle.length + 75)
                    val snippet = raw.substring(start, end).replace(Regex("\\s+"), " ").trim()
                    hits.add(mapOf("page" to page, "snippet" to snippet))
                }
            }
        }
        return hits
    }

    private fun collectOutline(
        doc: PDDocument,
        node: PDOutlineItem?,
        level: Int,
        out: MutableList<Map<String, Any>>,
    ) {
        var current = node
        while (current != null && out.size < 500) {
            if (Thread.currentThread().isInterrupted) throw InterruptedException()
            val title = current.title?.trim().orEmpty()
            if (title.isNotEmpty()) {
                val destPage = runCatching { current.findDestinationPage(doc) }.getOrNull()
                val pageNum = if (destPage != null) doc.pages.indexOf(destPage) + 1 else 0
                if (pageNum > 0) {
                    out.add(mapOf("title" to title, "page" to pageNum, "level" to level.coerceAtMost(3)))
                }
            }
            if (level < 3 && current.firstChild != null) {
                collectOutline(doc, current.firstChild, level + 1, out)
            }
            current = current.nextSibling
        }
    }

    /** Cierra cada página, descriptor y bitmap incluso en cancelación/error. */
    private fun scanPage(file: File, index: Int): String =
        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { descriptor ->
            PdfRenderer(descriptor).use { renderer ->
                renderer.openPage(index).use { page ->
                    val scale = minOf(3.0, 2400.0 / maxOf(page.width, page.height))
                    val bitmap = Bitmap.createBitmap(
                        maxOf(1, (page.width * scale).toInt()),
                        maxOf(1, (page.height * scale).toInt()),
                        Bitmap.Config.ARGB_8888,
                    )
                    try {
                        bitmap.eraseColor(Color.WHITE)
                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                        MessageImageReader.ocr(bitmap)
                    } finally {
                        bitmap.recycle()
                    }
                }
            }
        }
}

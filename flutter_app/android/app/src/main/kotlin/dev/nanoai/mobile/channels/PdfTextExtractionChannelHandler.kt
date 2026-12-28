package dev.nanoai.mobile.channels

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.tom_roush.pdfbox.android.PDFBoxResourceLoader
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.FutureTask
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit

/**
 * QUÉ: Canal `dev.nanoai/pdf_text` para lectura paginada, renderizado de página e índice de libros PDF.
 * CÓMO: Cola acotada en worker daemon con cancelación por `requestId` y validación de rutas privadas.
 * POR QUÉ: Permite leer libros completos sin cargar archivos de 50-200 MB enteros en memoria Dart.
 */
class PdfTextExtractionChannelHandler(context: Context) : MethodChannel.MethodCallHandler {
    private val appContext = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val owned = ConcurrentHashMap.newKeySet<String>()
    @Volatile private var closed = false

    init {
        PDFBoxResourceLoader.init(appContext)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        val id = call.argument<String>("requestId").orEmpty()
        if (call.method == "cancel") {
            if (owned.remove(id)) jobs.remove(id)?.cancel(true)
            worker.purge()
            result.success(null)
            return
        }
        val supported = setOf(
            "extractPages", "readMessagePdf", "readMessageImage",
            "getPdfBookInfo", "renderPdfPage", "readPdfRange", "searchPdfText",
        )
        if (call.method !in supported) {
            result.notImplemented()
            return
        }
        val key = id.ifBlank { "library:${System.nanoTime()}" }
        if (closed) {
            result.error("closed", "Lector cerrado", null)
            return
        }
        val task = FutureTask<Unit> {
            try {
                val file = resolveAllowedFile(call.argument<String>("path").orEmpty())
                val output: Any = dispatchCall(call, file)
                if (!Thread.currentThread().isInterrupted) main.post { if (!closed) result.success(output) }
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
                main.post { if (!closed) result.error("cancelled", "Lectura cancelada", null) }
            } catch (_: Exception) {
                main.post { if (!closed) result.error("pdf_extract_failed", "No se pudo leer este archivo", null) }
            } finally {
                jobs.remove(key)
                owned.remove(key)
            }
        }
        jobs[key] = task
        owned.add(key)
        try {
            worker.execute(task)
        } catch (_: java.util.concurrent.RejectedExecutionException) {
            jobs.remove(key)
            owned.remove(key)
            result.error("document_busy", "Hay una lectura en curso", null)
        }
    }

    private fun resolveAllowedFile(rawPath: String): File {
        val file = File(rawPath).canonicalFile
        val privateRoot = File(appContext.applicationInfo.dataDir).canonicalFile
        val cacheRoot = appContext.cacheDir.canonicalFile
        val insidePrivate = file.path.startsWith(privateRoot.path + File.separator)
        val insideCache = file.path.startsWith(cacheRoot.path + File.separator)
        require(file.isFile && (insidePrivate || insideCache))
        require(file.length() in 1..MAX_FILE_BYTES)
        return file
    }

    private fun dispatchCall(call: MethodCall, file: File): Any = when (call.method) {
        "readMessageImage" -> MessageImageReader.read(file)
        "readMessagePdf" -> MessagePdfReader.read(file, 15, true)
        "getPdfBookInfo" -> MessagePdfReader.readBookInfo(file)
        "renderPdfPage" -> PdfPageRenderer.renderPage(
            file,
            call.argument<Int>("pageIndex") ?: 0,
            call.argument<Int>("widthPx") ?: 1080,
        )
        "readPdfRange" -> MessagePdfReader.readRange(
            file,
            call.argument<Int>("startPage") ?: 1,
            call.argument<Int>("endPage") ?: 1,
            call.argument<Boolean>("withOcr") == true,
        )
        "searchPdfText" -> MessagePdfReader.searchText(
            file,
            call.argument<String>("query").orEmpty(),
            call.argument<Int>("startPage") ?: 1,
            call.argument<Int>("maxMatches") ?: 30,
        )
        else -> MessagePdfReader.read(file, MAX_PAGES, false)["pages"]!!
    }

    /** Cancela solo el trabajo de este engine; no detiene el lector de otro. */
    fun close() {
        closed = true
        owned.forEach { jobs.remove(it)?.cancel(true) }
        owned.clear()
        worker.purge()
    }

    companion object {
        const val CHANNEL_NAME = "dev.nanoai/pdf_text"
        private const val MAX_FILE_BYTES = 200L * 1024L * 1024L
        private const val MAX_PAGES = 200
        private val jobs = ConcurrentHashMap<String, FutureTask<Unit>>()
        private val worker = ThreadPoolExecutor(
            0, 1, 20, TimeUnit.SECONDS,
            ArrayBlockingQueue<Runnable>(12),
            { task -> Thread(task, "nano-document-reader").apply { isDaemon = true } },
        )
    }
}

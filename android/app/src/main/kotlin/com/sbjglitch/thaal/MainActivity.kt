package com.sbjglitch.thaal

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.net.Uri
import android.os.Handler
import android.os.Looper
import android.os.ParcelFileDescriptor
import android.provider.DocumentsContract
import android.provider.OpenableColumns
import android.system.ErrnoException
import android.system.OsConstants
import android.view.WindowManager
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.Executors

// flutter_readium's reader view requires a FragmentActivity host.
class MainActivity : FlutterFragmentActivity() {
    private val mainHandler = Handler(Looper.getMainLooper())
    private val io = Executors.newSingleThreadExecutor()
    private val pdfSessions = PdfPageSessions(mainHandler)

    private var pendingSave: PendingSave? = null

    // Registered at construction, as the Activity Result API requires.
    private val createDocument =
        registerForActivityResult(
            ActivityResultContracts.CreateDocument(BACKUP_MIME_TYPE),
        ) { uri -> onDocumentCreated(uri) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BACKUP_CHANNEL)
            .setMethodCallHandler(::onBackupCall)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BRIGHTNESS_CHANNEL)
            .setMethodCallHandler(::onBrightnessCall)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, PDF_PAGES_CHANNEL)
            .setMethodCallHandler(::onPdfPagesCall)
    }

    // Draws PDF pages for choosing a book cover. Android's own PdfRenderer,
    // so no library is added; it reads the app's private copy of the book.
    private fun onPdfPagesCall(call: MethodCall, result: MethodChannel.Result) {
        if (pdfSessions.handles(call.method)) {
            pdfSessions.onCall(call, result)
            return
        }
        val path = call.argument<String>("path")
        if (path == null || (call.method != "pageCount" && call.method != "renderPage")) {
            result.notImplemented()
            return
        }
        val page = call.argument<Int>("page")
        val output = call.argument<String>("output")
        val width = call.argument<Int>("width")
        if (call.method == "renderPage" && (page == null || output == null || width == null)) {
            result.error("bad_arguments", null, null)
            return
        }
        io.execute {
            val outcome =
                try {
                    openPdf(File(path)) { renderer ->
                        if (call.method == "pageCount") {
                            Result.success(renderer.pageCount)
                        } else {
                            renderPage(renderer, page!!, File(output!!), width!!)
                            Result.success(null)
                        }
                    }
                } catch (error: Throwable) {
                    Result.failure(error)
                }
            mainHandler.post {
                outcome.fold(
                    onSuccess = { value -> result.success(value) },
                    onFailure = { error ->
                        // No message: it could contain the file location.
                        val code =
                            when (error) {
                                is SecurityException -> "protected"
                                is IndexOutOfBoundsException,
                                is IllegalArgumentException,
                                -> "bad_page"
                                is OutOfMemoryError -> "too_large"
                                else -> "unreadable"
                            }
                        result.error(code, null, null)
                    },
                )
            }
        }
    }

    private fun <T> openPdf(file: File, body: (PdfRenderer) -> T): T =
        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { descriptor ->
            PdfRenderer(descriptor).use(body)
        }

    private fun renderPage(renderer: PdfRenderer, index: Int, output: File, width: Int) {
        if (index !in 0 until renderer.pageCount) throw IndexOutOfBoundsException()
        renderer.openPage(index).use { page ->
            // Keeps the page's shape; very tall pages are capped in height.
            var targetWidth = width.coerceIn(1, MAX_PAGE_PIXELS)
            var targetHeight = (targetWidth.toLong() * page.height / page.width).toInt()
            if (targetHeight > MAX_PAGE_PIXELS) {
                targetWidth = (targetWidth.toLong() * MAX_PAGE_PIXELS / targetHeight).toInt()
                targetHeight = MAX_PAGE_PIXELS
            }
            val bitmap =
                Bitmap.createBitmap(
                    targetWidth.coerceAtLeast(1),
                    targetHeight.coerceAtLeast(1),
                    Bitmap.Config.ARGB_8888,
                )
            try {
                // PDF pages are transparent where nothing is drawn.
                bitmap.eraseColor(Color.WHITE)
                page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                try {
                    FileOutputStream(output).use { out ->
                        if (!bitmap.compress(Bitmap.CompressFormat.PNG, 100, out)) {
                            throw IOException("compress failed")
                        }
                    }
                } catch (error: IOException) {
                    output.delete()
                    throw error
                }
            } finally {
                bitmap.recycle()
            }
        }
    }

    // Sets this window's brightness only; the system setting is untouched,
    // so no permission is needed. A null level hands control back to the
    // system (and to auto-brightness, if it is on).
    private fun onBrightnessCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "setBrightness") {
            result.notImplemented()
            return
        }
        val level = (call.arguments as? Number)?.toFloat()
        val attributes = window.attributes
        attributes.screenBrightness =
            level?.coerceIn(MIN_BRIGHTNESS, 1f)
                ?: WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE
        window.attributes = attributes
        result.success(null)
    }

    private fun onBackupCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method != "saveBackup") {
            result.notImplemented()
            return
        }
        val sourcePath = call.argument<String>("sourcePath")
        val suggestedName = call.argument<String>("suggestedName")
        if (sourcePath == null || suggestedName == null) {
            result.error("bad_arguments", null, null)
            return
        }
        if (pendingSave != null) {
            result.error("busy", null, null)
            return
        }
        pendingSave = PendingSave(File(sourcePath), suggestedName, result)
        createDocument.launch(suggestedName)
    }

    private fun onDocumentCreated(uri: Uri?) {
        val save = pendingSave ?: return
        pendingSave = null
        if (uri == null) {
            save.result.success(null)
            return
        }
        // Copy off the main thread; backups can be large.
        io.execute {
            val outcome =
                try {
                    copyTo(save.source, uri)
                    Result.success(displayName(uri) ?: save.suggestedName)
                } catch (error: IOException) {
                    deletePartial(uri)
                    Result.failure(error)
                } catch (error: SecurityException) {
                    deletePartial(uri)
                    Result.failure(error)
                }
            mainHandler.post {
                outcome.fold(
                    onSuccess = { name -> save.result.success(name) },
                    onFailure = { error ->
                        val code = if (isOutOfSpace(error)) "no_space" else "write_failed"
                        // No message: it could contain the document location.
                        save.result.error(code, null, null)
                    },
                )
            }
        }
    }

    private fun copyTo(source: File, uri: Uri) {
        val output =
            contentResolver.openOutputStream(uri, "wt")
                ?: throw IOException("no output stream")
        output.use { out ->
            source.inputStream().use { input -> input.copyTo(out, COPY_BUFFER_BYTES) }
            out.flush()
        }
    }

    private fun displayName(uri: Uri): String? =
        try {
            contentResolver
                .query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
        } catch (_: RuntimeException) {
            null
        }

    // Removes the incomplete document so a failed save leaves nothing behind.
    private fun deletePartial(uri: Uri) {
        try {
            DocumentsContract.deleteDocument(contentResolver, uri)
        } catch (_: Exception) {
            // Not every provider allows deletion; nothing more can be done.
        }
    }

    private fun isOutOfSpace(error: Throwable): Boolean {
        var cause: Throwable? = error
        while (cause != null) {
            if (cause is ErrnoException && cause.errno == OsConstants.ENOSPC) return true
            if (cause.message?.contains("ENOSPC") == true) return true
            cause = cause.cause
        }
        return false
    }

    override fun onDestroy() {
        io.shutdown()
        pdfSessions.dispose()
        super.onDestroy()
    }

    private class PendingSave(
        val source: File,
        val suggestedName: String,
        val result: MethodChannel.Result,
    )

    private companion object {
        const val BACKUP_CHANNEL = "com.sbjglitch.thaal/backup"
        const val BRIGHTNESS_CHANNEL = "com.sbjglitch.thaal/brightness"
        const val PDF_PAGES_CHANNEL = "com.sbjglitch.thaal/pdf_pages"

        // Longest side of a drawn page: bounds memory for odd page shapes.
        const val MAX_PAGE_PIXELS = 2400

        // Some screens go fully dark at 0, which would leave the reader
        // unreadable; the app's own minimum is higher still.
        const val MIN_BRIGHTNESS = 0.01f

        // A specific type such as application/zip makes some providers
        // append their own extension; octet-stream keeps ".readerbackup".
        const val BACKUP_MIME_TYPE = "application/octet-stream"
        const val COPY_BUFFER_BYTES = 1 shl 20
    }
}

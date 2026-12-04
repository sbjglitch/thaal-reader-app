package com.sbjglitch.thaal

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.Matrix
import android.graphics.Point
import android.graphics.RectF
import android.graphics.pdf.PdfRenderer
import android.graphics.pdf.models.selection.SelectionBoundary
import android.os.Build
import android.os.Handler
import androidx.annotation.RequiresApi
import android.os.ParcelFileDescriptor
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.util.concurrent.Executors

// PDFs kept open while a book is read, so its pages can be drawn one after
// another without opening the file each time. Android's own PdfRenderer;
// it reads the app's private copy of the book. A PdfRenderer allows one
// open page at a time, so all drawing runs on one thread of its own (not
// the backup copy's).
class PdfPageSessions(private val mainHandler: Handler) {
    private val drawing = Executors.newSingleThreadExecutor()
    private val sessions = mutableMapOf<Int, Session>()
    private var nextId = 1

    private class Session(val descriptor: ParcelFileDescriptor, val renderer: PdfRenderer) {
        fun close() {
            renderer.close()
            descriptor.close()
        }
    }

    fun handles(method: String) = method in METHODS

    fun onCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "openSession" -> {
                val path = call.argument<String>("path") ?: return badArguments(result)
                run(result) {
                    val descriptor =
                        ParcelFileDescriptor.open(File(path), ParcelFileDescriptor.MODE_READ_ONLY)
                    val renderer =
                        try {
                            PdfRenderer(descriptor)
                        } catch (error: Throwable) {
                            descriptor.close()
                            throw error
                        }
                    val id = nextId++
                    sessions[id] = Session(descriptor, renderer)
                    mapOf(
                        "session" to id,
                        "pageCount" to renderer.pageCount,
                        "textSupported" to textSupported,
                    )
                }
            }

            "drawPage" -> {
                val id = call.argument<Int>("session")
                val page = call.argument<Int>("page")
                val output = call.argument<String>("output")
                val width = call.argument<Int>("width")
                val region = call.argument<List<Double>>("region")
                if (id == null || page == null || output == null || width == null ||
                    region == null || !isRegion(region)
                ) {
                    return badArguments(result)
                }
                run(result) {
                    drawPage(session(id), page, File(output), width, region)
                    null
                }
            }

            "grayPage" -> {
                val id = call.argument<Int>("session")
                val page = call.argument<Int>("page")
                val width = call.argument<Int>("width")
                if (id == null || page == null || width == null) return badArguments(result)
                run(result) { grayPage(session(id), page, width) }
            }

            "pageText" -> {
                val id = call.argument<Int>("session")
                val page = call.argument<Int>("page")
                if (id == null || page == null) return badArguments(result)
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                    return result.error("unsupported", null, null)
                }
                run(result) { pageText(session(id), page) }
            }

            "selectText" -> {
                val id = call.argument<Int>("session")
                val page = call.argument<Int>("page")
                // No start: from the beginning of the page's text.
                val start = call.argument<List<Double>>("start")
                val stop = call.argument<List<Double>>("stop")
                if (id == null || page == null || stop == null ||
                    (start != null && !isPoint(start)) || !isPoint(stop)
                ) {
                    return badArguments(result)
                }
                if (Build.VERSION.SDK_INT < Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                    return result.error("unsupported", null, null)
                }
                run(result) { selectText(session(id), page, start, stop) }
            }

            "closeSession" -> {
                val id = call.argument<Int>("session") ?: return badArguments(result)
                run(result) {
                    sessions.remove(id)?.close()
                    null
                }
            }

            else -> result.notImplemented()
        }
    }

    fun dispose() {
        drawing.execute {
            sessions.values.forEach { it.close() }
            sessions.clear()
        }
        drawing.shutdown()
    }

    private fun session(id: Int) = sessions[id] ?: throw IllegalStateException("closed")

    // [region] is left, top, right, bottom, as fractions of the page.
    private fun isRegion(region: List<Double>) =
        region.size == 4 &&
            region.all { it in 0.0..1.0 } &&
            region[0] < region[2] &&
            region[1] < region[3]

    // [point] is x, y, as fractions of the page.
    private fun isPoint(point: List<Double>) = point.size == 2 && point.all { it in 0.0..1.0 }

    // The text of page [index] in the order the PDF gives it, each piece
    // with the boxes it covers as fractions of the page (left, top, right,
    // bottom, four numbers per box). The text is the reader's own content:
    // it is returned, never logged.
    @RequiresApi(Build.VERSION_CODES.VANILLA_ICE_CREAM)
    private fun pageText(session: Session, index: Int): Map<String, Any> {
        val renderer = session.renderer
        if (index !in 0 until renderer.pageCount) throw IndexOutOfBoundsException()
        return renderer.openPage(index).use { page ->
            val runs =
                page.textContents.map { content ->
                    mapOf(
                        "text" to content.text,
                        "bounds" to fractions(content.bounds, page),
                    )
                }
            mapOf("runs" to runs)
        }
    }

    // The text selected from [start] to [stop] (fractions of the page) on
    // page [index], with its boxes as in [pageText]; null when nothing
    // there is text. A single point selects the word under it.
    @RequiresApi(Build.VERSION_CODES.VANILLA_ICE_CREAM)
    private fun selectText(
        session: Session,
        index: Int,
        start: List<Double>?,
        stop: List<Double>,
    ): Map<String, Any>? {
        val renderer = session.renderer
        if (index !in 0 until renderer.pageCount) throw IndexOutOfBoundsException()
        return renderer.openPage(index).use { page ->
            fun boundary(point: List<Double>) =
                SelectionBoundary(
                    Point((point[0] * page.width).toInt(), (point[1] * page.height).toInt()),
                )
            val selection = page.selectContent(
                if (start == null) SelectionBoundary(0) else boundary(start),
                boundary(stop),
            )
            val contents = selection?.selectedTextContents.orEmpty()
            if (contents.isEmpty()) return@use null
            mapOf(
                "text" to contents.joinToString("") { it.text },
                "bounds" to fractions(contents.flatMap { it.bounds }, page),
            )
        }
    }

    // [boxes] in page points as fractions of the page, four per box.
    private fun fractions(boxes: List<RectF>, page: PdfRenderer.Page): DoubleArray {
        val width = page.width.toDouble()
        val height = page.height.toDouble()
        val out = DoubleArray(boxes.size * 4)
        boxes.forEachIndexed { i, box ->
            out[i * 4] = box.left / width
            out[i * 4 + 1] = box.top / height
            out[i * 4 + 2] = box.right / width
            out[i * 4 + 3] = box.bottom / height
        }
        return out
    }

    // Draws [region] of page [index] on white, [width] pixels wide, as a PNG.
    private fun drawPage(session: Session, index: Int, output: File, width: Int, region: List<Double>) {
        val renderer = session.renderer
        if (index !in 0 until renderer.pageCount) throw IndexOutOfBoundsException()
        renderer.openPage(index).use { page ->
            val regionWidth = (region[2] - region[0]) * page.width
            val regionHeight = (region[3] - region[1]) * page.height
            // Keeps the region's shape; very tall regions are capped in height.
            var targetWidth = width.coerceIn(1, MAX_PAGE_PIXELS)
            var scale = targetWidth / regionWidth
            if (regionHeight * scale > MAX_PAGE_PIXELS) {
                scale = MAX_PAGE_PIXELS / regionHeight
                targetWidth = (regionWidth * scale).toInt()
            }
            val targetHeight = (regionHeight * scale).toInt()
            val transform =
                Matrix().apply {
                    postTranslate(
                        (-region[0] * page.width).toFloat(),
                        (-region[1] * page.height).toFloat(),
                    )
                    postScale(scale.toFloat(), scale.toFloat())
                }
            val bitmap = render(page, targetWidth, targetHeight, transform)
            try {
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

    // Page [index], [width] pixels wide, as one byte of brightness per
    // pixel (0 black, 255 white), row by row: for finding its margins.
    private fun grayPage(session: Session, index: Int, width: Int): Map<String, Any> {
        val renderer = session.renderer
        if (index !in 0 until renderer.pageCount) throw IndexOutOfBoundsException()
        return renderer.openPage(index).use { page ->
            val targetWidth = width.coerceIn(1, MAX_GRAY_PIXELS)
            val targetHeight =
                (targetWidth.toLong() * page.height / page.width).toInt().coerceIn(1, MAX_GRAY_PIXELS)
            val bitmap = render(page, targetWidth, targetHeight, null)
            try {
                val pixels = IntArray(targetWidth * targetHeight)
                bitmap.getPixels(pixels, 0, targetWidth, 0, 0, targetWidth, targetHeight)
                val gray = ByteArray(pixels.size)
                for (i in pixels.indices) {
                    val pixel = pixels[i]
                    val luma =
                        (Color.red(pixel) * 299 + Color.green(pixel) * 587 + Color.blue(pixel) * 114) / 1000
                    gray[i] = luma.toByte()
                }
                mapOf("width" to targetWidth, "height" to targetHeight, "pixels" to gray)
            } finally {
                bitmap.recycle()
            }
        }
    }

    private fun render(page: PdfRenderer.Page, width: Int, height: Int, transform: Matrix?): Bitmap {
        val bitmap =
            Bitmap.createBitmap(width.coerceAtLeast(1), height.coerceAtLeast(1), Bitmap.Config.ARGB_8888)
        try {
            // PDF pages are transparent where nothing is drawn.
            bitmap.eraseColor(Color.WHITE)
            page.render(bitmap, null, transform, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
        } catch (error: Throwable) {
            bitmap.recycle()
            throw error
        }
        return bitmap
    }

    private fun badArguments(result: MethodChannel.Result) = result.error("bad_arguments", null, null)

    private fun run(result: MethodChannel.Result, body: () -> Any?) {
        drawing.execute {
            val outcome =
                try {
                    Result.success(body())
                } catch (error: Throwable) {
                    Result.failure(error)
                }
            mainHandler.post {
                outcome.fold(
                    onSuccess = { value -> result.success(value) },
                    // No message: it could contain the file location.
                    onFailure = { error -> result.error(errorCode(error), null, null) },
                )
            }
        }
    }

    companion object {
        private val METHODS =
            setOf("openSession", "drawPage", "grayPage", "pageText", "selectText", "closeSession")

        // Page text and selection came with Android 15.
        val textSupported = Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM

        // Longest side of a drawn page: bounds memory for odd page shapes.
        const val MAX_PAGE_PIXELS = 2400

        // Longest side of a page drawn for finding its margins.
        private const val MAX_GRAY_PIXELS = 600

        fun errorCode(error: Throwable) =
            when (error) {
                is SecurityException -> "protected"
                is IndexOutOfBoundsException, is IllegalArgumentException -> "bad_page"
                is IllegalStateException -> "closed"
                is OutOfMemoryError -> "too_large"
                else -> "unreadable"
            }
    }
}

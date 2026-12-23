package dev.localdesk.local_llm_app

import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import java.io.ByteArrayOutputStream
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.label.ImageLabeling
import com.google.mlkit.vision.label.defaults.ImageLabelerOptions
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import kotlin.math.roundToInt

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "dev.localdesk/documents",
            io.flutter.plugin.common.StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue()
        ).setMethodCallHandler { call, result ->
            if (call.method !in setOf("image", "pdf")) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            try {
                val file = File(requireNotNull(call.argument<String>("path")))
                val recognizer = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
                fun read(bitmap: Bitmap): String = try {
                    Tasks.await(recognizer.process(InputImage.fromBitmap(bitmap, 0))).text
                } finally {
                    bitmap.recycle()
                }
                try {
                    if (call.method == "image") {
                        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
                            val scale = minOf(1.0, 2400.0 / maxOf(info.size.width, info.size.height))
                            decoder.setTargetSize(maxOf(1, (info.size.width * scale).roundToInt()),
                                maxOf(1, (info.size.height * scale).roundToInt()))
                            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                        }
                        val labeler = ImageLabeling.getClient(ImageLabelerOptions.DEFAULT_OPTIONS)
                        try {
                            val image = InputImage.fromBitmap(bitmap, 0)
                            val labels = Tasks.await(labeler.process(image)).sortedByDescending { it.confidence }
                                .take(5).map { it.text }
                            val text = Tasks.await(recognizer.process(image)).text
                            val scale = minOf(1.0, 512.0 / maxOf(bitmap.width, bitmap.height))
                            val previewBitmap = Bitmap.createScaledBitmap(
                                bitmap,
                                maxOf(1, (bitmap.width * scale).roundToInt()),
                                maxOf(1, (bitmap.height * scale).roundToInt()),
                                true
                            )
                            val preview = ByteArrayOutputStream().use { output ->
                                previewBitmap.compress(Bitmap.CompressFormat.JPEG, 82, output)
                                output.toByteArray()
                            }
                            if (previewBitmap !== bitmap) previewBitmap.recycle()
                            result.success(mapOf("text" to text, "labels" to labels, "preview" to preview))
                        } finally {
                            labeler.close()
                            bitmap.recycle()
                        }
                    } else {
                        val pages = mutableListOf<String>()
                        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY).use { fd ->
                            PdfRenderer(fd).use { pdf ->
                                require(pdf.pageCount <= 100) { "Choose a PDF of 100 pages or fewer." }
                                for (i in 0 until pdf.pageCount) {
                                    pdf.openPage(i).use { page ->
                                        val scale = 1800.0 / maxOf(page.width, page.height)
                                        val bitmap = Bitmap.createBitmap(maxOf(1, (page.width * scale).roundToInt()),
                                            maxOf(1, (page.height * scale).roundToInt()), Bitmap.Config.ARGB_8888)
                                        bitmap.eraseColor(Color.WHITE)
                                        page.render(bitmap, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                                        pages.add(read(bitmap))
                                    }
                                }
                            }
                        }
                        result.success(pages)
                    }
                } finally {
                    recognizer.close()
                }
            } catch (e: Exception) {
                result.error("DOCUMENT", e.localizedMessage ?: "Could not read this file.", null)
            }
        }
    }
}

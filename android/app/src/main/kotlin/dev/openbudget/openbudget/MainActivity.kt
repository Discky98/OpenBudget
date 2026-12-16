package dev.openbudget.openbudget

import android.net.Uri
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "openbudget/ocr")
            .setMethodCallHandler { call, result ->
                val path = call.arguments as? String
                if (call.method != "read" || path == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                try {
                    val input = InputImage.fromFilePath(this, Uri.fromFile(File(path)))
                    val reader = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
                    reader.process(input)
                        .addOnSuccessListener { text ->
                            val lines = text.textBlocks.flatMap { it.lines }
                                .sortedBy { it.boundingBox?.centerY() ?: 0 }
                            result.success(lines.joinToString("\n") { it.text })
                        }
                        .addOnFailureListener { result.error("ocr", "Unable to read receipt", null) }
                        .addOnCompleteListener { reader.close() }
                } catch (error: Exception) {
                    result.error("image", "Unable to open image", null)
                }
            }
    }
}

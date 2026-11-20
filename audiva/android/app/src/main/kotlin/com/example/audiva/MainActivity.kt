package com.example.audiva

import android.net.Uri
import io.flutter.embedding.engine.FlutterEngine
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream

class MainActivity : AudioServiceActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "audiva/local_files")
            .setMethodCallHandler { call, result ->
                if (call.method != "copyContentUri") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val uriText = call.argument<String>("uri")
                val destinationPath = call.argument<String>("destination")
                if (uriText == null || destinationPath == null) {
                    result.error("INVALID_ARGUMENT", "Missing file URI or destination", null)
                    return@setMethodCallHandler
                }
                try {
                    val destination = File(destinationPath)
                    destination.parentFile?.mkdirs()
                    contentResolver.openInputStream(Uri.parse(uriText)).use { input ->
                        if (input == null) throw IllegalStateException("Could not open selected audio file")
                        FileOutputStream(destination).use { output -> input.copyTo(output) }
                    }
                    result.success(null)
                } catch (error: Exception) {
                    result.error("COPY_FAILED", error.message, null)
                }
            }
    }
}

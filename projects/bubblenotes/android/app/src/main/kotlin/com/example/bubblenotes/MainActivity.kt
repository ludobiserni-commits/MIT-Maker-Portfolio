package com.example.bubblenotes

import android.content.Intent
import android.net.Uri
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.MethodChannel
import java.io.File

private const val OPEN_BNOTE_CHANNEL = "bubblenotes/open_bnote"

class MainActivity : FlutterActivity() {
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, OPEN_BNOTE_CHANNEL)
        channel?.setMethodCallHandler { call, result ->
            if (call.method == "getPendingFilePath") {
                result.success(copyBnoteUri(intent?.data))
            } else {
                result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        copyBnoteUri(intent.data)?.let { path ->
            channel?.invokeMethod("openBnote", path)
        }
    }

    private fun copyBnoteUri(uri: Uri?): String? {
        if (uri == null) return null
        if (uri.scheme == "file") return uri.path
        return try {
            val destination = File(cacheDir, "opened_${System.currentTimeMillis()}.bnote")
            contentResolver.openInputStream(uri)?.use { input ->
                destination.outputStream().use { output -> input.copyTo(output) }
            } ?: return null
            destination.absolutePath
        } catch (_: Exception) {
            null
        }
    }
}

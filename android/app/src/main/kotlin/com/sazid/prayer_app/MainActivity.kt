package com.sazid.prayer_app

import android.app.Activity
import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException

/** Also opens Android's save and open windows for the backup file. */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var content: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.sazid.prayer_app/files")
            .setMethodCallHandler { call, result ->
                if (pending != null) {
                    result.error("busy", "A file window is already open", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "save" -> {
                        content = call.argument<String>("content")
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("application/json")
                            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        start(intent, SAVE, result)
                    }
                    "open" -> {
                        // Some file managers do not mark JSON files as JSON.
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        start(intent, OPEN, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun start(intent: Intent, request: Int, result: MethodChannel.Result) {
        try {
            startActivityForResult(intent, request)
            pending = result
        } catch (e: Exception) {
            result.error("unavailable", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE && requestCode != OPEN) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        pending = null
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (uri == null) {
            result.success(if (requestCode == SAVE) false else null)
            return
        }
        try {
            if (requestCode == SAVE) {
                val bytes = content!!.toByteArray(Charsets.UTF_8)
                contentResolver.openOutputStream(uri, "wt")!!.use { it.write(bytes) }
                result.success(true)
            } else {
                result.success(read(uri))
            }
        } catch (e: Exception) {
            result.error("io", e.message, null)
        } finally {
            content = null
        }
    }

    /** Stops early if the chosen file is far too big to be a backup. */
    private fun read(uri: android.net.Uri): String {
        val text = ByteArrayOutputStream()
        contentResolver.openInputStream(uri)!!.use { input ->
            val buffer = ByteArray(8192)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                text.write(buffer, 0, count)
                if (text.size() > MAX_BYTES) throw IOException("File too large")
            }
        }
        return text.toString("UTF-8")
    }

    private companion object {
        const val SAVE = 7001
        const val OPEN = 7002
        const val MAX_BYTES = 10 * 1024 * 1024
    }
}

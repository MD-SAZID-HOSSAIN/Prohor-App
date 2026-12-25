package com.sazid.prayer_app

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.widget.Toast
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.io.IOException
import java.security.GeneralSecurityException
import kotlin.concurrent.thread

/** Also opens Android's save and open windows for the backup file. */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private val pendingExport by lazy { PendingExport(cacheDir) }

    /** The locked file last chosen, waiting for its password. */
    private var locked: ByteArray? = null

    /** A password is being worked through, which takes a moment. */
    private var busy = false

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.sazid.prayer_app/files")
            .setMethodCallHandler { call, result ->
                if (pending != null || busy) {
                    result.error("busy", "A file window is already open", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "save" -> {
                        val content = call.argument<String>("content")!!
                        val password = call.argument<String>("password")
                        val name = call.argument<String>("name")
                        inBackground(result) {
                            val plain = content.toByteArray(Charsets.UTF_8)
                            pendingExport.keep(
                                if (password.isNullOrEmpty()) {
                                    plain
                                } else {
                                    BackupCipher.lock(plain, password.toCharArray())
                                },
                            );
                            {
                                val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                                    .addCategory(Intent.CATEGORY_OPENABLE)
                                    .setType(
                                        if (password.isNullOrEmpty()) {
                                            "application/json"
                                        } else {
                                            "application/octet-stream"
                                        },
                                    )
                                    .putExtra(Intent.EXTRA_TITLE, name)
                                start(intent, SAVE, result)
                            }
                        }
                    }
                    "unlock" -> {
                        val file = locked
                        val password = call.argument<String>("password")!!
                        if (file == null) {
                            result.error("io", "Choose the file again", null)
                        } else {
                            inBackground(result) {
                                val plain = BackupCipher.unlock(file, password.toCharArray())
                                val text = plain.toString(Charsets.UTF_8);
                                {
                                    locked = null
                                    result.success(text)
                                }
                            }
                        }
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
            if (request == SAVE) pendingExport.discard()
            result.error("unavailable", e.message, null)
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE && requestCode != OPEN) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (requestCode == SAVE) finishSave(uri) else finishOpen(uri)
    }

    /**
     * There is no [pending] if Android closed the app while the window was open.
     * The file is still written; only the screen cannot be told.
     */
    private fun finishSave(uri: Uri?) {
        val result = pending
        pending = null
        try {
            if (uri == null) {
                result?.success(false)
                return
            }
            val written = contentResolver.openOutputStream(uri, "wt")!!.use {
                pendingExport.writeTo(it)
            }
            if (!written) throw IOException("Nothing to write")
            if (result == null) say("Backup saved") else result.success(true)
        } catch (e: Exception) {
            if (result == null) {
                say("Could not save the backup")
            } else {
                result.error("io", e.message, null)
            }
        } finally {
            pendingExport.discard()
        }
    }

    private fun finishOpen(uri: Uri?) {
        val result = pending
        pending = null
        if (result == null) {
            // Android closed the app while the window was open: there is no
            // one left to hand the file to.
            if (uri != null) say("Nothing was imported. Tap Import again.")
            return
        }
        if (uri == null) {
            result.success(null)
            return
        }
        try {
            val file = read(uri)
            if (BackupCipher.isLocked(file)) {
                locked = file
                result.error("locked", "This file has a password", null)
            } else {
                result.success(file.toString(Charsets.UTF_8))
            }
        } catch (e: Exception) {
            result.error("io", e.message, null)
        }
    }

    /**
     * Runs [work] off the screen's thread, and then what it returns back on it.
     * A wrong password is reported as such.
     */
    private fun inBackground(result: MethodChannel.Result, work: () -> () -> Unit) {
        busy = true
        thread {
            val then: () -> Unit = try {
                work()
            } catch (e: GeneralSecurityException) {
                { result.error("password", e.message, null) }
            } catch (e: Exception) {
                { result.error("io", e.message, null) }
            }
            runOnUiThread {
                busy = false
                then()
            }
        }
    }

    private fun say(message: String) =
        Toast.makeText(this, message, Toast.LENGTH_LONG).show()

    /** Stops early if the chosen file is far too big to be a backup. */
    private fun read(uri: Uri): ByteArray {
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
        return text.toByteArray()
    }

    private companion object {
        const val SAVE = 7001
        const val OPEN = 7002
        const val MAX_BYTES = 10 * 1024 * 1024
    }
}

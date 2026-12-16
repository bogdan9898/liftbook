package dev.bogdan.liftbook

import android.app.Activity
import android.content.Intent
import android.net.Uri
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Saves and opens backup files with Android's own document dialogs (the
 * user picks the place: Downloads, Drive, ...). No storage permission is
 * needed: the app can only touch the one file the user chose.
 *
 * Channel "liftbook/files":
 * - saveText(name, text): asks where to save, writes [text]. Returns true,
 *   or false if the user cancelled.
 * - openText(): asks for a file and returns its text, or null if cancelled.
 */
class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    private var textToSave: String? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "liftbook/files")
            .setMethodCallHandler { call, result ->
                if (pending != null) {
                    result.error("busy", "A file dialog is already open.", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "saveText" -> {
                        pending = result
                        textToSave = call.argument<String>("text")
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("application/json")
                            .putExtra(Intent.EXTRA_TITLE, call.argument<String>("name"))
                        startActivityForResult(intent, SAVE)
                    }
                    "openText" -> {
                        pending = result
                        // Any type: some apps (e.g. Drive) don't label .json
                        // files as application/json.
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT)
                            .addCategory(Intent.CATEGORY_OPENABLE)
                            .setType("*/*")
                        startActivityForResult(intent, OPEN)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("FlutterActivity is not a ComponentActivity, so no ActivityResult API")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != SAVE && requestCode != OPEN) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = pending ?: return
        val text = textToSave
        pending = null
        textToSave = null
        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            result.success(if (requestCode == SAVE) false else null)
            return
        }
        // File I/O off the main thread; the answer goes back on it.
        Thread {
            try {
                val answer: Any? = if (requestCode == SAVE) {
                    write(uri, text ?: "")
                    true
                } else {
                    read(uri)
                }
                runOnUiThread { result.success(answer) }
            } catch (e: Exception) {
                runOnUiThread { result.error("io", e.message ?: e.toString(), null) }
            }
        }.start()
    }

    private fun write(uri: Uri, text: String) {
        // "wt": truncate, in case the user picked an existing, longer file.
        val stream = contentResolver.openOutputStream(uri, "wt")
            ?: throw IllegalStateException("Can't write to that file.")
        stream.use { it.write(text.toByteArray(Charsets.UTF_8)) }
    }

    private fun read(uri: Uri): String {
        val stream = contentResolver.openInputStream(uri)
            ?: throw IllegalStateException("Can't read that file.")
        return stream.use { input ->
            // A backup is a few MB at most; don't load a picked video.
            val out = java.io.ByteArrayOutputStream()
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val n = input.read(buffer)
                if (n < 0) break
                out.write(buffer, 0, n)
                if (out.size() > MAX_BYTES) {
                    throw IllegalStateException("That file is too big to be a Liftbook backup.")
                }
            }
            out.toString("UTF-8")
        }
    }

    private companion object {
        const val SAVE = 4101
        const val OPEN = 4102
        const val MAX_BYTES = 50 * 1024 * 1024
    }
}

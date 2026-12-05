package com.example.sealed_flutter

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.WindowManager
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterFragmentActivity() {
    private var pickerResult: MethodChannel.Result? = null

    private val picker = registerForActivityResult(ActivityResultContracts.StartActivityForResult()) { response ->
        val completion = pickerResult ?: return@registerForActivityResult
        if (response.resultCode != Activity.RESULT_OK) {
            pickerResult = null
            completion.success(emptyList<Map<String, String>>())
            return@registerForActivityResult
        }

        val selection = response.data
        val uris = selection?.clipData?.let { clips ->
            List(clips.itemCount) { index -> clips.getItemAt(index).uri }
        } ?: listOfNotNull(selection?.data)

        Thread {
            val results = uris.distinct().map { uri ->
                try {
                    stage(uri)
                } catch (_: Exception) {
                    mapOf("error" to "A selected file could not be read.")
                }
            }
            runOnUiThread {
                pickerResult = null
                completion.success(results)
            }
        }.start()
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sealed/private_storage")
            .setMethodCallHandler { call, result ->
                if (call.method != "pickFiles") {
                    result.notImplemented()
                } else if (pickerResult != null) {
                    result.error("picker_busy", "The file picker is already open.", null)
                } else {
                    pickerResult = result
                    try {
                        picker.launch(Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                            putExtra(Intent.EXTRA_MIME_TYPES, arrayOf(
                                "image/*", "video/*", "application/pdf", "text/plain"
                            ))
                        })
                    } catch (_: Exception) {
                        pickerResult = null
                        result.error("picker_unavailable", "The file picker is unavailable.", null)
                    }
                }
            }
    }

    private fun stage(uri: Uri): Map<String, String> {
        val name = contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
            ?.use { cursor -> if (cursor.moveToFirst()) cursor.getString(0) else null }
            ?: throw IOException("Missing display name")

        val folder = File(cacheDir, "sealed-import").apply { mkdirs() }
        val file = File.createTempFile("selection-", ".tmp", folder)
        try {
            contentResolver.openInputStream(uri)?.use { source ->
                file.outputStream().use { output ->
                    val buffer = ByteArray(64 * 1024)
                    var remaining = 32 * 1024 * 1024
                    while (true) {
                        val count = source.read(buffer)
                        if (count == -1) break
                        if (count > remaining) {
                            file.delete()
                            return mapOf("error" to "A file exceeds the 32 MB limit.")
                        }
                        output.write(buffer, 0, count)
                        remaining -= count
                    }
                }
            } ?: throw IOException("Missing file stream")
            return mapOf("path" to file.path, "name" to name)
        } catch (failure: Exception) {
            file.delete()
            throw failure
        }
    }
}

package com.tuushars.sealed

import android.Manifest
import android.app.Activity
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.OpenableColumns
import android.view.WindowManager
import androidx.activity.result.contract.ActivityResultContracts
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import java.io.File
import java.io.IOException
import java.security.GeneralSecurityException
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterFragmentActivity() {
    private var pickerResult: MethodChannel.Result? = null

    private var cameraPermissionResult: MethodChannel.Result? = null
    private val cameraPermission = registerForActivityResult(ActivityResultContracts.RequestPermission()) { granted ->
        cameraPermissionResult?.success(granted)
        cameraPermissionResult = null
    }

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
        configureLauncherIcons(flutterEngine)
        configurePinCrypto(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sealed/intruder_camera")
            .setMethodCallHandler { call, result ->
                val granted = checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
                when (call.method) {
                    "authorized" -> result.success(granted)
                    "authorize" -> {
                        if (granted) {
                            result.success(true)
                        } else if (cameraPermissionResult != null) {
                            result.success(false)
                        } else {
                            cameraPermissionResult = result
                            try {
                                cameraPermission.launch(Manifest.permission.CAMERA)
                            } catch (_: Exception) {
                                cameraPermissionResult = null
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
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

    private fun configurePinCrypto(engine: FlutterEngine) {
        val messenger = engine.dartExecutor.binaryMessenger
        MethodChannel(
            messenger,
            "sealed/pin_crypto",
            StandardMethodCodec.INSTANCE,
            messenger.makeBackgroundTaskQueue(),
        ).setMethodCallHandler { call, result ->
            if (call.method != "derive" || Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val pin = call.argument<String>("pin")
            val salt = call.argument<ByteArray>("salt")
            val iterations = call.argument<Int>("iterations")
            if (pin == null || salt == null || iterations == null || iterations <= 0) {
                result.error("invalid_arguments", null, null)
                return@setMethodCallHandler
            }
            val spec = PBEKeySpec(pin.toCharArray(), salt, iterations, 256)
            try {
                val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                result.success(factory.generateSecret(spec).encoded)
            } catch (_: GeneralSecurityException) {
                result.error("pin_derivation_failed", null, null)
            } finally {
                spec.clearPassword()
            }
        }
    }

    private fun configureLauncherIcons(engine: FlutterEngine) {
        val namespace = MainActivity::class.java.name.substringBeforeLast('.')
        val icons = listOf("sealed", "calculator", "health", "clock", "calendar")
            .associateWith { ComponentName(packageName, "$namespace.Launcher${it.replaceFirstChar { c -> c.uppercaseChar() }}") }
        MethodChannel(engine.dartExecutor.binaryMessenger, "sealed/launcher_icon")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "current" -> result.success(icons.entries.firstOrNull { (name, component) ->
                        when (packageManager.getComponentEnabledSetting(component)) {
                            PackageManager.COMPONENT_ENABLED_STATE_DEFAULT -> name == "sealed"
                            PackageManager.COMPONENT_ENABLED_STATE_ENABLED -> true
                            else -> false
                        }
                    }?.key ?: "sealed")
                    "select" -> {
                        val name = call.arguments as? String
                        val selected = name?.let(icons::get)
                        if (selected == null) {
                            result.error("unknown_icon", null, null)
                            return@setMethodCallHandler
                        }
                        try {
                            val keepRunning = PackageManager.DONT_KILL_APP
                            val enabled = PackageManager.COMPONENT_ENABLED_STATE_ENABLED
                            val disabled = PackageManager.COMPONENT_ENABLED_STATE_DISABLED
                            if (Build.VERSION.SDK_INT >= 33) {
                                packageManager.setComponentEnabledSettings(icons.values.map { component ->
                                    PackageManager.ComponentEnabledSetting(
                                        component,
                                        if (component == selected) enabled else disabled,
                                        keepRunning,
                                    )
                                })
                            } else {
                                // Enable the replacement first so the launcher always has an entry.
                                packageManager.setComponentEnabledSetting(selected, enabled, keepRunning)
                                for (component in icons.values) {
                                    if (component != selected) {
                                        packageManager.setComponentEnabledSetting(component, disabled, keepRunning)
                                    }
                                }
                            }
                            result.success(null)
                        } catch (_: Exception) {
                            result.error("icon_change_failed", null, null)
                        }
                    }
                    else -> result.notImplemented()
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

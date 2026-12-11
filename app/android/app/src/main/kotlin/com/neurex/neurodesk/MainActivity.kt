package com.neurex.neurodesk

import android.Manifest
import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioManager
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Environment
import android.os.PowerManager
import android.provider.MediaStore
import android.provider.Settings
import android.util.DisplayMetrics
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {

    companion object {
        private const val METHOD_CHANNEL = "com.neurex.neurodesk/native"
        private const val FRAMES_CHANNEL = "com.neurex.neurodesk/frames"
        private const val EVENTS_CHANNEL = "com.neurex.neurodesk/events"
        private const val REQ_MEDIA_PROJECTION = 9101
        private const val REQ_PERMISSION = 9102
        private const val REQ_PICK_FILES = 9103
    }

    private var pendingProjectionResult: MethodChannel.Result? = null
    private var pendingPermResult: MethodChannel.Result? = null
    private var pendingPickFilesResult: MethodChannel.Result? = null
    private var framesSink: EventChannel.EventSink? = null
    private var eventsSink: EventChannel.EventSink? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                handleMethodCall(call, result)
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, FRAMES_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    framesSink = events
                    ScreenCaptureService.frameListener = { bytes ->
                        framesSink?.success(bytes)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    ScreenCaptureService.frameListener = null
                    framesSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, EVENTS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventsSink = events
                    ScreenCaptureService.stateListener = { eventName ->
                        eventsSink?.success(eventName)
                    }
                }

                override fun onCancel(arguments: Any?) {
                    ScreenCaptureService.stateListener = null
                    eventsSink = null
                }
            })
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getDeviceInfo" -> {
                val (w, h) = getScreenDimensions()
                val manufacturer = Build.MANUFACTURER.replaceFirstChar { it.uppercase() }
                val model = Build.MODEL
                val deviceName = if (model.startsWith(manufacturer, ignoreCase = true)) {
                    model
                } else {
                    "$manufacturer $model"
                }
                result.success(
                    mapOf(
                        "deviceName" to deviceName,
                        "manufacturer" to manufacturer,
                        "model" to model,
                        "sdkInt" to Build.VERSION.SDK_INT,
                        "androidRelease" to Build.VERSION.RELEASE,
                        "screenWidth" to w,
                        "screenHeight" to h
                    )
                )
            }

            "checkPermissions" -> {
                val notifGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    hasPerm(Manifest.permission.POST_NOTIFICATIONS)
                } else true
                val cameraGranted = hasPerm(Manifest.permission.CAMERA)
                val micGranted = hasPerm(Manifest.permission.RECORD_AUDIO)
                val storageGranted = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    hasPerm(Manifest.permission.READ_MEDIA_IMAGES)
                } else {
                    hasPerm(Manifest.permission.READ_EXTERNAL_STORAGE)
                }
                val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                val batteryIgnored = pm.isIgnoringBatteryOptimizations(packageName)

                result.success(
                    mapOf(
                        "accessibilityEnabled" to NeuroAccessibilityService.isEnabled(),
                        "overlayEnabled" to Settings.canDrawOverlays(this),
                        "notificationEnabled" to notifGranted,
                        "cameraEnabled" to cameraGranted,
                        "micEnabled" to micGranted,
                        "storageEnabled" to storageGranted,
                        "batteryIgnored" to batteryIgnored,
                        "isCapturing" to ScreenCaptureService.isRunning
                    )
                )
            }

            "requestPermission" -> {
                val perm = call.argument<String>("permission") ?: ""
                val androidPerm = when (perm) {
                    "notification" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        Manifest.permission.POST_NOTIFICATIONS
                    } else {
                        result.success(true); return
                    }
                    "camera" -> Manifest.permission.CAMERA
                    "mic" -> Manifest.permission.RECORD_AUDIO
                    "storage" -> if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                        Manifest.permission.READ_MEDIA_IMAGES
                    } else {
                        Manifest.permission.READ_EXTERNAL_STORAGE
                    }
                    else -> {
                        result.success(false); return
                    }
                }
                if (hasPerm(androidPerm)) {
                    result.success(true)
                } else {
                    pendingPermResult = result
                    ActivityCompat.requestPermissions(this, arrayOf(androidPerm), REQ_PERMISSION)
                }
            }

            "openAccessibilitySettings" -> {
                startActivity(Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                })
                result.success(true)
            }

            "openOverlaySettings" -> {
                startActivity(
                    Intent(
                        Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                        Uri.parse("package:$packageName")
                    ).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK }
                )
                result.success(true)
            }

            "openBatteryOptimizationSettings" -> {
                try {
                    startActivity(
                        Intent(
                            Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS,
                            Uri.parse("package:$packageName")
                        ).apply { flags = Intent.FLAG_ACTIVITY_NEW_TASK }
                    )
                    result.success(true)
                } catch (_: Throwable) {
                    startActivity(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                    })
                    result.success(true)
                }
            }

            "requestScreenCapture" -> {
                if (ScreenCaptureService.isRunning) {
                    result.success(true)
                    return
                }
                if (pendingProjectionResult != null) {
                    result.error("BUSY", "Screen capture prompt already open", null)
                    return
                }
                val projectionManager =
                    getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
                pendingProjectionResult = result
                startActivityForResult(
                    projectionManager.createScreenCaptureIntent(),
                    REQ_MEDIA_PROJECTION
                )
            }

            "stopScreenCapture" -> {
                startService(Intent(this, ScreenCaptureService::class.java).apply {
                    action = ScreenCaptureService.ACTION_STOP
                })
                result.success(true)
            }

            "setStreamQuality" -> {
                val maxWidth = call.argument<Int>("maxWidth") ?: 720
                val quality = call.argument<Int>("jpegQuality") ?: 62
                val fps = call.argument<Int>("fps") ?: 15
                ScreenCaptureService.targetMaxWidth = maxWidth.coerceIn(360, 1080)
                ScreenCaptureService.jpegQuality = quality.coerceIn(25, 92)
                ScreenCaptureService.minFrameIntervalMs = (1000L / fps.coerceIn(5, 30))
                result.success(true)
            }

            "performControl" -> {
                val action = call.argument<String>("action") ?: ""
                if (action == "volume") {
                    val dir = call.argument<String>("direction") ?: "up"
                    val am = getSystemService(Context.AUDIO_SERVICE) as AudioManager
                    when (dir) {
                        "up" -> am.adjustStreamVolume(
                            AudioManager.STREAM_MUSIC,
                            AudioManager.ADJUST_RAISE,
                            AudioManager.FLAG_SHOW_UI
                        )
                        "down" -> am.adjustStreamVolume(
                            AudioManager.STREAM_MUSIC,
                            AudioManager.ADJUST_LOWER,
                            AudioManager.FLAG_SHOW_UI
                        )
                        "mute" -> am.adjustStreamVolume(
                            AudioManager.STREAM_MUSIC,
                            AudioManager.ADJUST_TOGGLE_MUTE,
                            AudioManager.FLAG_SHOW_UI
                        )
                    }
                    result.success(true)
                    return
                }

                val service = NeuroAccessibilityService.instance
                if (service == null) {
                    result.success(false)
                    return
                }
                val handled = when (action) {
                    "tap" -> service.performTap(
                        call.argument<Double>("x") ?: 0.5,
                        call.argument<Double>("y") ?: 0.5
                    )
                    "double_tap" -> service.performDoubleTap(
                        call.argument<Double>("x") ?: 0.5,
                        call.argument<Double>("y") ?: 0.5
                    )
                    "long_press", "right_click" -> service.performLongPress(
                        call.argument<Double>("x") ?: 0.5,
                        call.argument<Double>("y") ?: 0.5
                    )
                    "swipe", "drag_drop", "scroll" -> service.performSwipe(
                        call.argument<Double>("startX") ?: 0.5,
                        call.argument<Double>("startY") ?: 0.5,
                        call.argument<Double>("endX") ?: 0.5,
                        call.argument<Double>("endY") ?: 0.5,
                        (call.argument<Int>("durationMs") ?: 280).toLong()
                    )
                    "global_action" -> service.performGlobal(call.argument<String>("key") ?: "")
                    "text_input" -> service.inputText(call.argument<String>("text") ?: "")
                    else -> false
                }
                result.success(handled)
            }

            "saveScreenshotToGallery" -> {
                val bytes = call.argument<ByteArray>("bytes")
                val filename = call.argument<String>("filename") ?: "NeuroDesk_${System.currentTimeMillis()}.jpg"
                if (bytes == null || bytes.isEmpty()) {
                    result.success(null)
                    return
                }
                try {
                    val values = ContentValues().apply {
                        put(MediaStore.Images.Media.DISPLAY_NAME, filename)
                        put(MediaStore.Images.Media.MIME_TYPE, "image/jpeg")
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                            put(MediaStore.Images.Media.RELATIVE_PATH, "${Environment.DIRECTORY_PICTURES}/NeuroDesk")
                        }
                    }
                    val uri = contentResolver.insert(MediaStore.Images.Media.EXTERNAL_CONTENT_URI, values)
                    if (uri != null) {
                        contentResolver.openOutputStream(uri)?.use { it.write(bytes) }
                        result.success(uri.toString())
                    } else {
                        result.success(null)
                    }
                } catch (e: Throwable) {
                    result.success(null)
                }
            }

            "getNeuroDeskDirectory" -> {
                val dir = File(getExternalFilesDir(null) ?: filesDir, "NeuroDesk")
                if (!dir.exists()) dir.mkdirs()
                result.success(dir.absolutePath)
            }

            "pickFiles" -> {
                if (pendingPickFilesResult != null) {
                    result.success(emptyList<String>())
                    return
                }
                pendingPickFilesResult = result
                val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                    addCategory(Intent.CATEGORY_OPENABLE)
                    type = "*/*"
                    putExtra(Intent.EXTRA_ALLOW_MULTIPLE, true)
                }
                startActivityForResult(intent, REQ_PICK_FILES)
            }

            "setClipboard" -> {
                val text = call.argument<String>("text") ?: ""
                val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                clipboard.setPrimaryClip(ClipData.newPlainText("NeuroDesk", text))
                result.success(true)
            }

            "getClipboard" -> {
                val clipboard = getSystemService(Context.CLIPBOARD_SERVICE) as ClipboardManager
                val clip = clipboard.primaryClip
                val text = if (clip != null && clip.itemCount > 0) {
                    clip.getItemAt(0).coerceToText(this)?.toString() ?: ""
                } else ""
                result.success(text)
            }

            else -> result.notImplemented()
        }
    }

    private fun hasPerm(permission: String): Boolean {
        return ContextCompat.checkSelfPermission(this, permission) == PackageManager.PERMISSION_GRANTED
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_MEDIA_PROJECTION) {
            val res = pendingProjectionResult
            pendingProjectionResult = null
            if (res == null) return

            if (resultCode == Activity.RESULT_OK && data != null) {
                val startIntent = Intent(this, ScreenCaptureService::class.java).apply {
                    action = ScreenCaptureService.ACTION_START
                    putExtra(ScreenCaptureService.EXTRA_RESULT_CODE, resultCode)
                    putExtra(ScreenCaptureService.EXTRA_RESULT_DATA, data)
                }
                ContextCompat.startForegroundService(this, startIntent)
                res.success(true)
            } else {
                res.success(false)
            }
        } else if (requestCode == REQ_PICK_FILES) {
            val res = pendingPickFilesResult
            pendingPickFilesResult = null
            if (res == null) return
            if (resultCode != Activity.RESULT_OK || data == null) {
                res.success(emptyList<String>())
                return
            }
            val paths = mutableListOf<String>()
            val cacheDir = File(cacheDir, "picked").apply { if (!exists()) mkdirs() }
            val clipData = data.clipData
            if (clipData != null) {
                for (i in 0 until clipData.itemCount) {
                    copyUriToCache(clipData.getItemAt(i).uri, cacheDir)?.let { paths.add(it) }
                }
            } else {
                data.data?.let { copyUriToCache(it, cacheDir)?.let { p -> paths.add(p) } }
            }
            res.success(paths)
        }
    }

    private fun copyUriToCache(uri: Uri, dir: File): String? {
        return try {
            var name = "file_${System.currentTimeMillis()}"
            contentResolver.query(uri, null, null, null, null)?.use { cursor ->
                val idx = cursor.getColumnIndex(android.provider.OpenableColumns.DISPLAY_NAME)
                if (idx >= 0 && cursor.moveToFirst()) {
                    name = cursor.getString(idx) ?: name
                }
            }
            val outFile = File(dir, name)
            contentResolver.openInputStream(uri)?.use { input ->
                outFile.outputStream().use { output -> input.copyTo(output) }
            }
            outFile.absolutePath
        } catch (_: Throwable) {
            null
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_PERMISSION) {
            val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermResult?.success(granted)
            pendingPermResult = null
        }
    }

    private fun getScreenDimensions(): Pair<Int, Int> {
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = wm.currentWindowMetrics.bounds
            Pair(bounds.width(), bounds.height())
        } else {
            val metrics = DisplayMetrics()
            @Suppress("DEPRECATION")
            wm.defaultDisplay.getRealMetrics(metrics)
            Pair(metrics.widthPixels, metrics.heightPixels)
        }
    }
}

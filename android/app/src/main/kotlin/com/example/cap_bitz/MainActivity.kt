package com.example.cap_bitz

import android.os.StatFs
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.example.cap_bitz/device_info",
        ).setMethodCallHandler { call, result ->
            if (call.method == "getAvailableStorageBytes") {
                val path = call.argument<String>("path") ?: filesDir.absolutePath
                try {
                    val stat = StatFs(path)
                    result.success(stat.availableBytes)
                } catch (e: Exception) {
                    result.error("STORAGE_ERROR", e.message, null)
                }
            } else {
                result.notImplemented()
            }
        }
    }
}

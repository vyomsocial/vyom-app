package com.connect.vyom

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.connect.vyom/call_foreground_service",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val intent = Intent(this, CallForegroundService::class.java).apply {
                        putExtra(
                            CallForegroundService.EXTRA_IS_VIDEO,
                            call.argument<Boolean>("isVideo") ?: false,
                        )
                        putExtra(
                            CallForegroundService.EXTRA_REMOTE_NAME,
                            call.argument<String>("remoteName") ?: "VYOM member",
                        )
                    }
                    try {
                        if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.O) {
                            startForegroundService(intent)
                        } else {
                            startService(intent)
                        }
                        result.success(null)
                    } catch (_: Exception) {
                        result.error("call_service_start_failed", "Could not start the active call service.", null)
                    }
                }
                "stop" -> {
                    stopService(Intent(this, CallForegroundService::class.java))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}

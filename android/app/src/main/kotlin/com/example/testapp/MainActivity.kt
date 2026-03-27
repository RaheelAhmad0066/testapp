package com.example.testapp

import android.content.Intent
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private val STREAM_CHANNEL = "com.example.testapp/stream_service"
    private val SCREEN_CHANNEL = "com.example.testapp/screen_share"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Camera stream service
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, STREAM_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startService" -> {
                        startFgService(StreamForegroundService::class.java,
                            StreamForegroundService.ACTION_START)
                        result.success(null)
                    }
                    "stopService" -> {
                        startService(Intent(this, StreamForegroundService::class.java).apply {
                            action = StreamForegroundService.ACTION_STOP
                        })
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        // Screen share service
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, SCREEN_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "startScreenShareService" -> {
                        startFgService(ScreenShareForegroundService::class.java,
                            ScreenShareForegroundService.ACTION_START)
                        result.success(null)
                    }
                    "stopScreenShare" -> {
                        startService(Intent(this, ScreenShareForegroundService::class.java).apply {
                            action = ScreenShareForegroundService.ACTION_STOP
                        })
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun startFgService(cls: Class<*>, action: String) {
        val intent = Intent(this, cls).apply { this.action = action }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }
}

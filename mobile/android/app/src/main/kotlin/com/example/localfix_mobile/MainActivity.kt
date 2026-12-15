package com.example.localfix_mobile

import android.content.Intent
import android.content.pm.ApplicationInfo
import android.os.Debug
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val securityChannel = "com.localfix.security/check"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, securityChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "checkSecurity" -> {
                        val usbDebugging = try {
                            Settings.Global.getInt(
                                contentResolver,
                                Settings.Global.ADB_ENABLED,
                                0
                            ) == 1
                        } catch (_: Exception) {
                            false
                        }
                        val debuggerAttached =
                            Debug.isDebuggerConnected() || Debug.waitingForDebugger()
                        val isDebuggableApk =
                            (applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0

                        result.success(
                            mapOf(
                                "usbDebugging" to usbDebugging,
                                "debuggerAttached" to debuggerAttached,
                                "isDebuggableApk" to isDebuggableApk,
                                "blocked" to (usbDebugging || debuggerAttached)
                            )
                        )
                    }
                    "openDeveloperSettings" -> {
                        try {
                            val intent = Intent(Settings.ACTION_APPLICATION_DEVELOPMENT_SETTINGS)
                            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                            startActivity(intent)
                            result.success(true)
                        } catch (_: Exception) {
                            try {
                                val fallback = Intent(Settings.ACTION_SETTINGS)
                                fallback.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                                startActivity(fallback)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }
}

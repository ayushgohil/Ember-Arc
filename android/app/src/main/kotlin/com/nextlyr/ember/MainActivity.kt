package com.nextlyr.ember

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.nextlyr.ember/app_info")
            .setMethodCallHandler { call, result ->
                if (call.method == "version") {
                    try {
                        @Suppress("DEPRECATION")
                        val info = packageManager.getPackageInfo(packageName, 0)
                        @Suppress("DEPRECATION")
                        val versionCode = if (android.os.Build.VERSION.SDK_INT >= 28) info.longVersionCode else info.versionCode.toLong()
                        result.success(info.versionName?.let { "$it ($versionCode)" })
                    } catch (error: Exception) {
                        result.error("version", error.message, null)
                    }
                } else {
                    result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ReminderRefreshJob.CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method != "setEnabled") {
                    result.notImplemented()
                } else {
                    try {
                        ReminderRefreshJob.setEnabled(applicationContext, call.arguments == true)
                        result.success(null)
                    } catch (error: Exception) {
                        result.error("schedule", error.message, null)
                    }
                }
            }
    }
}

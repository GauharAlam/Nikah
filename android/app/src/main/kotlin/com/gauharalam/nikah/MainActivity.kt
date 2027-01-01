package com.gauharalam.nikah

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.Intent
import android.os.Build
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// FragmentActivity is what the biometric prompt needs.
class MainActivity : FlutterFragmentActivity() {
    // The name members see in the phone's notification settings. Without it
    // Android files every push under "Miscellaneous".
    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        getSystemService(NotificationManager::class.java).createNotificationChannel(
            NotificationChannel(
                getString(R.string.notification_channel_id),
                getString(R.string.notification_channel_name),
                NotificationManager.IMPORTANCE_DEFAULT,
            ),
        )
    }

    private val channelName = "com.gauharalam.nikah/privacy_shield"
    private val clockChannel = "com.gauharalam.nikah/clock"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        createNotificationChannel()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "enable" -> {
                    window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(true)
                }
                "disable" -> {
                    window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
        // A live photo carries its time, so the phone's clock must not be set by hand.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, clockChannel).setMethodCallHandler { call, result ->
            when (call.method) {
                "isAutomatic" -> result.success(Settings.Global.getInt(contentResolver, Settings.Global.AUTO_TIME, 0) == 1)
                "openSettings" -> {
                    startActivity(Intent(Settings.ACTION_DATE_SETTINGS))
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }
}

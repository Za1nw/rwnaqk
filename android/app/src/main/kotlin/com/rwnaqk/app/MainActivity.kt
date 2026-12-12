package com.rwnaqk.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        createDefaultNotificationChannel()
    }

    private fun createDefaultNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channelId = "rwnaqk_notifications_channel"
        if (manager.getNotificationChannel(channelId) != null) return
        val channel = NotificationChannel(
            channelId,
            "إشعارات رونقك",
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = "إشعارات الطلبات والعروض والتنبيهات العامة"
            enableVibration(true)
        }
        manager.createNotificationChannel(channel)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.rwnaqk.app/notification_settings",
        ).setMethodCallHandler { call, result ->
            if (call.method != "openAppNotificationSettings") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val intent = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).apply {
                    putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
                }
            } else {
                Intent(
                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                    Uri.fromParts("package", packageName, null),
                )
            }

            try {
                startActivity(intent)
                result.success(null)
            } catch (error: ActivityNotFoundException) {
                result.error(
                    "notification_settings_unavailable",
                    "The system notification settings screen is unavailable.",
                    null,
                )
            }
        }
    }
}

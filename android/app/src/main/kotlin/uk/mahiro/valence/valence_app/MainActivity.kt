package uk.mahiro.valence.valence_app

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.util.TypedValue
import android.view.RoundedCorner
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_SYSTEM_THEME = "valence/system_theme"
        private const val CHANNEL_NOTIFICATIONS = "valence/notifications"
        private const val NOTIFICATION_CHANNEL_ID = "valence_reminders"
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 4102
    }

    private var pendingPermissionResult: MethodChannel.Result? = null
    private var nextNotificationId = 1001

    override fun onCreate(savedInstanceState: Bundle?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        }
        super.onCreate(savedInstanceState)
        ensureNotificationChannel()
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_SYSTEM_THEME,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getSystemAccentColor" -> result.success(readSystemAccentHex())
                "getDeviceCornerRadius" -> result.success(readDeviceCornerRadiusDp())
                else -> result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_NOTIFICATIONS,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getPermissionState" -> {
                    result.success(getNotificationPermissionState())
                }
                "requestPermission" -> {
                    requestNotificationPermission(result)
                }
                "showNotification" -> {
                    val title = call.argument<String>("title") ?: "Valence"
                    val body = call.argument<String>("body") ?: ""
                    result.success(showNativeNotification(title, body))
                }
                "openBatterySettings" -> {
                    result.success(openBatteryOptimizationSettings())
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun ensureNotificationChannel() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            val channel = NotificationChannel(
                NOTIFICATION_CHANNEL_ID,
                "Medication Reminders",
                NotificationManager.IMPORTANCE_HIGH,
            ).apply {
                description = "Scheduled medication plan reminders from Valence"
            }
            manager.createNotificationChannel(channel)
        }
    }

    private fun getNotificationPermissionState(): String {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            return if (granted) "granted" else "default"
        }
        return if (NotificationManagerCompat.from(this).areNotificationsEnabled()) {
            "granted"
        } else {
            "denied"
        }
    }

    private fun requestNotificationPermission(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (granted) {
                result.success("granted")
                return
            }
            pendingPermissionResult?.success("denied")
            pendingPermissionResult = result
            ActivityCompat.requestPermissions(
                this,
                arrayOf(Manifest.permission.POST_NOTIFICATIONS),
                REQUEST_CODE_POST_NOTIFICATIONS,
            )
            return
        }
        result.success(getNotificationPermissionState())
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (requestCode == REQUEST_CODE_POST_NOTIFICATIONS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingPermissionResult?.success(if (granted) "granted" else "denied")
            pendingPermissionResult = null
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun showNativeNotification(title: String, body: String): Boolean {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return false
        }
        ensureNotificationChannel()

        val launchIntent = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingFlags = PendingIntent.FLAG_UPDATE_CURRENT or
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
        val contentIntent = PendingIntent.getActivity(this, 0, launchIntent, pendingFlags)

        val notification = NotificationCompat.Builder(this, NOTIFICATION_CHANNEL_ID)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(contentIntent)
            .build()

        NotificationManagerCompat.from(this).notify(nextNotificationId++, notification)
        return true
    }

    private fun openBatteryOptimizationSettings(): Boolean {
        val candidates = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            candidates.add(Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS))
        }
        candidates.add(
            Intent(
                Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                Uri.parse("package:$packageName"),
            ),
        )
        for (intent in candidates) {
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            try {
                startActivity(intent)
                return true
            } catch (_: Exception) {
                // Try fallback intent
            }
        }
        return false
    }

    private fun readSystemAccentHex(): String? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val color = ContextCompat.getColor(this, android.R.color.system_accent1_500)
            return String.format("#%06X", color and 0xFFFFFF)
        }
        val typedValue = TypedValue()
        val resolved =
            theme.resolveAttribute(android.R.attr.colorAccent, typedValue, true) ||
                theme.resolveAttribute(android.R.attr.colorPrimary, typedValue, true)
        if (resolved && typedValue.type in TypedValue.TYPE_FIRST_COLOR_INT..TypedValue.TYPE_LAST_COLOR_INT) {
            return String.format("#%06X", typedValue.data and 0xFFFFFF)
        }
        return null
    }

    private fun readDeviceCornerRadiusDp(): Double {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val insets = window.decorView.rootWindowInsets ?: return 0.0
            val bl = insets.getRoundedCorner(RoundedCorner.POSITION_BOTTOM_LEFT)?.radius ?: 0
            val br = insets.getRoundedCorner(RoundedCorner.POSITION_BOTTOM_RIGHT)?.radius ?: 0
            val px = maxOf(bl, br)
            if (px > 0) {
                val density = resources.displayMetrics.density
                if (density > 0f) return px.toDouble() / density.toDouble()
            }
        }
        return 0.0
    }
}

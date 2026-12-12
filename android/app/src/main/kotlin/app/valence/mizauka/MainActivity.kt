package app.valence.mizauka

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import android.util.Base64
import android.util.TypedValue
import android.view.RoundedCorner
import androidx.core.app.ActivityCompat
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.security.KeyStore
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.Mac
import javax.crypto.SecretKey
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.GCMParameterSpec
import javax.crypto.spec.PBEKeySpec
import javax.crypto.spec.SecretKeySpec

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL_SYSTEM_THEME = "valence/system_theme"
        private const val CHANNEL_NOTIFICATIONS = "valence/notifications"
        private const val CHANNEL_VAULT_STORAGE = "valence/vault_storage"
        private const val VAULT_PREFS_NAME = "valence_vault_storage_v1"
        private const val VAULT_KEYSTORE_ALIAS = "app.valence.mizauka.vault.aes_gcm.v1"
        private const val NOTIFICATION_CHANNEL_ID = "valence_reminders"
        private const val REQUEST_CODE_POST_NOTIFICATIONS = 4102
    }

    private val vaultLock = Any()
    private val vaultExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var nextNotificationId = 1001

    override fun onCreate(savedInstanceState: Bundle?) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        }
        super.onCreate(savedInstanceState)
        ensureNotificationChannel()
    }

    override fun onDestroy() {
        vaultExecutor.shutdown()
        super.onDestroy()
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

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            CHANNEL_VAULT_STORAGE,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "setPrivacyBlurEnabled" -> {
                    result.success(null)
                    return@setMethodCallHandler
                }
                "pbkdf2Sha256" -> {
                    val passphrase = call.argument<String>("passphrase")
                    val salt = call.argument<ByteArray>("salt")
                    val iterations = call.argument<Number>("iterations")?.toInt()
                    val keyLength = call.argument<Number>("keyLength")?.toInt() ?: 32
                    if (passphrase == null || salt == null || iterations == null || iterations < 1 || keyLength < 1) {
                        result.error("bad_args", "Invalid PBKDF2 arguments", null)
                        return@setMethodCallHandler
                    }
                    vaultExecutor.execute {
                        try {
                            val derived = derivePbkdf2Sha256(passphrase, salt, iterations, keyLength)
                            mainHandler.post { result.success(derived) }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("pbkdf2_error", e.message ?: e.javaClass.simpleName, null)
                            }
                        }
                    }
                    return@setMethodCallHandler
                }
            }

            val key = call.argument<String>("key")
            if (key.isNullOrEmpty()) {
                result.error("bad_args", "Missing vault storage key", null)
                return@setMethodCallHandler
            }
            when (call.method) {
                "read" -> vaultExecutor.execute {
                    try {
                        val value = vaultRead(key)
                        mainHandler.post { result.success(value) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("vault_storage_error", e.message ?: e.javaClass.simpleName, null)
                        }
                    }
                }
                "write" -> {
                    val value = call.argument<String>("value")
                    if (value == null) {
                        result.error("bad_args", "Missing vault storage value", null)
                        return@setMethodCallHandler
                    }
                    vaultExecutor.execute {
                        try {
                            vaultWrite(key, value)
                            mainHandler.post { result.success(null) }
                        } catch (e: Exception) {
                            mainHandler.post {
                                result.error("vault_storage_error", e.message ?: e.javaClass.simpleName, null)
                            }
                        }
                    }
                }
                "delete" -> vaultExecutor.execute {
                    try {
                        vaultDelete(key)
                        mainHandler.post { result.success(null) }
                    } catch (e: Exception) {
                        mainHandler.post {
                            result.error("vault_storage_error", e.message ?: e.javaClass.simpleName, null)
                        }
                    }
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

    private fun getOrCreateVaultSecretKey(): SecretKey {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            throw UnsupportedOperationException("Android 6.0+ is required for encrypted vault keystore")
        }
        val keyStore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (keyStore.containsAlias(VAULT_KEYSTORE_ALIAS)) {
            val entry = keyStore.getEntry(VAULT_KEYSTORE_ALIAS, null)
            if (entry is KeyStore.SecretKeyEntry) {
                return entry.secretKey
            }
        }
        val keyGenerator = KeyGenerator.getInstance(
            KeyProperties.KEY_ALGORITHM_AES,
            "AndroidKeyStore",
        )
        val spec = KeyGenParameterSpec.Builder(
            VAULT_KEYSTORE_ALIAS,
            KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT,
        )
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .setKeySize(256)
            .build()
        keyGenerator.init(spec)
        return keyGenerator.generateKey()
    }

    private fun vaultWrite(key: String, value: String) {
        synchronized(vaultLock) {
            val secretKey = getOrCreateVaultSecretKey()
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.ENCRYPT_MODE, secretKey)
            cipher.updateAAD(key.toByteArray(Charsets.UTF_8))
            val iv = cipher.iv
            val cipherBytes = cipher.doFinal(value.toByteArray(Charsets.UTF_8))
            val payload = ByteArray(1 + iv.size + cipherBytes.size)
            payload[0] = iv.size.toByte()
            System.arraycopy(iv, 0, payload, 1, iv.size)
            System.arraycopy(cipherBytes, 0, payload, 1 + iv.size, cipherBytes.size)
            val encoded = Base64.encodeToString(payload, Base64.NO_WRAP)
            val prefs = getSharedPreferences(VAULT_PREFS_NAME, Context.MODE_PRIVATE)
            if (!prefs.edit().putString(key, encoded).commit()) {
                throw IllegalStateException("Failed to persist encrypted vault key entry")
            }
        }
    }

    private fun vaultRead(key: String): String? {
        synchronized(vaultLock) {
            val prefs = getSharedPreferences(VAULT_PREFS_NAME, Context.MODE_PRIVATE)
            val encoded = prefs.getString(key, null) ?: return null
            val payload = Base64.decode(encoded, Base64.NO_WRAP)
            if (payload.isEmpty()) {
                throw IllegalStateException("Corrupted encrypted vault key entry")
            }
            val ivLen = payload[0].toInt() and 0xFF
            if (ivLen <= 0 || payload.size <= 1 + ivLen) {
                throw IllegalStateException("Corrupted encrypted vault key payload")
            }
            val iv = payload.copyOfRange(1, 1 + ivLen)
            val cipherBytes = payload.copyOfRange(1 + ivLen, payload.size)
            val secretKey = getOrCreateVaultSecretKey()
            val cipher = Cipher.getInstance("AES/GCM/NoPadding")
            cipher.init(Cipher.DECRYPT_MODE, secretKey, GCMParameterSpec(128, iv))
            cipher.updateAAD(key.toByteArray(Charsets.UTF_8))
            val plainBytes = cipher.doFinal(cipherBytes)
            return String(plainBytes, Charsets.UTF_8)
        }
    }

    private fun vaultDelete(key: String) {
        synchronized(vaultLock) {
            val prefs = getSharedPreferences(VAULT_PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().remove(key).commit()
        }
    }

    private fun derivePbkdf2Sha256(
        passphrase: String,
        salt: ByteArray,
        iterations: Int,
        keyLengthBytes: Int,
    ): ByteArray {
        val isPureAscii = passphrase.all { it.code < 128 }
        if (isPureAscii) {
            val spec = PBEKeySpec(
                passphrase.toCharArray(),
                salt,
                iterations,
                keyLengthBytes * 8,
            )
            try {
                val factory = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                return factory.generateSecret(spec).encoded
            } finally {
                spec.clearPassword()
            }
        }
        // RFC 2898 PBKDF2-HMAC-SHA256 with explicit UTF-8 encoding for non-ASCII passphrases.
        val mac = Mac.getInstance("HmacSHA256")
        mac.init(SecretKeySpec(passphrase.toByteArray(Charsets.UTF_8), "HmacSHA256"))
        val hashLen = mac.macLength
        val blocks = (keyLengthBytes + hashLen - 1) / hashLen
        val out = ByteArray(blocks * hashLen)
        val saltBlock = ByteArray(salt.size + 4)
        System.arraycopy(salt, 0, saltBlock, 0, salt.size)
        for (blockIdx in 1..blocks) {
            saltBlock[salt.size] = ((blockIdx ushr 24) and 0xFF).toByte()
            saltBlock[salt.size + 1] = ((blockIdx ushr 16) and 0xFF).toByte()
            saltBlock[salt.size + 2] = ((blockIdx ushr 8) and 0xFF).toByte()
            saltBlock[salt.size + 3] = (blockIdx and 0xFF).toByte()
            var u = mac.doFinal(saltBlock)
            val t = u.copyOf()
            for (i in 1 until iterations) {
                u = mac.doFinal(u)
                for (j in t.indices) {
                    t[j] = (t[j].toInt() xor u[j].toInt()).toByte()
                }
            }
            System.arraycopy(t, 0, out, (blockIdx - 1) * hashLen, hashLen)
        }
        return if (out.size == keyLengthBytes) out else out.copyOf(keyLengthBytes)
    }
}

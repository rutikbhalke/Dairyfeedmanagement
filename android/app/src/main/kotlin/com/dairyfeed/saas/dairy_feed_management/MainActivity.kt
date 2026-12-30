package com.dairyfeed.saas.dairy_feed_management

import android.Manifest
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {
    companion object {
        private const val MESSAGING_CHANNEL = "com.dairyfeed.saas/messaging"
        private const val REQ_SEND_SMS = 4102
    }

    private var pendingSmsPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            MESSAGING_CHANNEL
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "isSmsPermissionGranted" -> {
                    result.success(hasSmsPermission())
                }
                "requestSmsPermission" -> {
                    if (hasSmsPermission()) {
                        result.success(true)
                    } else if (pendingSmsPermissionResult != null) {
                        result.success(false)
                    } else {
                        pendingSmsPermissionResult = result
                        ActivityCompat.requestPermissions(
                            this,
                            arrayOf(Manifest.permission.SEND_SMS),
                            REQ_SEND_SMS
                        )
                    }
                }
                "sendSmsDirect" -> {
                    val phone = call.argument<String>("phone")?.trim().orEmpty()
                    val message = call.argument<String>("message").orEmpty()
                    result.success(sendSmsDirect(phone, message))
                }
                "isWhatsAppAutoSendEnabled" -> {
                    result.success(isWhatsAppAutoSendEnabled())
                }
                "openAccessibilitySettings" -> {
                    try {
                        val intent = Intent(Settings.ACTION_ACCESSIBILITY_SETTINGS).apply {
                            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                        }
                        startActivity(intent)
                        result.success(true)
                    } catch (_: Throwable) {
                        result.success(false)
                    }
                }
                "sendWhatsAppAuto" -> {
                    val phone = call.argument<String>("phone")?.trim().orEmpty()
                    val message = call.argument<String>("message").orEmpty()
                    result.success(sendWhatsAppAuto(phone, message))
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun hasSmsPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.SEND_SMS
        ) == PackageManager.PERMISSION_GRANTED
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_SEND_SMS) {
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            pendingSmsPermissionResult?.success(granted)
            pendingSmsPermissionResult = null
        }
    }

    private fun sendSmsDirect(rawPhone: String, message: String): Boolean {
        if (!hasSmsPermission() || rawPhone.isEmpty() || message.isEmpty()) {
            return false
        }
        return try {
            val smsManager: SmsManager = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                getSystemService(SmsManager::class.java)
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }
            val dest = if (rawPhone.startsWith("+")) rawPhone else "+$rawPhone"
            val parts = smsManager.divideMessage(message)
            if (parts.size > 1) {
                smsManager.sendMultipartTextMessage(dest, null, parts, null, null)
            } else {
                smsManager.sendTextMessage(dest, null, message, null, null)
            }
            true
        } catch (_: Throwable) {
            false
        }
    }

    private fun isWhatsAppAutoSendEnabled(): Boolean {
        val enabled = Settings.Secure.getString(
            contentResolver,
            Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES
        ) ?: return false
        val expected = ComponentName(this, WhatsAppAutoSendService::class.java)
            .flattenToString()
        val shortExpected = ComponentName(this, WhatsAppAutoSendService::class.java)
            .flattenToShortString()
        return enabled.split(':').any { entry ->
            entry.equals(expected, ignoreCase = true) ||
                entry.equals(shortExpected, ignoreCase = true)
        }
    }

    private fun resolveWhatsAppPackage(): String? {
        val pm = packageManager
        val candidates = listOf("com.whatsapp", "com.whatsapp.w4b")
        for (pkg in candidates) {
            try {
                pm.getPackageInfo(pkg, 0)
                return pkg
            } catch (_: PackageManager.NameNotFoundException) {
                // try next
            }
        }
        return null
    }

    private fun sendWhatsAppAuto(rawPhone: String, message: String): Boolean {
        if (!isWhatsAppAutoSendEnabled() || message.isEmpty()) {
            return false
        }
        val pkg = resolveWhatsAppPackage() ?: return false
        val digits = rawPhone.filter { it.isDigit() }
        if (digits.length < 10) return false
        return try {
            WhatsAppAutoSendService.armPendingSend(pkg)
            val uri = Uri.parse(
                "whatsapp://send?phone=$digits&text=${Uri.encode(message)}"
            )
            val intent = Intent(Intent.ACTION_VIEW, uri).apply {
                setPackage(pkg)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Throwable) {
            WhatsAppAutoSendService.clearPendingSend()
            false
        }
    }
}

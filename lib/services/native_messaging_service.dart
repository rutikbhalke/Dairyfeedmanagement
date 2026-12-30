import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Bridge to native Android messaging permissions & free senders:
/// - SMS: real silent background SIM SMS via `SmsManager` (`SEND_SMS` permission).
/// - WhatsApp: one-shot user-enabled AccessibilityService that clicks Send once
///   inside WhatsApp and returns straight back to DairyBook.
/// Safely returns `false` on Web / non-Android platforms.
class NativeMessagingService {
  static const MethodChannel _channel =
      MethodChannel('com.dairyfeed.saas/messaging');

  static bool? debugIsAndroidOverride;
  static Future<bool> Function()? debugIsSmsPermissionGranted;
  static Future<bool> Function()? debugRequestSmsPermission;
  static Future<bool> Function(String phone, String message)? debugSendSmsDirect;
  static Future<bool> Function()? debugIsWhatsAppAutoSendEnabled;
  static Future<bool> Function()? debugOpenAccessibilitySettings;
  static Future<bool> Function(String phone, String message)?
      debugSendWhatsAppAuto;

  static bool get isAndroidSupported =>
      debugIsAndroidOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.android);

  static Future<bool> isSmsPermissionGranted() async {
    final override = debugIsSmsPermissionGranted;
    if (override != null) return override();
    if (!isAndroidSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('isSmsPermissionGranted')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestSmsPermission() async {
    final override = debugRequestSmsPermission;
    if (override != null) return override();
    if (!isAndroidSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('requestSmsPermission')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> sendSmsDirect({
    required String phoneNumber,
    required String message,
  }) async {
    final override = debugSendSmsDirect;
    if (override != null) return override(phoneNumber, message);
    if (!isAndroidSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('sendSmsDirect', {
            'phone': phoneNumber,
            'message': message,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> isWhatsAppAutoSendEnabled() async {
    final override = debugIsWhatsAppAutoSendEnabled;
    if (override != null) return override();
    if (!isAndroidSupported) return false;
    try {
      return (await _channel
              .invokeMethod<bool>('isWhatsAppAutoSendEnabled')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openAccessibilitySettings() async {
    final override = debugOpenAccessibilitySettings;
    if (override != null) return override();
    if (!isAndroidSupported) return false;
    try {
      return (await _channel
              .invokeMethod<bool>('openAccessibilitySettings')) ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> sendWhatsAppAuto({
    required String phoneNumber,
    required String message,
  }) async {
    final override = debugSendWhatsAppAuto;
    if (override != null) return override(phoneNumber, message);
    if (!isAndroidSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('sendWhatsAppAuto', {
            'phone': phoneNumber,
            'message': message,
          })) ??
          false;
    } catch (_) {
      return false;
    }
  }
}

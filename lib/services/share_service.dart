import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';
import 'native_messaging_service.dart';

enum FestivalChannel { whatsapp, sms }

enum FestivalRecipientStatus { sent, failed, skipped }

class FestivalRecipientResult {
  const FestivalRecipientResult({
    required this.member,
    required this.normalizedPhone,
    required this.status,
    this.reason,
  });

  final FarmerAccount member;
  final String normalizedPhone;
  final FestivalRecipientStatus status;
  final String? reason;
}

class FestivalSendProgress {
  const FestivalSendProgress({
    required this.total,
    required this.processed,
    required this.sent,
    required this.failed,
    required this.skipped,
    this.currentMemberName,
    this.currentPhone,
    this.waitingNext = false,
    this.waitSeconds = 0,
    this.done = false,
    this.cancelled = false,
    this.results = const [],
  });

  final int total;
  final int processed;
  final int sent;
  final int failed;
  final int skipped;
  final String? currentMemberName;
  final String? currentPhone;
  final bool waitingNext;
  final int waitSeconds;
  final bool done;
  final bool cancelled;
  final List<FestivalRecipientResult> results;

  double get fraction => total <= 0 ? 1.0 : (processed / total).clamp(0.0, 1.0);
}

class FestivalPreset {
  const FestivalPreset({
    required this.id,
    required this.labelMr,
    required this.labelEn,
    required this.template,
  });

  final String id;
  final String labelMr;
  final String labelEn;
  final String template;
}

class ShareService {
  /// Built-in local free relay script endpoints (no URL setup needed in Settings).
  static const String defaultLocalRelayBaseUrl = 'http://127.0.0.1:3456';
  static const String defaultWhatsAppScriptUrl =
      '$defaultLocalRelayBaseUrl/send-whatsapp';
  static const String defaultSmsScriptUrl =
      '$defaultLocalRelayBaseUrl/send-sms';

  static final math.Random _pacingRandom = math.Random();

  /// Normalizes a phone number for `wa.me/<digits>` / SMS links (defaults 10-digit numbers to +91).
  static String normalizeWhatsAppPhone(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length == 10) return '91$digits';
    if (digits.length == 11 && digits.startsWith('0')) {
      return '91${digits.substring(1)}';
    }
    return digits;
  }

  /// Validates that a phone number has 10–15 digits after normalization.
  static bool isValidPhoneNumber(String rawPhone) {
    final normalized = normalizeWhatsAppPhone(rawPhone);
    return normalized.length >= 10 && normalized.length <= 15;
  }

  /// Returns true when the webhook URL is empty or uses HTTPS (allows localhost/127.0.0.1 for dev).
  static bool isSecureWebhookUrl(String url) {
    final clean = url.trim();
    if (clean.isEmpty) return true;
    final uri = Uri.tryParse(clean);
    if (uri == null || !uri.hasAuthority) return false;
    if (uri.isScheme('https')) return true;
    if (uri.isScheme('http')) {
      final host = uri.host.toLowerCase();
      return host == 'localhost' || host == '127.0.0.1';
    }
    return false;
  }

  static const String defaultMarathiFestivalTemplate =
      'नमस्कार {name},\n\nआपणास व आपल्या परिवारास या सणाच्या हार्दिक शुभेच्छा! आपले सहकार्य व विश्वास असाच राहो हीच सदिच्छा.\n\n- {dairy}';

  static const List<FestivalPreset> marathiFestivalPresets = [
    FestivalPreset(
      id: 'new_year',
      labelMr: 'नवीन वर्ष',
      labelEn: 'New Year',
      template:
          'नमस्कार {name},\n\nनवीन वर्षाच्या आपणास व आपल्या परिवारास हार्दिक शुभेच्छा! हे नवीन वर्ष उत्तम आरोग्य, सुख, समृद्धी आणि दुग्ध व्यवसायात भरभराट घेऊन येवो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'diwali',
      labelMr: 'दिवाळी',
      labelEn: 'Diwali',
      template:
          'नमस्कार {name},\n\nआपणास व आपल्या परिवारास दीपावलीच्या हार्दिक शुभेच्छा! ही दिवाळी सुख, समृद्धी व उत्तम आरोग्य घेऊन येवो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'bhaubeej',
      labelMr: 'भाऊबीज',
      labelEn: 'Bhaubeej',
      template:
          'नमस्कार {name},\n\nभाऊबीजेच्या आपणास व आपल्या कुटुंबीयांना मनःपूर्वक शुभेच्छा! स्नेह व आपुलकीचे नाते सदैव दृढ राहो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'sankranti',
      labelMr: 'मकर संक्रांत',
      labelEn: 'Sankranti',
      template:
          'नमस्कार {name},\n\nतिळगुळ घ्या, गोड गोड बोला! मकर संक्रांतीच्या आपणास व परिवारास हार्दिक शुभेच्छा.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'republic_day',
      labelMr: 'प्रजासत्ताक दिन',
      labelEn: 'Republic Day',
      template:
          'नमस्कार {name},\n\nप्रजासत्ताक दिनाच्या आपणास व आपल्या परिवारास हार्दिक शुभेच्छा! जय हिंद!\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'shivjayanti',
      labelMr: 'शिवजयंती',
      labelEn: 'Shiv Jayanti',
      template:
          'नमस्कार {name},\n\nछत्रपती शिवाजी महाराज जयंतीच्या आपणास व आपल्या परिवारास हार्दिक शुभेच्छा! जय शिवराय!\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'mahashivratri',
      labelMr: 'महाशिवरात्री',
      labelEn: 'Mahashivratri',
      template:
          'नमस्कार {name},\n\nमहाशिवरात्रीच्या आपणास व आपल्या परिवारास मंगलमय शुभेच्छा! भगवान शंकराची कृपा सदैव आपणावर राहो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'holi',
      labelMr: 'होळी',
      labelEn: 'Holi',
      template:
          'नमस्कार {name},\n\nहोळी व रंगपंचमीच्या आपणास हार्दिक शुभेच्छा! आपले जीवन आनंदाच्या रंगांनी बहरून जावो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'gudhipadwa',
      labelMr: 'गुढीपाडवा',
      labelEn: 'Gudhi Padwa',
      template:
          'नमस्कार {name},\n\nगुढीपाडवा व मराठी नववर्षाच्या मनःपूर्वक शुभेच्छा! येणारे वर्ष भरभराटीचे व आनंदाचे जावो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'ram_navami',
      labelMr: 'रामनवमी',
      labelEn: 'Ram Navami',
      template:
          'नमस्कार {name},\n\nरामनवमीच्या आपणास व आपल्या परिवारास मंगलमय शुभेच्छा! प्रभु श्रीरामाचे आशीर्वाद सदैव आपणासोबत राहोत.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'eid',
      labelMr: 'ईद',
      labelEn: 'Eid',
      template:
          'नमस्कार {name},\n\nईद मुबारक! आपणास व आपल्या परिवारास ईदच्या मनःपूर्वक शुभेच्छा.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'bail_pola',
      labelMr: 'बैलपोळा',
      labelEn: 'Bail Pola',
      template:
          'नमस्कार {name},\n\nशेतकरी व गोपालक बांधवांना बैलपोळ्याच्या हार्दिक शुभेच्छा! आपल्या पशुधनाचे आरोग्य उत्तम राहो व समृद्धी लाभो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'rakshabandhan',
      labelMr: 'रक्षाबंधन',
      labelEn: 'Raksha Bandhan',
      template:
          'नमस्कार {name},\n\nरक्षाबंधनाच्या आपणास व आपल्या परिवारास मनःपूर्वक शुभेच्छा! प्रेमाचे व विश्वासाचे नाते असेच अखंड राहो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'independence_day',
      labelMr: 'स्वातंत्र्यदिन',
      labelEn: 'Independence Day',
      template:
          'नमस्कार {name},\n\nस्वातंत्र्यदिनाच्या आपणास व आपल्या परिवारास हार्दिक शुभेच्छा! वंदे मातरम्!\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'janmashtami',
      labelMr: 'जन्माष्टमी',
      labelEn: 'Janmashtami',
      template:
          'नमस्कार {name},\n\nश्रीकृष्ण जन्माष्टमी व गोपालकाल्याच्या आपणास व आपल्या परिवारास हार्दिक शुभेच्छा!\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'ganpati',
      labelMr: 'गणपती',
      labelEn: 'Ganpati',
      template:
          'नमस्कार {name},\n\nगणपती बाप्पा मोरया! गणेशोत्सवाच्या आपणास व आपल्या परिवारास मंगलमय शुभेच्छा.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'navratri',
      labelMr: 'नवरात्री',
      labelEn: 'Navratri',
      template:
          'नमस्कार {name},\n\nशारदीय नवरात्रोत्सवाच्या आपणास व आपल्या परिवारास हार्दिक शुभेच्छा! आदिशक्तीची कृपा सदैव आपणावर राहो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'dasara',
      labelMr: 'दसरा',
      labelEn: 'Dasara',
      template:
          'नमस्कार {name},\n\nविजयादशमी (दसरा) च्या आपणास व आपल्या कुटुंबीयांना हार्दिक शुभेच्छा! सोन्यासारखे नाते असेच वृद्धिंगत होवो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'christmas',
      labelMr: 'नाताळ',
      labelEn: 'Christmas',
      template:
          'नमस्कार {name},\n\nआपणास व आपल्या परिवारास नाताळच्या हार्दिक शुभेच्छा! हा सण आपल्या जीवनात सुख, शांती व आनंद घेऊन येवो.\n\n- {dairy}',
    ),
    FestivalPreset(
      id: 'general',
      labelMr: 'सामान्य सण',
      labelEn: 'General',
      template: defaultMarathiFestivalTemplate,
    ),
  ];

  /// Replaces `{name}` and `{dairy}` placeholders for ban-safe personalization.
  static String renderFestivalMessage({
    required String template,
    required FarmerAccount member,
    required DairyTenant? tenant,
    String fallbackDairyName = 'डेअरीबुक',
  }) {
    final memberName = member.marathiName.trim().isNotEmpty
        ? member.marathiName.trim()
        : member.name.trim();
    final dairyName = tenant == null
        ? fallbackDairyName
        : (tenant.marathiName.trim().isNotEmpty
            ? tenant.marathiName.trim()
            : tenant.name.trim());
    return template
        .trim()
        .replaceAll('{name}', memberName)
        .replaceAll('{dairy}', dairyName);
  }

  /// Validates and deduplicates member phone numbers so nobody receives duplicate spam.
  static ({
    List<({FarmerAccount member, String normalizedPhone})> valid,
    List<FestivalRecipientResult> skipped,
  }) prepareFestivalRecipients(List<FarmerAccount> members) {
    final valid = <({FarmerAccount member, String normalizedPhone})>[];
    final skipped = <FestivalRecipientResult>[];
    final seenPhones = <String>{};

    for (final member in members) {
      if (member.isDeleted) continue;
      final normalized = normalizeWhatsAppPhone(member.phone);
      if (!isValidPhoneNumber(member.phone)) {
        skipped.add(
          FestivalRecipientResult(
            member: member,
            normalizedPhone: normalized,
            status: FestivalRecipientStatus.skipped,
            reason: 'invalid_phone',
          ),
        );
        continue;
      }
      if (!seenPhones.add(normalized)) {
        skipped.add(
          FestivalRecipientResult(
            member: member,
            normalizedPhone: normalized,
            status: FestivalRecipientStatus.skipped,
            reason: 'duplicate_phone',
          ),
        );
        continue;
      }
      valid.add((member: member, normalizedPhone: normalized));
    }

    return (valid: valid, skipped: skipped);
  }

  /// Optional test hook allowing automated tests to capture WhatsApp launches.
  static Future<bool> Function({
    required String message,
    String? phoneNumber,
  })? debugWhatsAppLauncher;

  /// Optional test hook allowing automated tests to intercept WhatsApp webhook POSTs.
  static Future<bool> Function({
    required String webhookUrl,
    required Map<String, dynamic> payload,
  })? debugWebhookSender;

  /// Optional test hook allowing automated tests to capture SMS launches.
  static Future<bool> Function({
    required String message,
    required String phoneNumber,
  })? debugSmsLauncher;

  /// Optional test hook allowing automated tests to intercept SMS webhook POSTs.
  static Future<bool> Function({
    required String webhookUrl,
    required Map<String, dynamic> payload,
  })? debugSmsWebhookSender;

  /// Optional test hook to override inter-message pacing delays in automated tests.
  static Future<void> Function(Duration delay)? debugFestivalDelayFn;

  /// Optional test hook to override local free-relay auto-send readiness checks.
  static Future<bool> Function({required FestivalChannel channel})?
      debugLocalScriptAutoSendChecker;

  /// Checks whether the built-in local relay script is running with silent auto-send active.
  static Future<bool> isLocalScriptAutoSendReady(FestivalChannel channel) async {
    final override = debugLocalScriptAutoSendChecker;
    if (override != null) {
      return override(channel: channel);
    }
    try {
      final uri = Uri.parse('$defaultLocalRelayBaseUrl/health');
      final response = await http.get(uri).timeout(const Duration(milliseconds: 1200));
      if (response.statusCode != 200) return false;
      final decoded = jsonDecode(response.body);
      if (decoded is! Map) return false;
      return channel == FestivalChannel.sms
          ? decoded['smsCanAutoSend'] == true
          : decoded['whatsappCanAutoSend'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> _postWebhook({
    required String webhookUrl,
    required Map<String, dynamic> payload,
    required bool isSms,
  }) async {
    final cleanUrl = webhookUrl.trim();
    if (cleanUrl.isEmpty || !isSecureWebhookUrl(cleanUrl)) return false;
    final uri = Uri.tryParse(cleanUrl);
    if (uri == null) return false;
    final override = isSms ? debugSmsWebhookSender : debugWebhookSender;
    if (override != null) {
      return override(webhookUrl: cleanUrl, payload: payload);
    }
    try {
      final response = await http
          .post(
            uri,
            headers: const {'Content-Type': 'application/json'},
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode < 200 || response.statusCode >= 300) {
        return false;
      }
      if (response.body.trim().isNotEmpty) {
        try {
          final decoded = jsonDecode(response.body);
          if (decoded is Map && decoded['sent'] == false) {
            return false;
          }
        } catch (_) {
          // Non-JSON 2xx response is treated as success.
        }
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Sends a WhatsApp receipt directly via a Cloud API / Firebase Function webhook.
  /// Returns true on HTTP 2xx so the user stays right inside the app with zero switch.
  static Future<bool> sendReceiptViaWebhook({
    required String webhookUrl,
    required String phoneNumber,
    required String message,
    required String memberName,
    required String memberId,
    required String dairyName,
    required double totalAmount,
    required double? pendingBalance,
    required DateTime issuedDate,
  }) {
    final payload = <String, dynamic>{
      'type': 'receipt',
      'to': normalizeWhatsAppPhone(phoneNumber),
      'message': message,
      'memberName': memberName,
      'memberId': memberId,
      'dairyName': dairyName,
      'totalAmount': totalAmount,
      'pendingBalance': ?pendingBalance,
      'issuedDate': issuedDate.toIso8601String(),
    };
    return _postWebhook(
      webhookUrl: webhookUrl,
      payload: payload,
      isSms: false,
    );
  }

  /// Sends an SMS receipt directly via an SMS gateway webhook (Fast2SMS / MSG91 / etc.).
  static Future<bool> sendSmsReceiptViaWebhook({
    required String webhookUrl,
    required String phoneNumber,
    required String message,
    required String memberName,
    required String memberId,
    required String dairyName,
    required double totalAmount,
    required double? pendingBalance,
    required DateTime issuedDate,
  }) {
    final payload = <String, dynamic>{
      'type': 'receipt',
      'to': normalizeWhatsAppPhone(phoneNumber),
      'message': message,
      'memberName': memberName,
      'memberId': memberId,
      'dairyName': dairyName,
      'totalAmount': totalAmount,
      'pendingBalance': ?pendingBalance,
      'issuedDate': issuedDate.toIso8601String(),
    };
    return _postWebhook(
      webhookUrl: webhookUrl,
      payload: payload,
      isSms: true,
    );
  }

  /// Sends a single festival greeting message via the WhatsApp or SMS webhook.
  static Future<bool> sendFestivalViaWebhook({
    required String webhookUrl,
    required String phoneNumber,
    required String message,
    required String memberName,
    required String memberId,
    required String dairyName,
    required FestivalChannel channel,
  }) async {
    // On Android APK, prefer free native background senders first.
    if (NativeMessagingService.isAndroidSupported) {
      final normalized = normalizeWhatsAppPhone(phoneNumber);
      if (channel == FestivalChannel.sms) {
        final ok = await NativeMessagingService.sendSmsDirect(
          phoneNumber: normalized,
          message: message,
        );
        if (ok) return true;
      } else {
        final ok = await NativeMessagingService.sendWhatsAppAuto(
          phoneNumber: normalized,
          message: message,
        );
        if (ok) return true;
      }
    }
    final payload = <String, dynamic>{
      'type': 'festival',
      'to': normalizeWhatsAppPhone(phoneNumber),
      'message': message,
      'memberName': memberName,
      'memberId': memberId,
      'dairyName': dairyName,
      'issuedDate': DateTime.now().toIso8601String(),
    };
    return _postWebhook(
      webhookUrl: webhookUrl,
      payload: payload,
      isSms: channel == FestivalChannel.sms,
    );
  }

  /// Sends festival messages strictly one by one with safe delay + random jitter to avoid bans.
  static Future<FestivalSendProgress> sendFestivalBroadcast({
    required FestivalChannel channel,
    required String webhookUrl,
    required String template,
    required List<FarmerAccount> members,
    required DairyTenant? tenant,
    required String fallbackDairyName,
    required Duration baseDelay,
    bool Function()? isCancelled,
    void Function(FestivalSendProgress progress)? onProgress,
    Future<void> Function(Duration delay)? delayFn,
    bool addJitter = true,
  }) async {
    final prepared = prepareFestivalRecipients(members);
    final valid = prepared.valid;
    final results = List<FestivalRecipientResult>.from(prepared.skipped);
    final skippedCount = prepared.skipped.length;
    var sent = 0;
    var failed = 0;
    var cancelled = false;
    final sleeper = delayFn ?? Future<void>.delayed;

    void emit({
      required int processed,
      String? currentMemberName,
      String? currentPhone,
      bool waitingNext = false,
      int waitSeconds = 0,
      bool done = false,
    }) {
      onProgress?.call(
        FestivalSendProgress(
          total: valid.length,
          processed: processed,
          sent: sent,
          failed: failed,
          skipped: skippedCount,
          currentMemberName: currentMemberName,
          currentPhone: currentPhone,
          waitingNext: waitingNext,
          waitSeconds: waitSeconds,
          done: done,
          cancelled: cancelled,
          results: List<FestivalRecipientResult>.unmodifiable(results),
        ),
      );
    }

    final dairyName = tenant == null
        ? fallbackDairyName
        : (tenant.marathiName.trim().isNotEmpty
            ? tenant.marathiName.trim()
            : tenant.name.trim());

    for (var i = 0; i < valid.length; i++) {
      if (isCancelled?.call() ?? false) {
        cancelled = true;
        break;
      }

      final target = valid[i];
      final memberName = target.member.marathiName.trim().isNotEmpty
          ? target.member.marathiName.trim()
          : target.member.name.trim();
      emit(
        processed: i,
        currentMemberName: memberName,
        currentPhone: target.normalizedPhone,
      );

      final personalized = renderFestivalMessage(
        template: template,
        member: target.member,
        tenant: tenant,
        fallbackDairyName: fallbackDairyName,
      );

      final ok = await sendFestivalViaWebhook(
        webhookUrl: webhookUrl,
        phoneNumber: target.normalizedPhone,
        message: personalized,
        memberName: memberName,
        memberId: target.member.cattleGroupCode,
        dairyName: dairyName,
        channel: channel,
      );

      if (ok) {
        sent += 1;
        results.add(
          FestivalRecipientResult(
            member: target.member,
            normalizedPhone: target.normalizedPhone,
            status: FestivalRecipientStatus.sent,
          ),
        );
      } else {
        failed += 1;
        results.add(
          FestivalRecipientResult(
            member: target.member,
            normalizedPhone: target.normalizedPhone,
            status: FestivalRecipientStatus.failed,
            reason: 'webhook_failed',
          ),
        );
      }

      emit(
        processed: i + 1,
        currentMemberName: memberName,
        currentPhone: target.normalizedPhone,
      );

      if (i + 1 < valid.length && !(isCancelled?.call() ?? false)) {
        // Human-like pacing delay + random jitter to minimize WhatsApp ban risk.
        final jitterMs = addJitter
            ? (channel == FestivalChannel.whatsapp
                ? 1000 + _pacingRandom.nextInt(2500)
                : 500 + _pacingRandom.nextInt(1000))
            : 0;
        final wait = baseDelay + Duration(milliseconds: jitterMs);
        if (wait > Duration.zero) {
          final waitSec = (wait.inMilliseconds / 1000).ceil();
          emit(
            processed: i + 1,
            currentMemberName: memberName,
            currentPhone: target.normalizedPhone,
            waitingNext: true,
            waitSeconds: waitSec,
          );
          await sleeper(wait);
        }
      }
    }

    if (isCancelled?.call() ?? false) {
      cancelled = true;
    }

    final finalProgress = FestivalSendProgress(
      total: valid.length,
      processed: sent + failed,
      sent: sent,
      failed: failed,
      skipped: skippedCount,
      done: true,
      cancelled: cancelled,
      results: List<FestivalRecipientResult>.unmodifiable(results),
    );
    onProgress?.call(finalProgress);
    return finalProgress;
  }

  /// Opens the device's default SMS composer with a pre-filled message.
  static Future<bool> openSms({
    required String message,
    required String phoneNumber,
  }) async {
    final override = debugSmsLauncher;
    if (override != null) {
      return override(message: message, phoneNumber: phoneNumber);
    }
    final normalized = normalizeWhatsAppPhone(phoneNumber);
    final uri = Uri(
      scheme: 'sms',
      path: normalized.isNotEmpty ? '+$normalized' : '',
      query: 'body=${Uri.encodeComponent(message)}',
    );
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await Clipboard.setData(ClipboardData(text: message));
      }
      return launched;
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: message));
      return false;
    }
  }

  static Future<bool> shareOnWhatsApp({
    required String message,
    String? phoneNumber,
  }) async {
    final override = debugWhatsAppLauncher;
    if (override != null) {
      return override(message: message, phoneNumber: phoneNumber);
    }
    final normalized =
        phoneNumber != null ? normalizeWhatsAppPhone(phoneNumber) : '';
    final path = normalized.isNotEmpty ? '/$normalized' : '/';
    final uri = Uri.https('wa.me', path, {'text': message});
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await Clipboard.setData(ClipboardData(text: message));
      }
      return launched;
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: message));
      return false;
    }
  }

  /// Builds a clean WhatsApp/SMS receipt message sent after a bag/feed purchase.
  static String buildFeedSaleReceiptText({
    required DairyTenant? tenant,
    required FarmerAccount member,
    required FeedIssueEntry entry,
    required double? updatedPendingBalance,
    required AppLanguage language,
    required AppStrings strings,
    bool plainText = false,
  }) {
    final dairyName = tenant == null
        ? strings.appTitle
        : (language == AppLanguage.marathi ? tenant.marathiName : tenant.name);
    final memberName =
        language == AppLanguage.marathi ? member.marathiName : member.name;
    final feedName =
        language == AppLanguage.marathi ? entry.feedNameMr : entry.feedNameEn;
    final unitText = strings.feedUnitDisplay(entry.unit, entry.unitWeightKg);
    final details = entry.formatRateDetails(
      unitText,
      AppFormatters.formatQty,
      AppFormatters.formatInr,
      qtyLabel: strings.qtyShortLabel,
    );

    final dairyCode = tenant?.dairyCode.trim() ?? '';
    final dairyHeader =
        '*$dairyName*${tenant != null && tenant.location.isNotEmpty ? ' (${tenant.location})' : ''}${dairyCode.isNotEmpty ? ' | ${language == AppLanguage.marathi ? 'कोड' : 'Code'}: $dairyCode' : ''}';
    final buf = StringBuffer()
      ..writeln(dairyHeader)
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('*${strings.whatsappReceiptTitle}*')
      ..writeln(AppFormatters.formatDate(entry.issuedDate, language))
      ..writeln()
      ..writeln('$memberName (${member.cattleGroupCode})')
      ..writeln(feedName)
      ..writeln(details)
      ..writeln('*${strings.receiptTotalLabel}: ${AppFormatters.formatInr(entry.totalCost)}*');

    if (entry.deferToNextMuster) {
      buf.writeln('(${strings.deferredToNextLabel})');
    }
    if (updatedPendingBalance != null) {
      buf
        ..writeln('━━━━━━━━━━━━━━━━━━━━')
        ..writeln(
          '${strings.updatedPendingLabel}: *${AppFormatters.formatInr(updatedPendingBalance)}*',
        );
    }

    final result = buf.toString().trim();
    if (!plainText) return result;
    return result.replaceAll('*', '').replaceAll('━━━━━━━━━━━━━━━━━━━━', '--------------------');
  }

  /// Builds a cancellation WhatsApp/SMS message sent when a previously messaged
  /// feed/bag issue entry is deleted from a member's profile.
  static String buildFeedIssueDeletedText({
    required DairyTenant? tenant,
    required FarmerAccount member,
    required FeedIssueEntry entry,
    required double? updatedPendingBalance,
    required AppLanguage language,
    required AppStrings strings,
    bool plainText = false,
  }) {
    final isMr = language == AppLanguage.marathi;
    final dairyName = tenant == null
        ? strings.appTitle
        : (isMr ? tenant.marathiName : tenant.name);
    final memberName = isMr ? member.marathiName : member.name;
    final feedName = isMr ? entry.feedNameMr : entry.feedNameEn;
    final unitText = strings.feedUnitDisplay(entry.unit, entry.unitWeightKg);
    final details = entry.formatRateDetails(
      unitText,
      AppFormatters.formatQty,
      AppFormatters.formatInr,
      qtyLabel: strings.qtyShortLabel,
    );
    final dairyCode = tenant?.dairyCode.trim() ?? '';
    final dairyHeader =
        '*$dairyName*${tenant != null && tenant.location.isNotEmpty ? ' (${tenant.location})' : ''}${dairyCode.isNotEmpty ? ' | ${isMr ? 'कोड' : 'Code'}: $dairyCode' : ''}';
    final heading = isMr
        ? 'खाद्य नोंद रद्द / डिलीट'
        : 'Feed Entry Cancelled / Deleted';
    final cancelledLabel = isMr ? 'रद्द केलेली रक्कम' : 'Cancelled Amount';
    final origDateLabel = isMr ? 'मूळ तारीख' : 'Original Date';
    final noteLine = isMr
        ? 'ही खाद्य नोंद तुमच्या खात्यातून डिलीट करण्यात आली आहे.'
        : 'This feed entry has been deleted from your account.';

    final buf = StringBuffer()
      ..writeln(dairyHeader)
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('*$heading*')
      ..writeln('$origDateLabel: ${AppFormatters.formatDate(entry.issuedDate, language)}')
      ..writeln()
      ..writeln('$memberName (${member.cattleGroupCode})')
      ..writeln(feedName)
      ..writeln(details)
      ..writeln('*$cancelledLabel: ${AppFormatters.formatInr(entry.totalCost)}*')
      ..writeln(noteLine);

    if (updatedPendingBalance != null) {
      buf
        ..writeln('━━━━━━━━━━━━━━━━━━━━')
        ..writeln(
          '${strings.updatedPendingLabel}: *${AppFormatters.formatInr(updatedPendingBalance)}*',
        );
    }

    final result = buf.toString().trim();
    if (!plainText) return result;
    return result
        .replaceAll('*', '')
        .replaceAll('━━━━━━━━━━━━━━━━━━━━', '--------------------');
  }

  static String buildMemberHishobText({
    required DairyTenant? tenant,
    required FarmerAccount member,
    required MusterCycle? activeCycle,
    required FarmerMusterSummary? activeSummary,
    required List<FeedIssueEntry> allIssues,
    required List<PaymentRecord> allPayments,
    required AppLanguage language,
    required AppStrings strings,
    String? periodLabel,
    double? openingBalance,
    double? feedAmount,
    double? paymentsAmount,
    double? pendingBalance,
    List<FeedIssueEntry>? periodIssues,
  }) {
    final dairyName = tenant == null
        ? strings.appTitle
        : (language == AppLanguage.marathi ? tenant.marathiName : tenant.name);
    final memberName =
        language == AppLanguage.marathi ? member.marathiName : member.name;
    final cycleLabel = periodLabel ??
        (activeCycle != null
            ? AppFormatters.formatMusterRange(activeCycle, language)
            : '-');
    final effectiveIssues = periodIssues ?? allIssues;
    final effectiveOpening =
        openingBalance ?? activeSummary?.openingCarryForward ?? 0;
    final effectiveFeed = feedAmount ?? activeSummary?.feedTakenAmount ?? 0;
    final effectivePaid =
        paymentsAmount ?? activeSummary?.paymentsReceived ?? 0;
    final effectivePending =
        pendingBalance ?? activeSummary?.netPendingBalance ?? 0;

    final grouped = <String, ({String name, FeedUnit unit, double weightKg, double qty, double cost})>{};
    for (final issue in effectiveIssues) {
      final key = '${issue.feedItemId}_${issue.unit.name}_${issue.unitWeightKg}';
      final title =
          language == AppLanguage.marathi ? issue.feedNameMr : issue.feedNameEn;
      final existing = grouped[key];
      if (existing == null) {
        grouped[key] = (
          name: title,
          unit: issue.unit,
          weightKg: issue.unitWeightKg,
          qty: issue.quantity,
          cost: issue.totalCost,
        );
      } else {
        grouped[key] = (
          name: existing.name,
          unit: existing.unit,
          weightKg: existing.weightKg,
          qty: existing.qty + issue.quantity,
          cost: existing.cost + issue.totalCost,
        );
      }
    }

    final totalBagsInPeriod =
        effectiveIssues.fold<double>(0.0, (sum, e) => sum + e.quantity);
    final totalFeedAll =
        allIssues.fold<double>(0.0, (sum, e) => sum + e.totalCost);
    final totalPaidAll =
        allPayments.fold<double>(0.0, (sum, p) => sum + p.amount);

    final dairyCode = tenant?.dairyCode.trim() ?? '';
    final buf = StringBuffer()
      ..writeln('*$dairyName*${tenant != null && tenant.location.isNotEmpty ? ' (${tenant.location})' : ''}${dairyCode.isNotEmpty ? ' | ${language == AppLanguage.marathi ? 'कोड' : 'Code'}: $dairyCode' : ''}')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('*${strings.memberProfileTitle}*')
      ..writeln('$memberName (${member.cattleGroupCode})')
      ..writeln('${strings.whatsappNoLabel}: ${member.phone}')
      ..writeln('${strings.selectMusterCycle}: $cycleLabel')
      ..writeln()
      ..writeln('*${strings.currentMusterStatusLabel}*')
      ..writeln(
        '• ${strings.openingCarryForward}: ${AppFormatters.formatInr(effectiveOpening)}',
      )
      ..writeln(
        '• ${strings.bagsTakenLabel}: ${AppFormatters.formatQty(totalBagsInPeriod)}',
      )
      ..writeln(
        '• ${strings.feedTakenInCycle}: ${AppFormatters.formatInr(effectiveFeed)}',
      )
      ..writeln(
        '• ${strings.paymentsReceived}: ${AppFormatters.formatInr(effectivePaid)}',
      )
      ..writeln(
        '• *${strings.netPendingCarryForward}: ${AppFormatters.formatInr(effectivePending)}*',
      )
      ..writeln()
      ..writeln(
        '${strings.totalFeedAllTimeLabel}: ${AppFormatters.formatInr(totalFeedAll)}',
      )
      ..writeln(
        '${strings.totalPaidAllTimeLabel}: ${AppFormatters.formatInr(totalPaidAll)}',
      );

    if (grouped.isNotEmpty) {
      buf.writeln();
      buf.writeln('*${strings.feedSummaryByItemTitle}*');
      for (final item in grouped.values) {
        buf.writeln(
          '• ${item.name}: ${strings.qtyShortLabel}: ${AppFormatters.formatQty(item.qty)} (${strings.feedUnitDisplay(item.unit, item.weightKg)}) (${AppFormatters.formatInr(item.cost)})',
        );
      }
    }

    if (effectiveIssues.isNotEmpty) {
      buf.writeln();
      buf.writeln('*${strings.allFeedEntriesTitle}*');
      for (final issue in effectiveIssues.take(10)) {
        final title =
            language == AppLanguage.marathi ? issue.feedNameMr : issue.feedNameEn;
        final details = issue.formatRateDetails(
          strings.feedUnitDisplay(issue.unit, issue.unitWeightKg),
          AppFormatters.formatQty,
          AppFormatters.formatInr,
          qtyLabel: strings.qtyShortLabel,
        );
        buf.writeln(
          '• $title (${AppFormatters.formatDate(issue.issuedDate, language)}): $details = ${AppFormatters.formatInr(issue.totalCost)}',
        );
      }
    }

    return buf.toString().trim();
  }

  static String buildPeriodReportText({
    required DairyTenant? tenant,
    required PeriodReportData report,
    required AppLanguage language,
    required AppStrings strings,
  }) {
    final dairyName = tenant == null
        ? strings.appTitle
        : (language == AppLanguage.marathi ? tenant.marathiName : tenant.name);
    final periodKind = switch (report.periodType) {
      ReportPeriodType.muster => strings.reportTypeMuster,
      ReportPeriodType.month => strings.reportTypeMonth,
      ReportPeriodType.year => strings.reportTypeYear,
      ReportPeriodType.customRange => strings.customDateRangeTitle,
    };

    final dairyCode = tenant?.dairyCode.trim() ?? '';
    final buf = StringBuffer()
      ..writeln('*$dairyName*${tenant != null && tenant.location.isNotEmpty ? ' (${tenant.location})' : ''}${dairyCode.isNotEmpty ? ' | ${language == AppLanguage.marathi ? 'कोड' : 'Code'}: $dairyCode' : ''}')
      ..writeln('${strings.reportsTitle} ($periodKind: ${report.periodLabel})')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln(
        '• ${strings.openingCarryForward}: ${AppFormatters.formatInr(report.totalOpeningBalance)}',
      )
      ..writeln(
        '• ${strings.totalFeedIssued}: ${AppFormatters.formatInr(report.totalFeedAmount)}',
      )
      ..writeln(
        '• ${strings.paymentsReceived}: ${AppFormatters.formatInr(report.totalPaymentsAmount)}',
      )
      ..writeln(
        '• *${strings.netPendingCarryForward}: ${AppFormatters.formatInr(report.totalPendingBalance)}*',
      )
      ..writeln()
      ..writeln('*${strings.memberBreakdownTitle}*');

    for (final row in report.memberRows) {
      final memberName = language == AppLanguage.marathi
          ? row.farmer.marathiName
          : row.farmer.name;
      buf.writeln(
        '• $memberName (${row.farmer.cattleGroupCode}) — '
        '${strings.feedShortLabel}: ${AppFormatters.formatInr(row.feedAmount)}, '
        '${strings.paidShortLabel}: ${AppFormatters.formatInr(row.paymentsAmount)}, '
        '${strings.pendingShortLabel}: ${AppFormatters.formatInr(row.pendingBalance)}',
      );
    }

    return buf.toString().trim();
  }
}

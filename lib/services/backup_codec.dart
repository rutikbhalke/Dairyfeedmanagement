import 'dart:convert';
import 'dart:typed_data';

import 'package:intl/intl.dart';

import '../models/backup_models.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';

/// Pure UTF-8 serializer, secret scrubber, and strict validator for DairyBook
/// local and Google Drive backups.
class BackupCodec {
  static final Set<String> _sensitiveKeys = {
    'password',
    'oauthtoken',
    'accesstoken',
    'refreshtoken',
    'idtoken',
    'clientsecret',
    'signingsecret',
    'licensesigningsecret',
    'whatsappwebhookurl',
    'smswebhookurl',
    'apikey',
    'token',
    'secret',
  };

  /// Filename format for local backups: `dairybook-Backup-YYYYMMDD-HHmm.json`
  static String buildLocalFilename(DateTime now) {
    final stamp = DateFormat('yyyyMMdd-HHmm').format(now);
    return '${BackupConfig.appPrefix}-Backup-$stamp.json';
  }

  /// Filename format for Drive backups (max one per day): `dairybook-Backup-YYYYMMDD.json`
  static String buildDriveFilename(DateTime now) {
    final day = DateFormat('yyyyMMdd').format(now);
    return '${BackupConfig.appPrefix}-Backup-$day.json';
  }

  /// Filename format for automatic pre-restore safety backups.
  static String buildSafetyFilename(DateTime now) {
    final stamp = DateFormat('yyyyMMdd-HHmmss').format(now);
    return '${BackupConfig.appPrefix}-Safety-$stamp.json';
  }

  /// Formats byte sizes cleanly for UI display.
  static String formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(2)} MB';
  }

  /// Recursively removes passwords, OAuth tokens, client secrets, and webhook
  /// secrets so sensitive credentials are never exported into backup files.
  static dynamic sanitizeValue(dynamic value) {
    if (value is Map) {
      final result = <String, dynamic>{};
      value.forEach((rawKey, rawVal) {
        final key = rawKey.toString();
        if (_sensitiveKeys.contains(key.toLowerCase())) return;
        result[key] = sanitizeValue(rawVal);
      });
      return result;
    }
    if (value is List) {
      return value.map(sanitizeValue).toList();
    }
    return value;
  }

  /// Encodes a complete, UTF-8 JSON backup package preserving Marathi, Hindi,
  /// English, and all Unicode characters verbatim.
  static Uint8List encodeFullBackupBytes({
    required DateTime createdAt,
    required Map<String, dynamic> fullTenantData,
    required Map<String, dynamic> appSettings,
  }) {
    final sanitizedData = sanitizeValue(fullTenantData) as Map<String, dynamic>;
    final sanitizedSettings = sanitizeValue(appSettings) as Map<String, dynamic>;

    final envelope = <String, dynamic>{
      'format': BackupConfig.format,
      'schemaVersion': BackupConfig.schemaVersion,
      'createdAt': createdAt.toUtc().toIso8601String(),
      'appData': <String, dynamic>{
        'appName': BackupConfig.appName,
        ...sanitizedData,
        'settings': sanitizedSettings,
      },
    };
    final jsonText = jsonEncode(envelope);
    return Uint8List.fromList(utf8.encode(jsonText));
  }

  /// Convenience string wrapper over [encodeFullBackupBytes].
  static String encodeFullBackupJson({
    required DateTime createdAt,
    required Map<String, dynamic> fullTenantData,
    required Map<String, dynamic> appSettings,
  }) {
    return utf8.decode(
      encodeFullBackupBytes(
        createdAt: createdAt,
        fullTenantData: fullTenantData,
        appSettings: appSettings,
      ),
    );
  }

  /// Strictly decodes and validates a backup byte buffer before any restore.
  static DecodedBackupPackage validateAndDecodeBytes(
    Uint8List bytes, {
    required String targetTenantId,
  }) {
    if (bytes.isEmpty) {
      throw const BackupException(
        BackupErrorCode.invalidJson,
        'Backup file is empty.',
      );
    }
    String jsonText;
    try {
      jsonText = utf8.decode(bytes, allowMalformed: false);
    } on FormatException {
      throw const BackupException(
        BackupErrorCode.invalidJson,
        'Backup file is not valid UTF-8 text.',
      );
    }
    return validateAndDecodeJson(jsonText, targetTenantId: targetTenantId);
  }

  /// Strictly decodes and validates a backup JSON string before any restore.
  static DecodedBackupPackage validateAndDecodeJson(
    String jsonText, {
    required String targetTenantId,
  }) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(jsonText);
    } on FormatException {
      throw const BackupException(
        BackupErrorCode.invalidJson,
        'Backup file contains malformed JSON.',
      );
    }

    if (decoded is! Map) {
      throw const BackupException(
        BackupErrorCode.invalidJson,
        'Backup root must be a JSON object.',
      );
    }

    final map = Map<String, dynamic>.from(decoded);
    final format = map['format']?.toString() ?? '';
    if (format != BackupConfig.format) {
      throw BackupException(
        BackupErrorCode.invalidJson,
        'Invalid backup format. Expected "${BackupConfig.format}".',
      );
    }

    final rawVersion = map['schemaVersion'];
    final version = rawVersion is int
        ? rawVersion
        : (rawVersion is num && rawVersion == rawVersion.roundToDouble()
            ? rawVersion.toInt()
            : -1);
    if (version != BackupConfig.schemaVersion) {
      throw BackupException(
        BackupErrorCode.unsupportedSchema,
        'Unsupported backup schema version: $rawVersion.',
      );
    }

    final createdAtRaw = map['createdAt']?.toString() ?? '';
    final createdAt = DateTime.tryParse(createdAtRaw);
    if (createdAt == null) {
      throw const BackupException(
        BackupErrorCode.invalidJson,
        'Backup is missing a valid ISO-8601 createdAt timestamp.',
      );
    }

    final rawAppData = map['appData'];
    if (rawAppData is! Map) {
      throw const BackupException(
        BackupErrorCode.invalidJson,
        'Backup is missing required appData section.',
      );
    }
    final appData = Map<String, dynamic>.from(rawAppData);

    for (final section in BackupConfig.requiredSections) {
      if (!appData.containsKey(section)) {
        throw BackupException(
          BackupErrorCode.invalidJson,
          'Backup is missing required section "$section".',
        );
      }
      final value = appData[section];
      if (section == 'tenant') {
        if (value is! Map) {
          throw const BackupException(
            BackupErrorCode.invalidJson,
            'Backup tenant section is invalid.',
          );
        }
      } else if (value is! List) {
        throw BackupException(
          BackupErrorCode.invalidJson,
          'Backup section "$section" must be a list.',
        );
      }
    }

    try {
      final tenant = DairyTenant.fromMap(
        Map<String, dynamic>.from(appData['tenant'] as Map),
      ).copyWith(id: targetTenantId);

      List<T> parseList<T>(
        String key,
        T Function(Map<String, dynamic>) builder,
      ) {
        final rawList = appData[key] as List;
        return rawList.map((entry) {
          if (entry is! Map) {
            throw BackupException(
              BackupErrorCode.invalidJson,
              'Invalid record inside "$key".',
            );
          }
          return builder({
            ...Map<String, dynamic>.from(entry),
            'tenantId': targetTenantId,
          });
        }).toList();
      }

      final managers = parseList('managers', ManagerProfile.fromMap);
      final farmers = parseList('farmers', FarmerAccount.fromMap);
      final feedItems = parseList('feedItems', FeedItem.fromMap);
      final musterCycles = parseList('musterCycles', MusterCycle.fromMap);
      final feedIssues = parseList('feedIssues', FeedIssueEntry.fromMap);
      final restockEntries =
          parseList('restockEntries', StockRestockEntry.fromMap);
      final payments = parseList('payments', PaymentRecord.fromMap);

      final rawSettings = appData['settings'];
      final settings = rawSettings is Map
          ? Map<String, dynamic>.from(rawSettings)
          : <String, dynamic>{};

      return DecodedBackupPackage(
        format: format,
        schemaVersion: version,
        createdAt: createdAt,
        tenant: tenant,
        managers: managers,
        farmers: farmers,
        feedItems: feedItems,
        musterCycles: musterCycles,
        feedIssues: feedIssues,
        restockEntries: restockEntries,
        payments: payments,
        settings: settings,
        rawAppData: appData,
      );
    } on BackupException {
      rethrow;
    } catch (_) {
      throw const BackupException(
        BackupErrorCode.invalidJson,
        'One or more backup records are corrupted or invalid.',
      );
    }
  }
}

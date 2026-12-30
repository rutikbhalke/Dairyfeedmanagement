import 'dart:typed_data';

import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';

/// App-specific constants for the reusable backup & Drive sync module.
class BackupConfig {
  static const String appName = 'DairyBook';
  static const String appPrefix = 'dairybook';
  static const String format = '${appPrefix}_backup';
  static const int schemaVersion = 1;
  static const String driveFolderName = '$appName Backups';
  static const String driveScope = 'https://www.googleapis.com/auth/drive.file';
  static const int autoBackupIntervalDays = 2;
  static const int maxHistoryEntries = 30;
  static const Duration metadataTimeout = Duration(seconds: 20);
  static const Duration transferTimeout = Duration(seconds: 30);

  static const List<String> requiredSections = [
    'tenant',
    'managers',
    'farmers',
    'feedItems',
    'musterCycles',
    'feedIssues',
    'restockEntries',
    'payments',
  ];
}

enum BackupErrorCode {
  signInCancelled,
  wrongGoogleAccount,
  driveApiDisabled,
  networkUnavailable,
  uploadTimeout,
  downloadTimeout,
  fileNotFound,
  invalidJson,
  unsupportedSchema,
  insufficientPermission,
  restoreFailure,
  notConnected,
  notConfigured,
  localStorageError,
  unknown,
}

class BackupException implements Exception {
  const BackupException(this.code, this.message);

  final BackupErrorCode code;
  final String message;

  @override
  String toString() => 'BackupException(${code.name}): $message';
}

enum BackupSource { local, drive, auto, safety }

enum BackupAction { create, upload, restore, failed }

class BackupHistoryEntry {
  const BackupHistoryEntry({
    required this.id,
    required this.source,
    required this.action,
    required this.filename,
    required this.sizeBytes,
    required this.timestamp,
    required this.success,
    this.accountEmail,
    this.errorMessage,
  });

  final String id;
  final BackupSource source;
  final BackupAction action;
  final String filename;
  final int sizeBytes;
  final DateTime timestamp;
  final bool success;
  final String? accountEmail;
  final String? errorMessage;

  Map<String, dynamic> toMap() => {
        'id': id,
        'source': source.name,
        'action': action.name,
        'filename': filename,
        'sizeBytes': sizeBytes,
        'timestamp': timestamp.toIso8601String(),
        'success': success,
        if (accountEmail != null && accountEmail!.isNotEmpty)
          'accountEmail': accountEmail,
        if (errorMessage != null && errorMessage!.isNotEmpty)
          'errorMessage': errorMessage,
      };

  factory BackupHistoryEntry.fromMap(Map<String, dynamic> map) {
    final sourceName = (map['source'] ?? 'local').toString();
    final actionName = (map['action'] ?? 'create').toString();
    return BackupHistoryEntry(
      id: (map['id'] ?? '').toString(),
      source: BackupSource.values.firstWhere(
        (s) => s.name == sourceName,
        orElse: () => BackupSource.local,
      ),
      action: BackupAction.values.firstWhere(
        (a) => a.name == actionName,
        orElse: () => BackupAction.create,
      ),
      filename: (map['filename'] ?? '').toString(),
      sizeBytes: (map['sizeBytes'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.tryParse((map['timestamp'] ?? '').toString()) ??
          DateTime.fromMillisecondsSinceEpoch(0),
      success: map['success'] == true,
      accountEmail: map['accountEmail']?.toString(),
      errorMessage: map['errorMessage']?.toString(),
    );
  }
}

class DriveBackupFile {
  const DriveBackupFile({
    required this.id,
    required this.name,
    required this.modifiedTime,
    required this.sizeBytes,
  });

  final String id;
  final String name;
  final DateTime modifiedTime;
  final int sizeBytes;
}

class LocalBackupFileResult {
  const LocalBackupFileResult({
    required this.filename,
    required this.bytes,
    required this.sizeBytes,
    required this.createdAt,
    this.path,
  });

  final String filename;
  final Uint8List bytes;
  final int sizeBytes;
  final DateTime createdAt;
  final String? path;
}

class PickedBackupFile {
  const PickedBackupFile({
    required this.filename,
    required this.bytes,
    required this.sizeBytes,
  });

  final String filename;
  final Uint8List bytes;
  final int sizeBytes;
}

class BackupMetadata {
  const BackupMetadata({
    this.connectedEmail,
    this.driveFolderId,
    this.autoBackupEnabled = false,
    this.lastLocalBackupAt,
    this.lastLocalBackupFilename,
    this.lastLocalBackupSizeBytes,
    this.lastDriveBackupAt,
    this.lastDriveBackupFilename,
    this.lastDriveBackupSizeBytes,
    this.lastConnectionTestAt,
    this.lastConnectionTestOk,
    this.lastAutoBackupError,
    this.history = const [],
  });

  final String? connectedEmail;
  final String? driveFolderId;
  final bool autoBackupEnabled;
  final DateTime? lastLocalBackupAt;
  final String? lastLocalBackupFilename;
  final int? lastLocalBackupSizeBytes;
  final DateTime? lastDriveBackupAt;
  final String? lastDriveBackupFilename;
  final int? lastDriveBackupSizeBytes;
  final DateTime? lastConnectionTestAt;
  final bool? lastConnectionTestOk;
  final String? lastAutoBackupError;
  final List<BackupHistoryEntry> history;

  bool get isDriveConnected =>
      connectedEmail != null && connectedEmail!.trim().isNotEmpty;

  BackupMetadata copyWith({
    String? connectedEmail,
    bool clearConnectedEmail = false,
    String? driveFolderId,
    bool clearDriveFolderId = false,
    bool? autoBackupEnabled,
    DateTime? lastLocalBackupAt,
    String? lastLocalBackupFilename,
    int? lastLocalBackupSizeBytes,
    DateTime? lastDriveBackupAt,
    String? lastDriveBackupFilename,
    int? lastDriveBackupSizeBytes,
    DateTime? lastConnectionTestAt,
    bool clearConnectionTest = false,
    bool? lastConnectionTestOk,
    String? lastAutoBackupError,
    bool clearAutoBackupError = false,
    List<BackupHistoryEntry>? history,
  }) {
    return BackupMetadata(
      connectedEmail: clearConnectedEmail
          ? null
          : (connectedEmail ?? this.connectedEmail),
      driveFolderId:
          clearDriveFolderId ? null : (driveFolderId ?? this.driveFolderId),
      autoBackupEnabled: autoBackupEnabled ?? this.autoBackupEnabled,
      lastLocalBackupAt: lastLocalBackupAt ?? this.lastLocalBackupAt,
      lastLocalBackupFilename:
          lastLocalBackupFilename ?? this.lastLocalBackupFilename,
      lastLocalBackupSizeBytes:
          lastLocalBackupSizeBytes ?? this.lastLocalBackupSizeBytes,
      lastDriveBackupAt: lastDriveBackupAt ?? this.lastDriveBackupAt,
      lastDriveBackupFilename:
          lastDriveBackupFilename ?? this.lastDriveBackupFilename,
      lastDriveBackupSizeBytes:
          lastDriveBackupSizeBytes ?? this.lastDriveBackupSizeBytes,
      lastConnectionTestAt: clearConnectionTest
          ? null
          : (lastConnectionTestAt ?? this.lastConnectionTestAt),
      lastConnectionTestOk: clearConnectionTest
          ? null
          : (lastConnectionTestOk ?? this.lastConnectionTestOk),
      lastAutoBackupError: clearAutoBackupError
          ? null
          : (lastAutoBackupError ?? this.lastAutoBackupError),
      history: history ?? this.history,
    );
  }

  Map<String, dynamic> toMap() => {
        if (connectedEmail != null) 'connectedEmail': connectedEmail,
        if (driveFolderId != null) 'driveFolderId': driveFolderId,
        'autoBackupEnabled': autoBackupEnabled,
        if (lastLocalBackupAt != null)
          'lastLocalBackupAt': lastLocalBackupAt!.toIso8601String(),
        if (lastLocalBackupFilename != null)
          'lastLocalBackupFilename': lastLocalBackupFilename,
        if (lastLocalBackupSizeBytes != null)
          'lastLocalBackupSizeBytes': lastLocalBackupSizeBytes,
        if (lastDriveBackupAt != null)
          'lastDriveBackupAt': lastDriveBackupAt!.toIso8601String(),
        if (lastDriveBackupFilename != null)
          'lastDriveBackupFilename': lastDriveBackupFilename,
        if (lastDriveBackupSizeBytes != null)
          'lastDriveBackupSizeBytes': lastDriveBackupSizeBytes,
        if (lastConnectionTestAt != null)
          'lastConnectionTestAt': lastConnectionTestAt!.toIso8601String(),
        if (lastConnectionTestOk != null)
          'lastConnectionTestOk': lastConnectionTestOk,
        if (lastAutoBackupError != null)
          'lastAutoBackupError': lastAutoBackupError,
        'history': history.map((e) => e.toMap()).toList(),
      };

  factory BackupMetadata.fromMap(Map<String, dynamic> map) {
    DateTime? parseDt(dynamic raw) {
      if (raw is String && raw.isNotEmpty) return DateTime.tryParse(raw);
      return null;
    }

    final rawHistory = map['history'];
    final history = rawHistory is List
        ? rawHistory
            .whereType<Map>()
            .map((e) => BackupHistoryEntry.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : const <BackupHistoryEntry>[];

    return BackupMetadata(
      connectedEmail: map['connectedEmail']?.toString(),
      driveFolderId: map['driveFolderId']?.toString(),
      autoBackupEnabled: map['autoBackupEnabled'] == true,
      lastLocalBackupAt: parseDt(map['lastLocalBackupAt']),
      lastLocalBackupFilename: map['lastLocalBackupFilename']?.toString(),
      lastLocalBackupSizeBytes: (map['lastLocalBackupSizeBytes'] as num?)?.toInt(),
      lastDriveBackupAt: parseDt(map['lastDriveBackupAt']),
      lastDriveBackupFilename: map['lastDriveBackupFilename']?.toString(),
      lastDriveBackupSizeBytes: (map['lastDriveBackupSizeBytes'] as num?)?.toInt(),
      lastConnectionTestAt: parseDt(map['lastConnectionTestAt']),
      lastConnectionTestOk: map['lastConnectionTestOk'] as bool?,
      lastAutoBackupError: map['lastAutoBackupError']?.toString(),
      history: history,
    );
  }
}

/// Validated, strongly typed backup payload ready for safe transactional restore.
class DecodedBackupPackage {
  const DecodedBackupPackage({
    required this.format,
    required this.schemaVersion,
    required this.createdAt,
    required this.tenant,
    required this.managers,
    required this.farmers,
    required this.feedItems,
    required this.musterCycles,
    required this.feedIssues,
    required this.restockEntries,
    required this.payments,
    required this.settings,
    required this.rawAppData,
  });

  final String format;
  final int schemaVersion;
  final DateTime createdAt;
  final DairyTenant tenant;
  final List<ManagerProfile> managers;
  final List<FarmerAccount> farmers;
  final List<FeedItem> feedItems;
  final List<MusterCycle> musterCycles;
  final List<FeedIssueEntry> feedIssues;
  final List<StockRestockEntry> restockEntries;
  final List<PaymentRecord> payments;
  final Map<String, dynamic> settings;
  final Map<String, dynamic> rawAppData;
}

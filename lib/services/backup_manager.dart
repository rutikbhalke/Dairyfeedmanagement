import 'dart:convert';
import 'dart:typed_data';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/backup_models.dart';
import 'backup_codec.dart';
import 'backup_file_helper.dart';
import 'google_drive_service.dart';

/// Persistence store for per-tenant backup metadata (no tokens or secrets).
abstract class BackupMetadataStore {
  Future<BackupMetadata> load(String tenantId);
  Future<void> save(String tenantId, BackupMetadata metadata);
}

class SharedPrefsBackupMetadataStore implements BackupMetadataStore {
  static String _key(String tenantId) => 'dairybook_backup_meta_$tenantId';

  @override
  Future<BackupMetadata> load(String tenantId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(tenantId));
    if (raw == null || raw.isEmpty) return const BackupMetadata();
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map) {
        return BackupMetadata.fromMap(Map<String, dynamic>.from(decoded));
      }
    } catch (_) {}
    return const BackupMetadata();
  }

  @override
  Future<void> save(String tenantId, BackupMetadata metadata) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(tenantId), jsonEncode(metadata.toMap()));
  }
}

class InMemoryBackupMetadataStore implements BackupMetadataStore {
  final Map<String, BackupMetadata> _map = {};

  @override
  Future<BackupMetadata> load(String tenantId) async =>
      _map[tenantId] ?? const BackupMetadata();

  @override
  Future<void> save(String tenantId, BackupMetadata metadata) async {
    _map[tenantId] = metadata;
  }
}

/// Abstract local file I/O adapter for testability across Android, Web, and tests.
abstract class LocalBackupFileStore {
  Future<LocalBackupFileResult> writeAndVerify({
    required Uint8List bytes,
    required String filename,
    required DateTime createdAt,
  });

  Future<bool> share({
    required LocalBackupFileResult file,
    required String title,
  });

  Future<PickedBackupFile?> pickJsonFile();
}

class PlatformLocalBackupFileStore implements LocalBackupFileStore {
  @override
  Future<LocalBackupFileResult> writeAndVerify({
    required Uint8List bytes,
    required String filename,
    required DateTime createdAt,
  }) async {
    final saved = await writeVerifiedTempBackupFile(
      bytes: bytes,
      filename: filename,
      createdAt: createdAt,
    );
    if (saved == null) {
      throw const BackupException(
        BackupErrorCode.localStorageError,
        'Could not write or verify the local backup file.',
      );
    }
    return saved;
  }

  @override
  Future<bool> share({
    required LocalBackupFileResult file,
    required String title,
  }) {
    return shareTempBackupFile(file: file, title: title);
  }

  @override
  Future<PickedBackupFile?> pickJsonFile() {
    return pickBackupJsonFile();
  }
}

/// Reusable orchestrator handling Local Backup, Google Drive Backup/Restore,
/// 2-day Automatic Backup, Account Switching, Safety Backups, and History.
class BackupManager {
  BackupManager({
    GoogleDriveAuthProvider? authProvider,
    GoogleDriveApiClient? driveApi,
    LocalBackupFileStore? fileStore,
    BackupMetadataStore? metadataStore,
    DateTime Function()? clockProvider,
  })  : _auth = authProvider ?? GoogleSignInDriveAuthProvider(),
        _drive = driveApi ?? HttpGoogleDriveApiClient(),
        _files = fileStore ?? PlatformLocalBackupFileStore(),
        _metaStore = metadataStore ?? SharedPrefsBackupMetadataStore(),
        _clock = clockProvider ?? DateTime.now;

  final GoogleDriveAuthProvider _auth;
  final GoogleDriveApiClient _drive;
  final LocalBackupFileStore _files;
  final BackupMetadataStore _metaStore;
  final DateTime Function() _clock;

  final Map<String, LocalBackupFileResult> _lastLocalFile = {};
  final Map<String, Uint8List> _safetyBackups = {};
  bool _autoRunning = false;

  LocalBackupFileResult? lastCreatedLocalFile(String tenantId) =>
      _lastLocalFile[tenantId];

  Uint8List? lastSafetyBackupBytes(String tenantId) => _safetyBackups[tenantId];

  Future<BackupMetadata> loadMetadata(String tenantId) =>
      _metaStore.load(tenantId);

  Future<BackupMetadata> _appendHistory(
    String tenantId,
    BackupMetadata meta,
    BackupHistoryEntry entry,
  ) async {
    final nextHistory = [entry, ...meta.history]
        .take(BackupConfig.maxHistoryEntries)
        .toList();
    final updated = meta.copyWith(history: nextHistory);
    await _metaStore.save(tenantId, updated);
    return updated;
  }

  /// Returns true when automatic 2-day backup is due (e.g., 01 Jan -> 03 Jan).
  /// Catches up automatically if the user opens the app after missing a day.
  bool isAutoBackupDue(BackupMetadata meta, DateTime now) {
    if (!meta.autoBackupEnabled || !meta.isDriveConnected) return false;
    final last = meta.lastDriveBackupAt;
    if (last == null) return true;
    final todayDate = DateTime(now.year, now.month, now.day);
    final lastDate = DateTime(last.year, last.month, last.day);
    return todayDate.difference(lastDate).inDays >=
        BackupConfig.autoBackupIntervalDays;
  }

  Future<BackupMetadata> setAutoBackupEnabled(
    String tenantId,
    bool enabled,
  ) async {
    final meta = await _metaStore.load(tenantId);
    final updated = meta.copyWith(
      autoBackupEnabled: enabled,
      clearAutoBackupError: true,
    );
    await _metaStore.save(tenantId, updated);
    return updated;
  }

  /// Creates a verified UTF-8 local backup file (`dairybook-Backup-YYYYMMDD-HHmm.json`).
  Future<({LocalBackupFileResult file, BackupMetadata metadata})>
      createLocalBackup({
    required String tenantId,
    required Map<String, dynamic> fullTenantData,
    required Map<String, dynamic> appSettings,
  }) async {
    final now = _clock();
    final filename = BackupCodec.buildLocalFilename(now);
    final bytes = BackupCodec.encodeFullBackupBytes(
      createdAt: now,
      fullTenantData: fullTenantData,
      appSettings: appSettings,
    );
    final file = await _files.writeAndVerify(
      bytes: bytes,
      filename: filename,
      createdAt: now,
    );
    _lastLocalFile[tenantId] = file;

    var meta = await _metaStore.load(tenantId);
    meta = meta.copyWith(
      lastLocalBackupAt: now,
      lastLocalBackupFilename: file.filename,
      lastLocalBackupSizeBytes: file.sizeBytes,
    );
    meta = await _appendHistory(
      tenantId,
      meta,
      BackupHistoryEntry(
        id: 'bk_${now.microsecondsSinceEpoch}',
        source: BackupSource.local,
        action: BackupAction.create,
        filename: file.filename,
        sizeBytes: file.sizeBytes,
        timestamp: now,
        success: true,
      ),
    );
    return (file: file, metadata: meta);
  }

  /// Shares the most recently created local backup (creating a fresh verified
  /// file first if none exists yet).
  Future<({bool shared, LocalBackupFileResult file, BackupMetadata metadata})>
      shareLocalBackup({
    required String tenantId,
    required Map<String, dynamic> fullTenantData,
    required Map<String, dynamic> appSettings,
  }) async {
    final existing = _lastLocalFile[tenantId];
    LocalBackupFileResult file;
    BackupMetadata meta;
    if (existing != null) {
      file = existing;
      meta = await _metaStore.load(tenantId);
    } else {
      final created = await createLocalBackup(
        tenantId: tenantId,
        fullTenantData: fullTenantData,
        appSettings: appSettings,
      );
      file = created.file;
      meta = created.metadata;
    }
    final ok = await _files.share(
      file: file,
      title: '${BackupConfig.appName} Backup',
    );
    return (shared: ok, file: file, metadata: meta);
  }

  Future<PickedBackupFile?> pickLocalBackupFile() => _files.pickJsonFile();

  Future<({GoogleDriveAuthAccount account, BackupMetadata metadata})>
      connectGoogleDrive(String tenantId) async {
    final account = await _auth.connect(forceAccountPicker: false);
    final meta = await _metaStore.load(tenantId);
    final isDifferent = meta.connectedEmail != null &&
        meta.connectedEmail!.toLowerCase() != account.email.toLowerCase();
    final updated = meta.copyWith(
      connectedEmail: account.email,
      clearDriveFolderId: isDifferent,
      clearConnectionTest: isDifferent,
      clearAutoBackupError: true,
    );
    await _metaStore.save(tenantId, updated);
    return (account: account, metadata: updated);
  }

  /// Changes Google account cleanly: clears old email, folder ID, and test
  /// state before signing in to the new account so files never mix.
  Future<
      ({
        GoogleDriveAuthAccount account,
        bool accountChanged,
        BackupMetadata metadata,
      })> switchGoogleAccount(String tenantId) async {
    final previous = await _metaStore.load(tenantId);
    final oldEmail = previous.connectedEmail?.toLowerCase();

    // Clear old cached email, folder ID, and connection test state first.
    final cleared = previous.copyWith(
      clearConnectedEmail: true,
      clearDriveFolderId: true,
      clearConnectionTest: true,
      clearAutoBackupError: true,
    );
    await _metaStore.save(tenantId, cleared);

    final account = await _auth.connect(forceAccountPicker: true);
    final updated = cleared.copyWith(
      connectedEmail: account.email,
    );
    await _metaStore.save(tenantId, updated);

    final changed =
        oldEmail != null && oldEmail != account.email.toLowerCase();
    return (account: account, accountChanged: changed, metadata: updated);
  }

  Future<BackupMetadata> disconnectGoogleDrive(String tenantId) async {
    await _auth.disconnect();
    final meta = await _metaStore.load(tenantId);
    final updated = meta.copyWith(
      clearConnectedEmail: true,
      clearDriveFolderId: true,
      clearConnectionTest: true,
      clearAutoBackupError: true,
    );
    await _metaStore.save(tenantId, updated);
    return updated;
  }

  Future<({bool ok, String? email, BackupMetadata metadata})>
      testDriveConnection(String tenantId) async {
    final now = _clock();
    var meta = await _metaStore.load(tenantId);
    if (!meta.isDriveConnected) {
      throw const BackupException(
        BackupErrorCode.notConnected,
        'Connect your Google Drive account first.',
      );
    }

    try {
      final token = await _auth.getAccessToken(interactive: true);
      final driveEmail = await _drive.testConnection(accessToken: token);
      if (driveEmail != null &&
          meta.connectedEmail != null &&
          driveEmail.toLowerCase() != meta.connectedEmail!.toLowerCase()) {
        throw const BackupException(
          BackupErrorCode.wrongGoogleAccount,
          'Signed-in Google account does not match the connected backup account.',
        );
      }
      final folderId = await _drive.findOrCreateFolder(
        accessToken: token,
        folderName: BackupConfig.driveFolderName,
      );
      meta = meta.copyWith(
        connectedEmail: driveEmail ?? meta.connectedEmail,
        driveFolderId: folderId,
        lastConnectionTestAt: now,
        lastConnectionTestOk: true,
        clearAutoBackupError: true,
      );
      await _metaStore.save(tenantId, meta);
      return (ok: true, email: meta.connectedEmail, metadata: meta);
    } catch (e) {
      meta = meta.copyWith(
        lastConnectionTestAt: now,
        lastConnectionTestOk: false,
      );
      await _metaStore.save(tenantId, meta);
      rethrow;
    }
  }

  /// Uploads a full UTF-8 JSON backup to `DairyBook Backups/dairybook-Backup-YYYYMMDD.json`.
  /// Updates the existing same-day file when present and saves the success
  /// timestamp strictly after the upload finishes.
  Future<({DriveBackupFile file, bool updatedExisting, BackupMetadata metadata})>
      uploadBackupToDrive({
    required String tenantId,
    required Map<String, dynamic> fullTenantData,
    required Map<String, dynamic> appSettings,
    bool isAuto = false,
  }) async {
    final now = _clock();
    final filename = BackupCodec.buildDriveFilename(now);
    var meta = await _metaStore.load(tenantId);

    if (!meta.isDriveConnected) {
      throw const BackupException(
        BackupErrorCode.notConnected,
        'Connect your Google Drive account first.',
      );
    }

    try {
      final token = await _auth.getAccessToken(interactive: !isAuto);
      final folderId = (meta.driveFolderId != null &&
              meta.driveFolderId!.isNotEmpty)
          ? meta.driveFolderId!
          : await _drive.findOrCreateFolder(
              accessToken: token,
              folderName: BackupConfig.driveFolderName,
            );
      if (meta.driveFolderId != folderId) {
        meta = meta.copyWith(driveFolderId: folderId);
        await _metaStore.save(tenantId, meta);
      }

      final bytes = BackupCodec.encodeFullBackupBytes(
        createdAt: now,
        fullTenantData: fullTenantData,
        appSettings: appSettings,
      );

      final existing = await _drive.findBackupByName(
        accessToken: token,
        folderId: folderId,
        filename: filename,
      );

      // Wait until the upload completes before recording success timestamp.
      final uploaded = await _drive.uploadOrUpdateJson(
        accessToken: token,
        folderId: folderId,
        filename: filename,
        bytes: bytes,
        existingFileId: existing?.id,
      );

      meta = meta.copyWith(
        driveFolderId: folderId,
        lastDriveBackupAt: now,
        lastDriveBackupFilename: uploaded.name,
        lastDriveBackupSizeBytes: uploaded.sizeBytes,
        clearAutoBackupError: true,
      );
      meta = await _appendHistory(
        tenantId,
        meta,
        BackupHistoryEntry(
          id: 'bk_${now.microsecondsSinceEpoch}',
          source: isAuto ? BackupSource.auto : BackupSource.drive,
          action: BackupAction.upload,
          filename: uploaded.name,
          sizeBytes: uploaded.sizeBytes,
          timestamp: now,
          success: true,
          accountEmail: meta.connectedEmail,
        ),
      );
      return (
        file: uploaded,
        updatedExisting: existing != null,
        metadata: meta,
      );
    } catch (e) {
      final errMsg =
          e is BackupException ? e.message : 'Google Drive upload failed.';
      meta = meta.copyWith(
        lastAutoBackupError: isAuto ? errMsg : meta.lastAutoBackupError,
      );
      await _appendHistory(
        tenantId,
        meta,
        BackupHistoryEntry(
          id: 'bk_${now.microsecondsSinceEpoch}',
          source: isAuto ? BackupSource.auto : BackupSource.drive,
          action: BackupAction.failed,
          filename: filename,
          sizeBytes: 0,
          timestamp: now,
          success: false,
          accountEmail: meta.connectedEmail,
          errorMessage: errMsg,
        ),
      );
      rethrow;
    }
  }

  /// Runs a non-crashing automatic backup if 2+ calendar days elapsed since the
  /// last successful Drive backup. Safe to call after the UI has loaded.
  Future<BackupMetadata?> runAutoBackupIfDue({
    required String tenantId,
    required Map<String, dynamic> Function() exportFullTenantData,
    required Map<String, dynamic> Function() exportAppSettings,
  }) async {
    if (_autoRunning) return null;
    final meta = await _metaStore.load(tenantId);
    if (!isAutoBackupDue(meta, _clock())) return meta;

    _autoRunning = true;
    try {
      final result = await uploadBackupToDrive(
        tenantId: tenantId,
        fullTenantData: exportFullTenantData(),
        appSettings: exportAppSettings(),
        isAuto: true,
      );
      return result.metadata;
    } catch (e) {
      final latest = await _metaStore.load(tenantId);
      final errMsg =
          e is BackupException ? e.message : 'Automatic backup failed.';
      final updated = latest.copyWith(lastAutoBackupError: errMsg);
      await _metaStore.save(tenantId, updated);
      return updated;
    } finally {
      _autoRunning = false;
    }
  }

  /// Lists ONLY real existing backup files inside the connected account's
  /// `DairyBook Backups` folder.
  Future<List<DriveBackupFile>> listDriveBackups(String tenantId) async {
    var meta = await _metaStore.load(tenantId);
    if (!meta.isDriveConnected) {
      throw const BackupException(
        BackupErrorCode.notConnected,
        'Connect your Google Drive account first.',
      );
    }
    final token = await _auth.getAccessToken(interactive: true);
    final folderId = (meta.driveFolderId != null &&
            meta.driveFolderId!.isNotEmpty)
        ? meta.driveFolderId!
        : await _drive.findOrCreateFolder(
            accessToken: token,
            folderName: BackupConfig.driveFolderName,
          );
    if (meta.driveFolderId != folderId) {
      meta = meta.copyWith(driveFolderId: folderId);
      await _metaStore.save(tenantId, meta);
    }
    return _drive.listBackupFiles(accessToken: token, folderId: folderId);
  }

  Future<Uint8List> downloadDriveBackupBytes({
    required String tenantId,
    required String fileId,
  }) async {
    final token = await _auth.getAccessToken(interactive: true);
    return _drive.downloadFileBytes(accessToken: token, fileId: fileId);
  }

  /// Validates a backup payload strictly, creates a safety backup of current
  /// data, applies the restore transactionally, and rolls back on failure.
  Future<({DecodedBackupPackage package, BackupMetadata metadata})>
      restoreFromBytes({
    required String tenantId,
    required Uint8List backupBytes,
    required String filename,
    required BackupSource source,
    required Map<String, dynamic> Function() exportCurrentTenantData,
    required Map<String, dynamic> Function() exportCurrentAppSettings,
    required bool Function(DecodedBackupPackage package) applyRestore,
    required void Function(Map<String, dynamic> safetyAppData) rollbackRestore,
  }) async {
    final now = _clock();
    // 1. Validate format, schemaVersion, required sections, and records FIRST.
    final decoded = BackupCodec.validateAndDecodeBytes(
      backupBytes,
      targetTenantId: tenantId,
    );

    // 2. Create a safety backup of the current live data before replacing.
    final safetyData = exportCurrentTenantData();
    final safetySettings = exportCurrentAppSettings();
    final safetyBytes = BackupCodec.encodeFullBackupBytes(
      createdAt: now,
      fullTenantData: safetyData,
      appSettings: safetySettings,
    );
    _safetyBackups[tenantId] = safetyBytes;
    final safetyName = BackupCodec.buildSafetyFilename(now);
    try {
      await _files.writeAndVerify(
        bytes: safetyBytes,
        filename: safetyName,
        createdAt: now,
      );
    } catch (_) {
      // In-memory safety backup above still guarantees rollback even if temp
      // disk write is unavailable (e.g., restricted browser sandbox / tests).
    }

    var meta = await _metaStore.load(tenantId);
    meta = await _appendHistory(
      tenantId,
      meta,
      BackupHistoryEntry(
        id: 'sf_${now.microsecondsSinceEpoch}',
        source: BackupSource.safety,
        action: BackupAction.create,
        filename: safetyName,
        sizeBytes: safetyBytes.length,
        timestamp: now,
        success: true,
      ),
    );

    // 3. Apply transactional restore and roll back immediately if anything fails.
    try {
      final ok = applyRestore(decoded);
      if (!ok) {
        rollbackRestore(safetyData);
        throw const BackupException(
          BackupErrorCode.restoreFailure,
          'Restore failed. Previous data was preserved safely.',
        );
      }
      meta = await _appendHistory(
        tenantId,
        meta,
        BackupHistoryEntry(
          id: 'rs_${now.microsecondsSinceEpoch}',
          source: source,
          action: BackupAction.restore,
          filename: filename,
          sizeBytes: backupBytes.length,
          timestamp: now,
          success: true,
          accountEmail: source == BackupSource.drive ? meta.connectedEmail : null,
        ),
      );
      return (package: decoded, metadata: meta);
    } on BackupException {
      rollbackRestore(safetyData);
      await _appendHistory(
        tenantId,
        meta,
        BackupHistoryEntry(
          id: 'rf_${now.microsecondsSinceEpoch}',
          source: source,
          action: BackupAction.failed,
          filename: filename,
          sizeBytes: backupBytes.length,
          timestamp: now,
          success: false,
          errorMessage: 'Restore failed; data rolled back safely.',
        ),
      );
      rethrow;
    } catch (_) {
      rollbackRestore(safetyData);
      await _appendHistory(
        tenantId,
        meta,
        BackupHistoryEntry(
          id: 'rf_${now.microsecondsSinceEpoch}',
          source: source,
          action: BackupAction.failed,
          filename: filename,
          sizeBytes: backupBytes.length,
          timestamp: now,
          success: false,
          errorMessage: 'Restore failed; data rolled back safely.',
        ),
      );
      throw const BackupException(
        BackupErrorCode.restoreFailure,
        'Restore failed. Previous data was restored from safety backup.',
      );
    }
  }
}

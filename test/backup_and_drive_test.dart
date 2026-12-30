import 'dart:convert';
import 'dart:typed_data';

import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/backup_models.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/backup_restore_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/backup_codec.dart';
import 'package:dairy_feed_saas/services/backup_manager.dart';
import 'package:dairy_feed_saas/services/google_drive_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _TestPrefs implements PreferencesService {
  _TestPrefs(this._session);
  UserSession _session;
  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  AppLanguage _lang = AppLanguage.english;

  @override
  Future<AppLanguage> loadLanguage() async => _lang;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<ThemeMode> loadThemeMode() async => _theme;
  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;
  @override
  Future<String> loadAdminName() async => '';
  @override
  Future<bool> loadAppLockEnabled() async => false;
  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;
  @override
  Future<void> saveAdminName(String name) async {}
  @override
  Future<void> saveAppLockEnabled(bool enabled) async {}
}

class _FakeAuthProvider implements GoogleDriveAuthProvider {
  String nextEmail = 'owner1@gmail.com';
  GoogleDriveAuthAccount? _account;
  bool cancelNextSignIn = false;
  bool failNetwork = false;
  int connectCalls = 0;
  int disconnectCalls = 0;

  @override
  GoogleDriveAuthAccount? get currentAccount => _account;

  @override
  Future<GoogleDriveAuthAccount> connect({
    bool forceAccountPicker = false,
  }) async {
    connectCalls++;
    if (cancelNextSignIn) {
      throw const BackupException(
        BackupErrorCode.signInCancelled,
        'Google sign-in was cancelled.',
      );
    }
    if (failNetwork) {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable.',
      );
    }
    _account = GoogleDriveAuthAccount(email: nextEmail, displayName: 'Owner');
    return _account!;
  }

  @override
  Future<String> getAccessToken({required bool interactive}) async {
    if (_account == null) {
      throw const BackupException(
        BackupErrorCode.notConnected,
        'Not connected.',
      );
    }
    return 'fake_token_${_account!.email}';
  }

  @override
  Future<void> disconnect() async {
    disconnectCalls++;
    _account = null;
  }
}

class _FakeDriveClient implements GoogleDriveApiClient {
  _FakeDriveClient(this._auth, this._clock);

  final _FakeAuthProvider _auth;
  final DateTime Function() _clock;

  // Account email -> folder name -> folderId
  final Map<String, Map<String, String>> foldersByAccount = {};
  // folderId -> fileId -> (meta, bytes)
  final Map<String, Map<String, ({DriveBackupFile file, Uint8List bytes})>>
      filesByFolder = {};

  int _seq = 0;
  bool failNetwork = false;
  bool failTimeout = false;
  bool failDisabledApi = false;
  int uploadCalls = 0;
  int updateCalls = 0;
  int folderCreateCalls = 0;

  String get _accEmail => _auth.currentAccount?.email ?? 'unknown';

  void _checkErrors({bool isUpload = false}) {
    if (failDisabledApi) {
      throw const BackupException(
        BackupErrorCode.driveApiDisabled,
        'Google Drive API is disabled.',
      );
    }
    if (failNetwork) {
      throw const BackupException(
        BackupErrorCode.networkUnavailable,
        'Network unavailable.',
      );
    }
    if (failTimeout) {
      throw BackupException(
        isUpload
            ? BackupErrorCode.uploadTimeout
            : BackupErrorCode.downloadTimeout,
        isUpload ? 'Upload timed out.' : 'Download timed out.',
      );
    }
  }

  @override
  Future<String?> testConnection({required String accessToken}) async {
    _checkErrors();
    return _auth.currentAccount?.email;
  }

  @override
  Future<String> findOrCreateFolder({
    required String accessToken,
    required String folderName,
  }) async {
    _checkErrors(isUpload: true);
    final accFolders = foldersByAccount.putIfAbsent(_accEmail, () => {});
    if (accFolders.containsKey(folderName)) {
      return accFolders[folderName]!;
    }
    folderCreateCalls++;
    final id = 'folder_${++_seq}';
    accFolders[folderName] = id;
    filesByFolder[id] = {};
    return id;
  }

  @override
  Future<List<DriveBackupFile>> listBackupFiles({
    required String accessToken,
    required String folderId,
  }) async {
    _checkErrors();
    final map = filesByFolder[folderId] ?? {};
    final list = map.values.map((v) => v.file).toList()
      ..sort((a, b) => b.modifiedTime.compareTo(a.modifiedTime));
    return list;
  }

  @override
  Future<DriveBackupFile?> findBackupByName({
    required String accessToken,
    required String folderId,
    required String filename,
  }) async {
    _checkErrors();
    final map = filesByFolder[folderId] ?? {};
    for (final v in map.values) {
      if (v.file.name == filename) return v.file;
    }
    return null;
  }

  @override
  Future<DriveBackupFile> uploadOrUpdateJson({
    required String accessToken,
    required String folderId,
    required String filename,
    required Uint8List bytes,
    String? existingFileId,
  }) async {
    _checkErrors(isUpload: true);
    uploadCalls++;
    final map = filesByFolder.putIfAbsent(folderId, () => {});
    final id = existingFileId ?? 'file_${++_seq}';
    if (existingFileId != null) {
      updateCalls++;
    }
    final file = DriveBackupFile(
      id: id,
      name: filename,
      modifiedTime: _clock(),
      sizeBytes: bytes.length,
    );
    map[id] = (file: file, bytes: Uint8List.fromList(bytes));
    return file;
  }

  @override
  Future<Uint8List> downloadFileBytes({
    required String accessToken,
    required String fileId,
  }) async {
    _checkErrors();
    for (final folder in filesByFolder.values) {
      if (folder.containsKey(fileId)) {
        return folder[fileId]!.bytes;
      }
    }
    throw const BackupException(
      BackupErrorCode.fileNotFound,
      'File not found.',
    );
  }
}

class _FakeFileStore implements LocalBackupFileStore {
  final Map<String, LocalBackupFileResult> saved = {};
  PickedBackupFile? nextPicked;
  int shareCalls = 0;

  @override
  Future<LocalBackupFileResult> writeAndVerify({
    required Uint8List bytes,
    required String filename,
    required DateTime createdAt,
  }) async {
    if (bytes.isEmpty) {
      throw const BackupException(
        BackupErrorCode.localStorageError,
        'Empty file.',
      );
    }
    final res = LocalBackupFileResult(
      filename: filename,
      bytes: Uint8List.fromList(bytes),
      sizeBytes: bytes.length,
      createdAt: createdAt,
      path: '/tmp/$filename',
    );
    saved[filename] = res;
    return res;
  }

  @override
  Future<bool> share({
    required LocalBackupFileResult file,
    required String title,
  }) async {
    shareCalls++;
    return true;
  }

  @override
  Future<PickedBackupFile?> pickJsonFile() async => nextPicked;
}

Future<
    ({
      InMemoryDairyRepository repo,
      AppState appState,
      _FakeAuthProvider auth,
      _FakeDriveClient drive,
      _FakeFileStore files,
      BackupManager manager,
      DairyTenant tenant,
      ManagerProfile mgr,
      void Function(DateTime) setClock,
    })> _setupEnv() async {
  var clock = DateTime(2026, 1, 1, 10, 30);
  DateTime readClock() => clock;

  final repo = InMemoryDairyRepository(clockProvider: readClock);
  final tenant = repo.createTenant(
    name: 'Ambamata Dairy',
    marathiName: 'अंबामाता डेअरी',
    location: 'संगमनेर',
    phone: '9876543210',
    initialManagerName: 'सागर पवार',
    initialManagerPhone: '9876543210',
    initialManagerEmail: 'sagar@ambamata.in',
    initialManagerPassword: 'SuperSecretPassword!123',
  );
  repo.updateTenantSettings(
    tenantId: tenant.id,
    ownerOrManagerName: 'सागर पवार',
    contactNo: '9876543210',
    musterFrequency: MusterFrequency.days15,
    whatsappWebhookUrl: 'https://secret.example/wa-token',
    smsWebhookUrl: 'https://secret.example/sms-token',
  );
  final mgr = repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
  final farmer = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Ramesh Kale',
    marathiName: 'रमेश काळे / हिंदी नाम',
    cattleGroupCode: 'M-1',
    phone: '9800000001',
  );
  final feed = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.pellets,
    nameEn: 'Gold Feed',
    nameMr: 'गोल्ड पशुखाद्य',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 1500,
    initialStock: 20,
    lowStockThreshold: 5,
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmer.id,
    feedItemId: feed.id,
    quantity: 2,
    issuedDate: clock,
  );
  repo.recordPayment(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmer.id,
    amount: 1000,
    paymentDate: clock,
    mode: PaymentMode.cash,
  );

  final auth = _FakeAuthProvider();
  final drive = _FakeDriveClient(auth, readClock);
  final files = _FakeFileStore();
  final manager = BackupManager(
    authProvider: auth,
    driveApi: drive,
    fileStore: files,
    metadataStore: InMemoryBackupMetadataStore(),
    clockProvider: readClock,
  );

  final appState = AppState(
    repository: repo,
    preferences: _TestPrefs(
      UserSession(
        isAuthenticated: true,
        loginRole: UserRole.manager,
        role: UserRole.manager,
        activeTenantId: tenant.id,
        activeManagerId: mgr.id,
      ),
    ),
    authService: InMemoryAuthService(),
    backupManager: manager,
    clockProvider: readClock,
  );
  await appState.loadPreferences();

  return (
    repo: repo,
    appState: appState,
    auth: auth,
    drive: drive,
    files: files,
    manager: manager,
    tenant: tenant,
    mgr: mgr,
    setClock: (DateTime dt) => clock = dt,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  group('Local & Google Drive Backup/Restore System', () {
    test('local backup creates UTF-8 JSON with required envelope, Marathi/Hindi names, and zero secrets', () async {
      final env = await _setupEnv();
      final file = await env.appState.createLocalBackup();

      expect(file.filename, 'dairybook-Backup-20260101-1030.json');
      expect(file.sizeBytes, greaterThan(0));
      expect(env.files.saved.containsKey(file.filename), isTrue);

      final jsonText = utf8.decode(file.bytes, allowMalformed: false);
      expect(jsonText, contains('रमेश काळे / हिंदी नाम'));
      expect(jsonText, contains('अंबामाता डेअरी'));
      expect(jsonText, contains('गोल्ड पशुखाद्य'));
      expect(jsonText, isNot(contains('SuperSecretPassword!123')));
      expect(jsonText, isNot(contains('wa-token')));
      expect(jsonText, isNot(contains('sms-token')));

      final root = jsonDecode(jsonText) as Map<String, dynamic>;
      expect(root['format'], 'dairybook_backup');
      expect(root['schemaVersion'], 1);
      expect(DateTime.tryParse(root['createdAt'] as String), isNotNull);
      expect(root['appData'], isA<Map<String, dynamic>>());

      final shared = await env.appState.shareLocalBackup();
      expect(shared.shared, isTrue);
      expect(env.files.shareCalls, 1);
    });

    test('validation rejects malformed JSON, wrong format, and unsupported schema without touching live data', () async {
      final env = await _setupEnv();
      final originalCount = env.repo.snapshot.farmers.length;

      await expectLater(
        () => env.appState.restoreBackupFromBytes(
          bytes: Uint8List.fromList(utf8.encode('{bad json')),
          filename: 'bad.json',
          source: BackupSource.local,
        ),
        throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupErrorCode.invalidJson)),
      );

      await expectLater(
        () => env.appState.restoreBackupFromBytes(
          bytes: Uint8List.fromList(utf8.encode(jsonEncode({'format': 'other_app', 'schemaVersion': 1}))),
          filename: 'wrong.json',
          source: BackupSource.local,
        ),
        throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupErrorCode.invalidJson)),
      );

      await expectLater(
        () => env.appState.restoreBackupFromBytes(
          bytes: Uint8List.fromList(utf8.encode(jsonEncode({'format': 'dairybook_backup', 'schemaVersion': 99, 'createdAt': '2026-01-01T00:00:00Z', 'appData': {}}))),
          filename: 'future.json',
          source: BackupSource.local,
        ),
        throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupErrorCode.unsupportedSchema)),
      );

      expect(env.repo.snapshot.farmers.length, originalCount);
      expect(env.repo.snapshot.payments.length, 1);
    });

    test('Drive connect, test connection, single folder reuse, same-day update, and 2-day auto backup schedule', () async {
      final env = await _setupEnv();

      // Connect & test connection
      await env.appState.connectGoogleDrive();
      expect(env.appState.backupMetadata.connectedEmail, 'owner1@gmail.com');
      final testEmail = await env.appState.testGoogleDriveConnection();
      expect(testEmail, 'owner1@gmail.com');
      expect(env.appState.backupMetadata.lastConnectionTestOk, isTrue);
      expect(env.drive.folderCreateCalls, 1);

      // Day 1 (01 Jan) upload -> creates file
      final up1 = await env.appState.backupNowToDrive();
      expect(up1.file.name, 'dairybook-Backup-20260101.json');
      expect(up1.updatedExisting, isFalse);

      // Same day (01 Jan) upload -> updates existing file, NO duplicate file or folder
      env.setClock(DateTime(2026, 1, 1, 18, 0));
      final up2 = await env.appState.backupNowToDrive();
      expect(up2.file.id, up1.file.id);
      expect(up2.updatedExisting, isTrue);
      expect(env.drive.folderCreateCalls, 1);
      expect(env.drive.updateCalls, 1);

      // Enable automatic backup every 2 days
      await env.appState.setAutoBackupEnabled(true);

      // 02 Jan -> NOT due yet
      env.setClock(DateTime(2026, 1, 2, 9, 0));
      await env.appState.runAutoBackupIfDue();
      expect(env.drive.uploadCalls, 2);

      // 03 Jan -> DUE! Creates NEW dated file without overwriting 01 Jan
      env.setClock(DateTime(2026, 1, 3, 9, 0));
      await env.appState.runAutoBackupIfDue();
      expect(env.drive.uploadCalls, 3);
      var list = await env.appState.listDriveBackups();
      expect(list.map((f) => f.name).toSet(), {
        'dairybook-Backup-20260101.json',
        'dairybook-Backup-20260103.json',
      });

      // Miss 05 Jan, open on 06 Jan -> catches up immediately!
      env.setClock(DateTime(2026, 1, 6, 9, 0));
      await env.appState.runAutoBackupIfDue();
      list = await env.appState.listDriveBackups();
      expect(list.length, 3);
      expect(list.first.name, 'dairybook-Backup-20260106.json');
    });

    test('network errors, upload timeouts, and cancelled sign-in leave app usable and never fake success', () async {
      final env = await _setupEnv();

      env.auth.cancelNextSignIn = true;
      await expectLater(
        env.appState.connectGoogleDrive,
        throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupErrorCode.signInCancelled)),
      );
      expect(env.appState.backupMetadata.isDriveConnected, isFalse);

      env.auth.cancelNextSignIn = false;
      await env.appState.connectGoogleDrive();

      env.drive.failDisabledApi = true;
      await expectLater(
        env.appState.testGoogleDriveConnection,
        throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupErrorCode.driveApiDisabled)),
      );
      env.drive.failDisabledApi = false;

      env.drive.failTimeout = true;
      await expectLater(
        env.appState.backupNowToDrive,
        throwsA(isA<BackupException>().having((e) => e.code, 'code', BackupErrorCode.uploadTimeout)),
      );
      expect(env.appState.backupMetadata.lastDriveBackupAt, isNull);

      env.drive.failTimeout = false;
      env.drive.failNetwork = true;
      await env.appState.setAutoBackupEnabled(true);
      await env.appState.runAutoBackupIfDue();
      expect(env.appState.backupMetadata.lastAutoBackupError, isNotNull);
    });

    test('account switching isolates backups, disconnect/reconnect clears cache, and restore recalculates dashboard & preserves passwords', () async {
      final env = await _setupEnv();
      await env.appState.connectGoogleDrive();
      await env.appState.backupNowToDrive(); // owner1 has 20260101 backup (feed 3000, pay 1000 -> pending 2000)

      // Add extra farmer and feed AFTER backup so we verify restore rolls back accurately
      env.repo.addFarmer(
        tenantId: env.tenant.id,
        name: 'Extra Temporary',
        marathiName: 'तात्पुरता सभासद',
        cattleGroupCode: 'M-9',
        phone: '9800000099',
      );
      expect(env.appState.tenantFarmers.length, 2);

      // Switch to owner2 -> old folder ID cleared, owner2 list is EMPTY (never mixed!)
      env.auth.nextEmail = 'owner2@gmail.com';
      final sw = await env.appState.switchGoogleDriveAccount();
      expect(sw.accountChanged, isTrue);
      expect(env.appState.backupMetadata.connectedEmail, 'owner2@gmail.com');
      expect(env.appState.backupMetadata.driveFolderId, isNull);
      expect(await env.appState.listDriveBackups(), isEmpty);

      // Disconnect & reconnect owner1 -> finds 20260101 backup, restores it cleanly
      await env.appState.disconnectGoogleDrive();
      expect(env.appState.backupMetadata.isDriveConnected, isFalse);

      env.auth.nextEmail = 'owner1@gmail.com';
      await env.appState.connectGoogleDrive();
      final list = await env.appState.listDriveBackups();
      expect(list, hasLength(1));

      await env.appState.restoreBackupFromDrive(list.first);
      // Safety backup created!
      expect(env.manager.lastSafetyBackupBytes(env.tenant.id), isNotNull);
      // Extra farmer removed, zero duplicates, Unicode preserved, password preserved!
      expect(env.appState.tenantFarmers.length, 1);
      expect(env.appState.tenantFarmers.first.marathiName, 'रमेश काळे / हिंदी नाम');
      expect(env.appState.selectedCycleTotals!.totalFeedIssuedAmount, 3000.0);
      expect(env.appState.selectedCycleTotals!.totalPaymentsReceived, 1000.0);
      expect(env.appState.selectedCycleTotals!.totalNetPendingBalance, 2000.0);
      final restoredMgr = env.repo.snapshot.managers.firstWhere((m) => m.id == env.mgr.id);
      expect(restoredMgr.password, 'SuperSecretPassword!123');
      // Filename format check
      expect(BackupCodec.buildDriveFilename(DateTime(2026, 1, 5)), 'dairybook-Backup-20260105.json');
    });

    testWidgets('Backup & Restore full UI flow on 360x800 (connect, test, backup, list, cancel restore, confirm restore)', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final env = await _setupEnv();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: env.appState,
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const BackupRestoreScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Local backup
      await tester.tap(find.byKey(const Key('backup_create_local_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('dairybook-Backup-20260101-1030.json'), findsWidgets);

      // Connect Drive
      await tester.scrollUntilVisible(
        find.byKey(const Key('drive_connect_btn')),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('drive_connect_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drive_connect_btn')));
      await tester.pumpAndSettle();
      expect(find.text('owner1@gmail.com'), findsOneWidget);

      // Test Connection
      await tester.ensureVisible(find.byKey(const Key('drive_test_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drive_test_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('(OK)'), findsOneWidget);

      // Backup Now
      await tester.ensureVisible(find.byKey(const Key('drive_backup_now_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drive_backup_now_btn')));
      await tester.pumpAndSettle();

      // Restore from Drive -> Select date -> Cancel first -> data untouched
      await tester.ensureVisible(find.byKey(const Key('drive_restore_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drive_restore_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Select Backup Date'), findsOneWidget);
      await tester.tap(find.text('Restore').first);
      await tester.pumpAndSettle();
      expect(
        find.text('Restoring this backup will replace the current application data.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();

      // Restore from Drive -> Select date -> Confirm Restore
      await tester.scrollUntilVisible(
        find.byKey(const Key('drive_restore_btn')),
        -120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('drive_restore_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('drive_restore_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Restore').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_restore_btn')));
      await tester.pumpAndSettle();
      expect(env.appState.tenantFarmers.length, 1);
      expect(env.appState.backupMetadata.history.any((h) => h.source == BackupSource.safety), isTrue);
    });
  });
}

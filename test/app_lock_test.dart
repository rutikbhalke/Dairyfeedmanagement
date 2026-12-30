import 'package:dairy_feed_saas/main.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/app_lock_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _MemPrefs implements PreferencesService {
  _MemPrefs(this._session, {bool initialLock = false})
      : _appLock = initialLock;

  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  AppLanguage _lang = AppLanguage.english;
  String _adminName = '';
  bool _appLock;
  UserSession _session;

  @override
  Future<String> loadAdminName() async => _adminName;
  @override
  Future<bool> loadAppLockEnabled() async => _appLock;
  @override
  Future<AppLanguage> loadLanguage() async => _lang;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<ThemeMode> loadThemeMode() async => _theme;
  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;
  @override
  Future<void> saveAdminName(String name) async => _adminName = name;
  @override
  Future<void> saveAppLockEnabled(bool enabled) async => _appLock = enabled;
  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;
}

class _FakeAppLockService implements AppLockService {
  AppLockCapability capability = const AppLockCapability(
    supported: true,
    hasFingerprint: true,
    hasFace: true,
  );
  AppLockResult nextResult = AppLockResult.authenticated;
  int authCalls = 0;
  bool? lastBiometricOnly;

  @override
  Future<AppLockCapability> getCapability() async => capability;

  @override
  Future<AppLockResult> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async {
    authCalls += 1;
    lastBiometricOnly = biometricOnly;
    return nextResult;
  }
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  test('AppLock persists, locks on load and pause, rejects unsupported/cancelled, and allows PIN/biometric unlock', () async {
    final repo = InMemoryDairyRepository(
      clockProvider: () => DateTime(2026, 12, 25),
    );
    final tenant = repo.createTenant(
      name: 'Test Dairy',
      marathiName: 'टेस्ट डेअरी',
      location: 'Pune',
      phone: '9800000000',
      initialManagerName: 'Ajay',
      initialManagerPhone: '9800000001',
    );
    final manager =
        repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
    final prefs = _MemPrefs(
      UserSession(
        isAuthenticated: true,
        loginRole: UserRole.manager,
        role: UserRole.manager,
        activeTenantId: tenant.id,
        activeManagerId: manager.id,
      ),
    );
    final fakeLock = _FakeAppLockService();
    final state = AppState(
      repository: repo,
      preferences: prefs,
      appLockService: fakeLock,
      clockProvider: () => DateTime(2026, 12, 25),
    );
    await state.loadPreferences();
    expect(state.appLockEnabled, isFalse);
    expect(state.isAppLocked, isFalse);

    // Unsupported device cannot enable lock
    fakeLock.capability = AppLockCapability.unsupported;
    expect(await state.setAppLockEnabled(true), AppLockResult.notAvailable);
    expect(state.appLockEnabled, isFalse);

    // Supported device but cancelled stays disabled
    fakeLock.capability = const AppLockCapability(
      supported: true,
      hasFingerprint: true,
      hasFace: true,
    );
    fakeLock.nextResult = AppLockResult.cancelled;
    expect(await state.setAppLockEnabled(true), AppLockResult.cancelled);
    expect(state.appLockEnabled, isFalse);

    // Successful verification enables lock and allows PIN/password (biometricOnly=false)
    fakeLock.nextResult = AppLockResult.authenticated;
    expect(await state.setAppLockEnabled(true), AppLockResult.authenticated);
    expect(state.appLockEnabled, isTrue);
    expect(fakeLock.lastBiometricOnly, isFalse);

    // Fresh app startup with persisted lock starts LOCKED
    final restarted = AppState(
      repository: repo,
      preferences: prefs,
      appLockService: fakeLock,
      clockProvider: () => DateTime(2026, 12, 25),
    );
    await restarted.loadPreferences();
    expect(restarted.appLockEnabled, isTrue);
    expect(restarted.isAppLocked, isTrue);

    // Unlock succeeds and opens app
    expect(await restarted.unlockWithDeviceAuth(), AppLockResult.authenticated);
    expect(restarted.isAppLocked, isFalse);

    // Lock again on pause
    restarted.lockAppNow();
    expect(restarted.isAppLocked, isTrue);

    // Disable requires auth; cancelled keeps it enabled
    fakeLock.nextResult = AppLockResult.cancelled;
    expect(await restarted.setAppLockEnabled(false), AppLockResult.cancelled);
    expect(restarted.appLockEnabled, isTrue);

    fakeLock.nextResult = AppLockResult.authenticated;
    expect(
      await restarted.setAppLockEnabled(false),
      AppLockResult.authenticated,
    );
    expect(restarted.appLockEnabled, isFalse);
    expect(restarted.isAppLocked, isFalse);
  });

  testWidgets('Settings App Lock toggle, Lock App Now, and AppLockScreen work cleanly on 360x800', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = InMemoryDairyRepository(
      clockProvider: () => DateTime(2026, 12, 25),
    );
    final tenant = repo.createTenant(
      name: 'Krishna Dairy',
      marathiName: 'कृष्णा डेअरी',
      location: 'Satara',
      phone: '9800000010',
      initialManagerName: 'Suresh',
      initialManagerPhone: '9800000011',
    );
    final manager =
        repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
    final prefs = _MemPrefs(
      UserSession(
        isAuthenticated: true,
        loginRole: UserRole.manager,
        role: UserRole.manager,
        activeTenantId: tenant.id,
        activeManagerId: manager.id,
      ),
    );
    final fakeLock = _FakeAppLockService();
    final appState = AppState(
      repository: repo,
      preferences: prefs,
      appLockService: fakeLock,
      clockProvider: () => DateTime(2026, 12, 25),
    );
    await appState.loadPreferences();

    await tester.pumpWidget(DairyFeedApp(appState: appState));
    await tester.pumpAndSettle();

    // Open Settings -> scroll to Security & App Lock -> enable switch
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Security & App Lock'),
      250,
      scrollable: find.descendant(
        of: find.byType(ListView).last,
        matching: find.byType(Scrollable),
      ).first,
    );
    expect(find.text('Security & App Lock'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('settings_app_lock_switch')));
    await tester.pumpAndSettle();
    expect(find.text('Fingerprint'), findsOneWidget);
    expect(find.text('Face'), findsOneWidget);
    expect(find.text('PIN / Password'), findsOneWidget);

    await tester.tap(find.byKey(const Key('settings_app_lock_switch')));
    await tester.pumpAndSettle();
    expect(appState.appLockEnabled, isTrue);
    expect(
      find.text('App Lock enabled! Use Fingerprint / Face / PIN to open.'),
      findsOneWidget,
    );

    // Tap Lock App Now -> opens AppLockScreen, auto-prompt fails first to keep screen visible
    fakeLock.nextResult = AppLockResult.cancelled;
    await tester.ensureVisible(find.byKey(const Key('settings_lock_app_now_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('settings_lock_app_now_btn')));
    await tester.pumpAndSettle();
    expect(find.text('DairyBook Locked'), findsOneWidget);
    expect(find.byKey(const Key('app_lock_unlock_btn')), findsOneWidget);
    expect(find.byKey(const Key('app_lock_signout_btn')), findsOneWidget);

    // Now unlock successfully -> returns to manager dashboard
    fakeLock.nextResult = AppLockResult.authenticated;
    await tester.tap(find.byKey(const Key('app_lock_unlock_btn')));
    await tester.pumpAndSettle();
    expect(find.text('DairyBook Locked'), findsNothing);
    expect(find.text('Krishna Dairy'), findsWidgets);

    // Backgrounding keeps app unlocked while still open in background
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(appState.isAppLocked, isFalse);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.text('DairyBook Locked'), findsNothing);
  });
}

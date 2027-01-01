import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/dairy_tenant_detail_screen.dart';
import 'package:dairy_feed_saas/screens/manager_settings_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _MemPrefs implements PreferencesService {
  UserSession _session = const UserSession(
    role: UserRole.manager,
    activeTenantId: '',
  );
  AppLanguage _lang = AppLanguage.english;
  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  String _adminName = '';
  bool _appLock = false;

  @override
  Future<AppLanguage> loadLanguage() async => _lang;
  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;
  @override
  Future<ThemeMode> loadThemeMode() async => _theme;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;
  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;
  @override
  Future<String> loadAdminName() async => _adminName;
  @override
  Future<void> saveAdminName(String name) async => _adminName = name;
  @override
  Future<bool> loadAppLockEnabled() async => _appLock;
  @override
  Future<void> saveAppLockEnabled(bool enabled) async => _appLock = enabled;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
}

({
  InMemoryDairyRepository repo,
  AppState appState,
  DairyTenant primary,
  DairyTenant other,
  ManagerProfile manager,
}) _seed() {
  final now = DateTime(2026, 12, 27);
  final repo = InMemoryDairyRepository(clockProvider: () => now);
  final primary = repo.createTenant(
    name: 'Ambamata Dairy',
    marathiName: 'अंबामाता डेअरी',
    location: 'Sangamner',
    phone: '9800000001',
    initialManagerName: 'Ajay',
    initialManagerPhone: '9800000002',
    initialManagerEmail: 'ajay@dairy.test',
    initialManagerPassword: 'secret123',
  );
  final other = repo.createTenant(
    name: 'Other Dairy',
    marathiName: 'इतर डेअरी',
    location: 'Pune',
    phone: '9800000099',
    initialManagerName: 'Vijay',
    initialManagerPhone: '9800000098',
    initialManagerEmail: 'vijay@dairy.test',
    initialManagerPassword: 'other123',
  );
  final manager =
      repo.snapshot.managers.firstWhere((m) => m.tenantId == primary.id);
  final f1 = repo.addFarmer(
    tenantId: primary.id,
    name: 'Suresh',
    marathiName: 'सुरेश',
    cattleGroupCode: 'M-1',
    phone: '9822000001',
  );
  final feed1 = repo.addFeedItem(
    tenantId: primary.id,
    type: FeedType.pellets,
    nameEn: 'Gold Pellets',
    nameMr: 'गोल्ड पेंड',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 2000,
    initialStock: 20,
    lowStockThreshold: 5,
  );
  final cycle1 = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == primary.id && c.status == MusterStatus.active,
  );
  repo.issueFeed(
    tenantId: primary.id,
    musterCycleId: cycle1.id,
    farmerId: f1.id,
    feedItemId: feed1.id,
    quantity: 2,
    issuedDate: now,
  );
  repo.recordPayment(
    tenantId: primary.id,
    musterCycleId: cycle1.id,
    farmerId: f1.id,
    amount: 1000,
    paymentDate: now,
    mode: PaymentMode.cash,
  );
  repo.recordMusterSettlement(
    tenantId: primary.id,
    musterCycleId: cycle1.id,
    periodLabel: '16–31 Dec 2026',
    startDate: cycle1.startDate,
    endDate: cycle1.endDate,
    cuttingMode: MusterCuttingMode.bagWise,
    paymentMode: PaymentMode.adjustment,
    memberLines: [
      MusterSettlementMemberLine(
        farmerId: f1.id,
        farmerNameEn: f1.name,
        farmerNameMr: f1.marathiName,
        memberCode: f1.cattleGroupCode,
        totalBags: 2,
        totalAmount: 4000,
        cutBags: 1,
        cutAmount: 2000,
        pendingBags: 1,
        pendingAmount: 2000,
      ),
    ],
  );
  repo.addFarmer(
    tenantId: other.id,
    name: 'Other Farmer',
    marathiName: 'इतर सभासद',
    cattleGroupCode: 'O-1',
    phone: '9822000099',
  );

  final appState = AppState(
    repository: repo,
    preferences: _MemPrefs(),
    authService: InMemoryAuthService(),
    clockProvider: () => now,
  );
  return (
    repo: repo,
    appState: appState,
    primary: primary,
    other: other,
    manager: manager,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN');
    await initializeDateFormatting('mr_IN');
  });

  group('Clear All Data (Password + Confirmation)', () {
    test('verifyCurrentLoginPassword validates manager & super admin passwords accurately', () async {
      final s = _seed();
      await s.appState.loadPreferences();
      final loginRes = await s.appState.login(
        role: UserRole.manager,
        email: 'ajay@dairy.test',
        password: 'secret123',
      );
      expect(loginRes.error, isNull);
      expect((await s.appState.verifyCurrentLoginPassword('')).error, LoginError.emptyPassword);
      expect((await s.appState.verifyCurrentLoginPassword('wrong')).error, LoginError.invalidCredentials);
      expect((await s.appState.verifyCurrentLoginPassword('secret123')).error, isNull);

      // Super Admin password check
      await s.appState.logout();
      final adminRes = await s.appState.login(
        role: UserRole.superAdmin,
        email: AppAuthCredentials.adminEmail,
        password: AppAuthCredentials.adminPassword,
      );
      expect(adminRes.error, isNull);
      expect((await s.appState.verifyCurrentLoginPassword('bad')).error, LoginError.invalidCredentials);
      expect((await s.appState.verifyCurrentLoginPassword(AppAuthCredentials.adminPassword)).error, isNull);
    });

    test('clearAllTenantData is blocked for manager and works only for Super Admin', () async {
      final s = _seed();
      await s.appState.loadPreferences();
      await s.appState.login(
        role: UserRole.manager,
        email: 'ajay@dairy.test',
        password: 'secret123',
      );

      // Manager must be blocked even at AppState level.
      await expectLater(
        () => s.appState.clearAllTenantData(s.primary.id),
        throwsStateError,
      );
      expect(s.appState.tenantFarmers, hasLength(1));

      // Super Admin clears only target dairy business data.
      await s.appState.logout();
      await s.appState.login(
        role: UserRole.superAdmin,
        email: AppAuthCredentials.adminEmail,
        password: AppAuthCredentials.adminPassword,
      );
      await s.appState.clearAllTenantData(s.primary.id);

      // Primary business data wiped completely
      expect(s.repo.snapshot.farmers.where((f) => f.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.feedItems.where((f) => f.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.feedIssues.where((i) => i.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.restockEntries.where((r) => r.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.payments.where((p) => p.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.settlementRecords.where((r) => r.tenantId == s.primary.id), isEmpty);
      final primaryCycles = s.repo.snapshot.musterCycles
          .where((c) => c.tenantId == s.primary.id)
          .toList();
      expect(primaryCycles, hasLength(1));
      expect(primaryCycles.first.status, MusterStatus.active);

      // Tenant profile, manager login & OTHER tenant stay 100% intact
      expect(s.repo.snapshot.tenants.any((t) => t.id == s.primary.id), isTrue);
      expect(s.appState.session.isAuthenticated, isTrue);
      expect(s.repo.snapshot.managers.where((m) => m.tenantId == s.primary.id), hasLength(1));
      expect(s.repo.snapshot.farmers.where((f) => f.tenantId == s.other.id), hasLength(1));
    });

    testWidgets('Dairy Manager Settings does NOT expose Clear All Data', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final s = _seed();
      await s.appState.loadPreferences();
      await s.appState.login(
        role: UserRole.manager,
        email: 'ajay@dairy.test',
        password: 'secret123',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: s.appState,
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const ManagerSettingsScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll all the way down in Manager Settings to confirm removal
      await tester.drag(find.byType(Scrollable).first, const Offset(0, -3000));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('settings_clear_all_data_btn')), findsNothing);
      expect(find.text('Clear All Data'), findsNothing);
      expect(find.text('सर्व डेटा साफ करा'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Super Admin Dairy Detail Clear All Data enforces password + confirmation (EN & MR)', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final s = _seed();
      await s.appState.loadPreferences();
      await s.appState.login(
        role: UserRole.superAdmin,
        email: AppAuthCredentials.adminEmail,
        password: AppAuthCredentials.adminPassword,
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: s.appState,
          child: Consumer<AppState>(
            builder: (_, state, _) => MaterialApp(
              theme: AppTheme.lightTheme(state.themePreset),
              home: DairyTenantDetailScreen(
                tenantId: s.primary.id,
                onOpenedTenantAsManager: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll to Clear All Data inside Super Admin Dairy Detail
      await tester.scrollUntilVisible(
        find.byKey(const Key('admin_clear_all_data_btn')),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('admin_clear_all_data_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('admin_clear_all_data_btn')));
      await tester.pumpAndSettle();

      // 1) Empty password blocked
      await tester.tap(find.byKey(const Key('clear_data_verify_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('clear_data_password_error')), findsOneWidget);
      expect(s.repo.snapshot.farmers.where((f) => f.tenantId == s.primary.id), hasLength(1));

      // 2) Wrong password blocked
      await tester.enterText(find.byKey(const Key('clear_data_password_field')), 'wrongpass');
      await tester.tap(find.byKey(const Key('clear_data_verify_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Incorrect password'), findsOneWidget);
      expect(s.repo.snapshot.farmers.where((f) => f.tenantId == s.primary.id), hasLength(1));

      // 3) Correct Super Admin password opens Step 2 Confirmation -> Cancel keeps all data
      await tester.enterText(
        find.byKey(const Key('clear_data_password_field')),
        AppAuthCredentials.adminPassword,
      );
      await tester.tap(find.byKey(const Key('clear_data_verify_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Delete All Data?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('clear_data_cancel_confirm_btn')));
      await tester.pumpAndSettle();
      expect(s.repo.snapshot.farmers.where((f) => f.tenantId == s.primary.id), hasLength(1));
      expect(s.repo.snapshot.feedItems.where((f) => f.tenantId == s.primary.id), hasLength(1));

      // 4) Switch to Marathi on 320x640, verify password + confirm Delete All Data clears ONLY target dairy
      await s.appState.toggleLanguage();
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('admin_clear_all_data_btn')));
      await tester.pumpAndSettle();
      expect(find.text('सर्व डेटा साफ करा'), findsOneWidget);
      await tester.tap(find.byKey(const Key('admin_clear_all_data_btn')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('clear_data_password_field')),
        AppAuthCredentials.adminPassword,
      );
      await tester.tap(find.byKey(const Key('clear_data_verify_btn')));
      await tester.pumpAndSettle();
      expect(find.text('सर्व डेटा डिलीट करायचा का?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('clear_data_confirm_delete_btn')));
      await tester.pumpAndSettle();

      expect(s.repo.snapshot.farmers.where((f) => f.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.feedItems.where((f) => f.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.settlementRecords.where((r) => r.tenantId == s.primary.id), isEmpty);
      expect(s.repo.snapshot.farmers.where((f) => f.tenantId == s.other.id), hasLength(1));
      expect(s.appState.session.isAuthenticated, isTrue);
      expect(tester.takeException(), isNull);
    });
  });
}

import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/muster_billing_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:dairy_feed_saas/widgets/dashboard_detail_dialogs.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _TestPrefs implements PreferencesService {
  _TestPrefs(this._session);
  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  AppLanguage _lang = AppLanguage.english;
  String _adminName = '';
  bool _appLock = false;
  UserSession _session;

  @override
  Future<AppLanguage> loadLanguage() async => _lang;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<ThemeMode> loadThemeMode() async => _theme;
  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;
  @override
  Future<String> loadAdminName() async => _adminName;
  @override
  Future<bool> loadAppLockEnabled() async => _appLock;
  @override
  Future<void> saveLanguage(AppLanguage lang) async => _lang = lang;
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;
  @override
  Future<void> saveAdminName(String name) async => _adminName = name;
  @override
  Future<void> saveAppLockEnabled(bool enabled) async => _appLock = enabled;
}

({
  InMemoryDairyRepository repo,
  DairyTenant tenant,
  ManagerProfile manager,
  FarmerAccount farmer,
  FeedItem feed,
  MusterCycle cycle,
}) _seedBase(DateTime today) {
  final repo = InMemoryDairyRepository(clockProvider: () => today);
  final tenant = repo.createTenant(
    name: 'Muster Audit Dairy',
    marathiName: 'मस्टर ऑडिट डेअरी',
    location: 'Sangamner',
    phone: '9876543210',
    initialManagerName: 'Rutik',
    initialManagerPhone: '9876543210',
    initialManagerEmail: 'rutik@test.com',
    initialManagerPassword: 'Password@123',
  );
  final manager =
      repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
  final farmer = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Ram Shinde',
    marathiName: 'राम शिंदे',
    cattleGroupCode: 'M-1',
    phone: '9800000001',
  );
  final feed = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.pellets,
    nameEn: 'Hira Gold',
    nameMr: 'हिरा गोल्ड',
    unit: FeedUnit.bag50Kg,
    unitPrice: 2000,
    initialStock: 100,
    lowStockThreshold: 10,
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );
  return (
    repo: repo,
    tenant: tenant,
    manager: manager,
    farmer: farmer,
    feed: feed,
    cycle: cycle,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  test('FIFO settlement covers BOTH in-range AND cycle-linked issues outside dates', () {
    final today = DateTime(2026, 12, 30);
    final s = _seedBase(today);

    // Issue A inside active cycle dates (Dec 18), Issue B tagged to same cycleId on Dec 14
    final issueA = s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.farmer.id,
      feedItemId: s.feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 18, 9, 0),
    );
    s.repo.restockFeed(
      tenantId: s.tenant.id,
      feedItemId: s.feed.id,
      quantityToAdd: 5,
      newUnitPrice: 2200,
    );
    final issueB = s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.farmer.id,
      feedItemId: s.feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 14, 9, 0),
    );

    // Cut both (2 bags, ₹4,000) without explicit selectedIssueCuts
    s.repo.recordMusterSettlement(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      periodLabel: '16–31 Dec 2026',
      startDate: DateTime(2026, 12, 16),
      endDate: DateTime(2026, 12, 31),
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: [
        MusterSettlementMemberLine(
          farmerId: s.farmer.id,
          farmerNameEn: s.farmer.name,
          farmerNameMr: s.farmer.marathiName,
          memberCode: s.farmer.cattleGroupCode,
          totalBags: 2,
          totalAmount: issueA.totalCost + issueB.totalCost,
          cutBags: 2,
          cutAmount: issueA.totalCost + issueB.totalCost,
          pendingBags: 0,
          pendingAmount: 0,
        ),
      ],
    );

    final afterA =
        s.repo.snapshot.feedIssues.firstWhere((i) => i.id == issueA.id);
    final afterB =
        s.repo.snapshot.feedIssues.firstWhere((i) => i.id == issueB.id);
    expect(afterA.isFullySettled, isTrue);
    expect(afterB.isFullySettled, isTrue);
  });

  test('Sequential partial settlements across different rates preserve exact prices with zero double-count', () {
    final today = DateTime(2026, 12, 30);
    final s = _seedBase(today);

    // 2 bags @ ₹2,000 (Dec 5)
    final i1 = s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.farmer.id,
      feedItemId: s.feed.id,
      quantity: 2,
      issuedDate: DateTime(2026, 12, 5, 9, 0),
    );
    // Deplete old lot completely so next bag uses ₹2,500 rate
    s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.farmer.id,
      feedItemId: s.feed.id,
      quantity: 98,
      issuedDate: DateTime(2026, 12, 6, 9, 0),
    );
    s.repo.restockFeed(
      tenantId: s.tenant.id,
      feedItemId: s.feed.id,
      quantityToAdd: 10,
      newUnitPrice: 2500,
    );
    final i2 = s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.farmer.id,
      feedItemId: s.feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 10, 9, 0),
    );
    expect(i1.totalCost, 4000);
    expect(i2.totalCost, 2500);

    // Settlement 1: cut 1 bag from Dec 5 (₹2,000)
    s.repo.recordMusterSettlement(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      periodLabel: '1–15 Dec 2026',
      startDate: DateTime(2026, 12, 1),
      endDate: DateTime(2026, 12, 15),
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: [
        MusterSettlementMemberLine(
          farmerId: s.farmer.id,
          farmerNameEn: s.farmer.name,
          farmerNameMr: s.farmer.marathiName,
          memberCode: s.farmer.cattleGroupCode,
          totalBags: 3,
          totalAmount: 6500,
          cutBags: 1,
          cutAmount: 2000,
          pendingBags: 2,
          pendingAmount: 4500,
          selectedIssueCuts: {i1.id: 1},
        ),
      ],
    );

    // Settlement 2: cut 1 bag from Dec 10 (₹2,500), leaving 1 bag from Dec 5 (₹2,000) pending
    s.repo.recordMusterSettlement(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      periodLabel: '16–31 Dec 2026',
      startDate: DateTime(2026, 12, 16),
      endDate: DateTime(2026, 12, 31),
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: [
        MusterSettlementMemberLine(
          farmerId: s.farmer.id,
          farmerNameEn: s.farmer.name,
          farmerNameMr: s.farmer.marathiName,
          memberCode: s.farmer.cattleGroupCode,
          totalBags: 2,
          totalAmount: 4500,
          cutBags: 1,
          cutAmount: 2500,
          pendingBags: 1,
          pendingAmount: 2000,
          selectedIssueCuts: {i2.id: 1},
        ),
      ],
    );

    final after1 = s.repo.snapshot.feedIssues.firstWhere((i) => i.id == i1.id);
    final after2 = s.repo.snapshot.feedIssues.firstWhere((i) => i.id == i2.id);
    expect(after1.settledQty, closeTo(1.0, 1e-6));
    expect(after1.remainingUnsettledQty, closeTo(1.0, 1e-6));
    expect(after1.remainingUnsettledAmount, closeTo(2000.0, 1e-2));
    expect(after2.isFullySettled, isTrue);

    final breakdown = buildDashboardPaymentBreakdown(
      periodPayments: s.repo.snapshot.payments,
      settlementRecords: s.repo.snapshot.settlementRecords,
      allTenantIssues: s.repo.snapshot.feedIssues,
      isMr: false,
    );
    expect(breakdown.totalBags, closeTo(2.0, 1e-6));
    expect(breakdown.totalAmount, closeTo(4500.0, 1e-2));
  });

  testWidgets('Money-wise cutting handles decimal total without rounding past available amount on 360x800',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30);
    final s = _seedBase(today);
    // Switch tenant to Money-wise cutting mode
    s.repo.updateTenantSettings(
      tenantId: s.tenant.id,
      ownerOrManagerName: 'Rutik',
      contactNo: '9876543210',
      musterFrequency: MusterFrequency.days15,
      cuttingMode: MusterCuttingMode.moneyWise,
    );
    // Custom fractional price issue: 1 unit = ₹1,234.56
    final fractionalFeed = s.repo.addFeedItem(
      tenantId: s.tenant.id,
      type: FeedType.mineralMixture,
      nameEn: 'Mix Special',
      nameMr: 'मिक्स स्पेशल',
      unit: FeedUnit.bag25Kg,
      unitPrice: 1234.56,
      initialStock: 10,
      lowStockThreshold: 2,
    );
    s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.farmer.id,
      feedItemId: fractionalFeed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 20, 10, 0),
    );

    final appState = AppState(
      repository: s.repo,
      preferences: _TestPrefs(
        UserSession(
          isAuthenticated: true,
          loginRole: UserRole.manager,
          role: UserRole.manager,
          activeTenantId: s.tenant.id,
          activeManagerId: s.manager.id,
        ),
      ),
      authService: InMemoryAuthService(),
      clockProvider: () => today,
    );
    await appState.loadPreferences();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appState,
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Scaffold(body: MusterBillingScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Must display exact '1234.56' — NOT rounded up to '1234.6'!
    final inputField = find.byKey(Key('muster_cut_input_${s.farmer.id}'));
    final ctrl = tester.widget<TextField>(inputField).controller!;
    expect(ctrl.text, '1234.56');

    // Trying to enter 9999 clamps back strictly to '1234.56'
    await tester.enterText(inputField, '9999');
    await tester.pumpAndSettle();
    expect(ctrl.text, '1234.56');

    // Preview & Save -> Confirm tick -> Save succeeds without ArgumentError!
    await tester.tap(find.byKey(const Key('muster_preview_save_btn')));
    await tester.pumpAndSettle();
    final confirmCheck = find.byKey(const Key('settlement_confirm_checkbox'));
    await tester.ensureVisible(confirmCheck);
    await tester.tap(confirmCheck);
    await tester.pumpAndSettle();
    final confirmSave = find.byKey(const Key('settlement_save_confirm_btn'));
    await tester.tap(confirmSave);
    await tester.pumpAndSettle();

    final savedRecs = s.repo.snapshot.settlementRecords;
    expect(savedRecs.length, 1);
    expect(savedRecs.first.totalCutAmount, closeTo(1234.56, 1e-2));
    expect(savedRecs.first.memberLines.first.selectedIssueCuts, isNotEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Bag-wise clamping, Cut All, Clear, and zero-cut guard work cleanly on 360x800',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30);
    final s = _seedBase(today);
    s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.farmer.id,
      feedItemId: s.feed.id,
      quantity: 3,
      issuedDate: DateTime(2026, 12, 20, 10, 0),
    );

    final appState = AppState(
      repository: s.repo,
      preferences: _TestPrefs(
        UserSession(
          isAuthenticated: true,
          loginRole: UserRole.manager,
          role: UserRole.manager,
          activeTenantId: s.tenant.id,
          activeManagerId: s.manager.id,
        ),
      ),
      authService: InMemoryAuthService(),
      clockProvider: () => today,
    );
    await appState.loadPreferences();

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appState,
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Scaffold(body: MusterBillingScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final inputField = find.byKey(Key('muster_cut_input_${s.farmer.id}'));
    final ctrl = tester.widget<TextField>(inputField).controller!;
    expect(ctrl.text, '3');

    // Clamp > max bags
    await tester.enterText(inputField, '50');
    await tester.pumpAndSettle();
    expect(ctrl.text, '3');

    // Clear -> 0 disables Preview & Save
    await tester.tap(find.byKey(const Key('muster_clear_all_btn')));
    await tester.pumpAndSettle();
    expect(ctrl.text, '0');
    final btn = tester.widget<FilledButton>(
      find.byKey(const Key('muster_preview_save_btn')),
    );
    expect(btn.onPressed, isNull);

    // Cut All -> back to 3 and button enabled
    await tester.tap(find.byKey(const Key('muster_cut_all_btn')));
    await tester.pumpAndSettle();
    expect(ctrl.text, '3');
    final btnAfter = tester.widget<FilledButton>(
      find.byKey(const Key('muster_preview_save_btn')),
    );
    expect(btnAfter.onPressed, isNotNull);
    expect(tester.takeException(), isNull);
  });
}

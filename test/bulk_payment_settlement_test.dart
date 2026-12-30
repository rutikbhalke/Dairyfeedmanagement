import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/dairy_repository.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/widgets/bulk_settle_dialog.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _BulkSettlePrefs implements PreferencesService {
  _BulkSettlePrefs(this._session);

  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  AppLanguage language = AppLanguage.english;
  String _adminName = '';
  bool _appLock = false;
  UserSession _session;

  @override
  Future<AppLanguage> loadLanguage() async => language;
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
  Future<void> saveLanguage(AppLanguage lang) async => language = lang;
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
  MusterCycle cycle,
  FeedItem feed,
  FarmerAccount fA,
  FarmerAccount fB,
  FarmerAccount fC,
  FarmerAccount fD,
}) _seedScenario({
  DairyPaymentCollectionMode collectionMode = DairyPaymentCollectionMode.both,
}) {
  final today = DateTime(2026, 12, 20);
  final repo = InMemoryDairyRepository(clockProvider: () => today);
  final tenant = repo.createTenant(
    name: 'Ambamata Dairy',
    marathiName: 'अंबामाता डेअरी',
    location: 'Sangamner',
    phone: '9876543210',
    initialManagerName: 'Sagar',
    initialManagerPhone: '9876543210',
    initialManagerEmail: 'sagar@ambamata.in',
    initialManagerPassword: 'Password@123',
  );
  repo.updateTenantSettings(
    tenantId: tenant.id,
    ownerOrManagerName: 'Sagar',
    contactNo: '9876543210',
    musterFrequency: MusterFrequency.days15,
    paymentCollectionMode: collectionMode,
  );
  final manager =
      repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );
  final feed = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.pellets,
    nameEn: 'Gold Feed',
    nameMr: 'गोल्ड फीड',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 500,
    initialStock: 100,
    lowStockThreshold: 10,
  );

  final fA = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Ramesh',
    marathiName: 'रमेश',
    cattleGroupCode: 'M-1',
    phone: '9800000001',
  );
  final fB = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Suresh',
    marathiName: 'सुरेश',
    cattleGroupCode: 'M-2',
    phone: '9800000002',
  );
  final fC = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Ganesh',
    marathiName: 'गणेश',
    cattleGroupCode: 'M-3',
    phone: '9800000003',
  );
  final fD = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Mahesh',
    marathiName: 'महेश',
    cattleGroupCode: 'M-4',
    phone: '9800000004',
  );

  return (
    repo: repo,
    tenant: tenant,
    manager: manager,
    cycle: cycle,
    feed: feed,
    fA: fA,
    fB: fB,
    fC: fC,
    fD: fD,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  group('All-in-One Bulk Payment Settlement & Calculation Tests', () {
    test('recordBulkPayments is atomic and rejects invalid entries without mutating state', () {
      final s = _seedScenario();
      expect(
        () => s.repo.recordBulkPayments(
          tenantId: s.tenant.id,
          musterCycleId: s.cycle.id,
          entries: [
            BulkPaymentItem(farmerId: s.fA.id, amount: 1000),
            BulkPaymentItem(farmerId: s.fB.id, amount: -50),
          ],
          paymentDate: DateTime(2026, 12, 20),
          mode: PaymentMode.adjustment,
        ),
        throwsArgumentError,
      );
      expect(s.repo.snapshot.payments, isEmpty);

      expect(
        () => s.repo.recordBulkPayments(
          tenantId: s.tenant.id,
          musterCycleId: s.cycle.id,
          entries: [
            BulkPaymentItem(farmerId: s.fA.id, amount: 1000),
            const BulkPaymentItem(farmerId: 'non_existent', amount: 500),
          ],
          paymentDate: DateTime(2026, 12, 20),
          mode: PaymentMode.adjustment,
        ),
        throwsArgumentError,
      );
      expect(s.repo.snapshot.payments, isEmpty);
    });

    test('mixed bulk settlement (full, partial, skipped, advance) carries exact balances across cycles', () {
      final s = _seedScenario();
      final d = DateTime(2026, 12, 20);
      // Dues: A = 3000 (6 bags), B = 2500 (5 bags), C = 1800 -> let's use exact multiples of 500:
      // A = 3000, B = 2500, C = 1500, D = 1000  (Total = 8000)
      s.repo.issueFeed(tenantId: s.tenant.id, musterCycleId: s.cycle.id, farmerId: s.fA.id, feedItemId: s.feed.id, quantity: 6, issuedDate: d);
      s.repo.issueFeed(tenantId: s.tenant.id, musterCycleId: s.cycle.id, farmerId: s.fB.id, feedItemId: s.feed.id, quantity: 5, issuedDate: d);
      s.repo.issueFeed(tenantId: s.tenant.id, musterCycleId: s.cycle.id, farmerId: s.fC.id, feedItemId: s.feed.id, quantity: 3, issuedDate: d);
      s.repo.issueFeed(tenantId: s.tenant.id, musterCycleId: s.cycle.id, farmerId: s.fD.id, feedItemId: s.feed.id, quantity: 2, issuedDate: d);

      // Bulk settle: A full (3000), B partial (1200 -> 1300 left), C skipped, D advance (1500 -> -500 credit)
      final created = s.repo.recordBulkPayments(
        tenantId: s.tenant.id,
        musterCycleId: s.cycle.id,
        entries: [
          BulkPaymentItem(farmerId: s.fA.id, amount: 3000, note: 'Full'),
          BulkPaymentItem(farmerId: s.fB.id, amount: 1200, note: 'Partial'),
          BulkPaymentItem(farmerId: s.fD.id, amount: 1500, note: 'Advance'),
        ],
        paymentDate: d,
        mode: PaymentMode.adjustment,
      );
      expect(created, hasLength(3));

      final totals = s.repo.computeMusterCycleTotals(s.tenant.id, s.cycle.id)!;
      expect(totals.totalFeedIssuedAmount, 8000);
      expect(totals.totalPaymentsReceived, 5700);
      // Receivable due from owing farmers: A(0) + B(1300) + C(1500) + D(0) = 2800
      expect(totals.totalNetPendingBalance, 2800);

      final nextCycle = s.repo.settleAndStartNextMusterCycle(
        tenantId: s.tenant.id,
        currentCycleId: s.cycle.id,
      );
      final nextSummaries = {
        for (final sum in s.repo.computeFarmerMusterSummaries(s.tenant.id, nextCycle.id))
          sum.farmer.id: sum,
      };
      expect(nextSummaries[s.fA.id]!.openingCarryForward, 0.0);
      expect(nextSummaries[s.fB.id]!.openingCarryForward, 1300.0);
      expect(nextSummaries[s.fC.id]!.openingCarryForward, 1500.0);
      expect(nextSummaries[s.fD.id]!.openingCarryForward, -500.0);
      expect(nextSummaries[s.fD.id]!.netPendingBalance, 0.0);

      // Next cycle feed for D = 2 bags (1000) -> minus -500 credit = 500 due
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: nextCycle.id,
        farmerId: s.fD.id,
        feedItemId: s.feed.id,
        quantity: 2,
        issuedDate: nextCycle.startDate,
      );
      final dAfter = s.repo
          .computeFarmerMusterSummaries(s.tenant.id, nextCycle.id)
          .firstWhere((x) => x.farmer.id == s.fD.id);
      expect(dAfter.netPendingBalance, 500.0);
    });

    test('milkBillDeduction mode avoids double-deducting when bulk settling explicit payments before closing cycle', () {
      final s = _seedScenario(
        collectionMode: DairyPaymentCollectionMode.milkBillDeduction,
      );
      final d = DateTime(2026, 12, 20);
      // Cycle 1: A has 500 deferred opening balance carried into Cycle 2
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: s.cycle.id,
        farmerId: s.fA.id,
        feedItemId: s.feed.id,
        quantity: 1,
        issuedDate: d,
        deferToNextMuster: true,
      );
      final cycle2 = s.repo.settleAndStartNextMusterCycle(
        tenantId: s.tenant.id,
        currentCycleId: s.cycle.id,
      );

      // Cycle 2: A takes 3 bags non-deferred (1500) + 6 bags deferred (3000) = 4500 (+500 C/F = 5000 total due)
      // B takes 2 bags non-deferred (1000) + 4 bags deferred (2000) = 3000
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: cycle2.id,
        farmerId: s.fA.id,
        feedItemId: s.feed.id,
        quantity: 3,
        issuedDate: cycle2.startDate,
        deferToNextMuster: false,
      );
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: cycle2.id,
        farmerId: s.fA.id,
        feedItemId: s.feed.id,
        quantity: 6,
        issuedDate: cycle2.startDate,
        deferToNextMuster: true,
      );
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: cycle2.id,
        farmerId: s.fB.id,
        feedItemId: s.feed.id,
        quantity: 2,
        issuedDate: cycle2.startDate,
        deferToNextMuster: false,
      );
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: cycle2.id,
        farmerId: s.fB.id,
        feedItemId: s.feed.id,
        quantity: 4,
        issuedDate: cycle2.startDate,
        deferToNextMuster: true,
      );

      // Bulk settle A exact non-deferred + opening = 2000, B partial = 600
      s.repo.recordBulkPayments(
        tenantId: s.tenant.id,
        musterCycleId: cycle2.id,
        entries: [
          BulkPaymentItem(farmerId: s.fA.id, amount: 2000),
          BulkPaymentItem(farmerId: s.fB.id, amount: 600),
        ],
        paymentDate: cycle2.startDate,
        mode: PaymentMode.adjustment,
      );

      final cycle3 = s.repo.settleAndStartNextMusterCycle(
        tenantId: s.tenant.id,
        currentCycleId: cycle2.id,
      );
      final sums3 = {
        for (final sum in s.repo.computeFarmerMusterSummaries(s.tenant.id, cycle3.id))
          sum.farmer.id: sum,
      };
      // A: 500 + 4500 - 2000 = 3000 (EXACT deferred amount, NOT -1500!)
      expect(sums3[s.fA.id]!.openingCarryForward, 3000.0);
      // B: 0 + 3000 - 600 = 2400 (400 unpaid non-deferred + 2000 deferred!)
      expect(sums3[s.fB.id]!.openingCarryForward, 2400.0);
    });

    testWidgets(
      'All-in-One Bulk Settlement dialog works end-to-end on 360x800 (EN & MR) with zero overflows',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final s = _seedScenario();
        final d = DateTime(2026, 12, 20);
        s.repo.issueFeed(tenantId: s.tenant.id, musterCycleId: s.cycle.id, farmerId: s.fA.id, feedItemId: s.feed.id, quantity: 4, issuedDate: d); // 2000
        s.repo.issueFeed(tenantId: s.tenant.id, musterCycleId: s.cycle.id, farmerId: s.fB.id, feedItemId: s.feed.id, quantity: 3, issuedDate: d); // 1500
        s.repo.issueFeed(tenantId: s.tenant.id, musterCycleId: s.cycle.id, farmerId: s.fC.id, feedItemId: s.feed.id, quantity: 2, issuedDate: d); // 1000
        // fD has 0 due -> hidden by default

        final appState = AppState(
          repository: s.repo,
          preferences: _BulkSettlePrefs(
            UserSession(
              isAuthenticated: true,
              loginRole: UserRole.manager,
              role: UserRole.manager,
              activeTenantId: s.tenant.id,
              activeManagerId: s.manager.id,
            ),
          ),
          authService: InMemoryAuthService(),
          clockProvider: () => d,
        );
        await appState.loadPreferences();

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: appState,
            child: MaterialApp(
              theme: AppTheme.lightTheme(),
              home: Scaffold(
                body: Builder(
                  builder: (ctx) => Center(
                    child: FilledButton(
                      key: const Key('bulk_settle_open_btn'),
                      onPressed: () => showBulkSettlePaymentsDialog(ctx),
                      child: const Text('Settle All Payments (3)'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Settle All Payments (3)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('bulk_settle_open_btn')));
        await tester.pumpAndSettle();

        expect(find.text('All-in-One Payment Settlement'), findsOneWidget);
        expect(find.text('₹4,500'), findsWidgets);

        // Edit fB to partial cut 500 -> remaining 1000
        await tester.enterText(
          find.byKey(Key('bulk_settle_amount_${s.fB.id}')),
          '500',
        );
        await tester.pumpAndSettle();
        expect(find.text('Partial • C/F ₹1,000'), findsOneWidget);

        // Uncheck fC (skip 1000) — scroll if lazily below fold on 360x800
        await tester.scrollUntilVisible(
          find.byKey(Key('bulk_settle_check_${s.fC.id}')),
          120,
          scrollable: find.descendant(
            of: find.byType(Dialog),
            matching: find.byType(Scrollable),
          ).last,
        );
        await tester.tap(find.byKey(Key('bulk_settle_check_${s.fC.id}')));
        await tester.pumpAndSettle();
        expect(find.text('Skipped • C/F ₹1,000'), findsOneWidget);

        // Enable "Also close current muster & start next cycle"
        await tester.tap(
          find.byKey(const Key('bulk_settle_close_cycle_checkbox')),
        );
        await tester.pumpAndSettle();

        // Total cut should now be 2000 + 500 = 2500, remaining = 2000
        expect(find.text('Settle All Payments (₹2,500)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('bulk_settle_submit_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Confirm Bulk Settlement'), findsOneWidget);
        await tester.tap(find.byKey(const Key('bulk_settle_confirm_btn')));
        await tester.pumpAndSettle();

        // Verify 2 payments recorded (A: 2000, B: 500), muster rolled over!
        expect(s.repo.snapshot.payments, hasLength(2));
        final totals = appState.selectedCycleTotals!;
        expect(totals.cycle.id, isNot(s.cycle.id));
        expect(totals.totalOpeningCarryForward, 2000.0);
        expect(totals.totalNetPendingBalance, 2000.0);

        // Switch to Marathi and open dialog for remaining dues (verify zero overflow)
        await appState.toggleLanguage();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('bulk_settle_open_btn')));
        await tester.pumpAndSettle();
        expect(find.text('एकत्रित पेमेंट सेटलमेंट'), findsOneWidget);
      },
    );
  });
}

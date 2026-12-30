import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/dairy_repository.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _CalcPrefs implements PreferencesService {
  _CalcPrefs(this._session);
  UserSession _session;
  @override
  Future<AppLanguage> loadLanguage() async => AppLanguage.english;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<ThemeMode> loadThemeMode() async => ThemeMode.light;
  @override
  Future<AppThemePreset> loadThemePreset() async => AppThemePreset.skyBlue;
  @override
  Future<String> loadAdminName() async => '';
  @override
  Future<bool> loadAppLockEnabled() async => false;
  @override
  Future<void> saveLanguage(AppLanguage language) async {}
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async {}
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async {}
  @override
  Future<void> saveAdminName(String name) async {}
  @override
  Future<void> saveAppLockEnabled(bool enabled) async {}
}

Future<({InMemoryDairyRepository repo, AppState appState, DairyTenant tenant, MusterCycle cycle, FeedItem feed, FarmerAccount f1, FarmerAccount f2})>
    _buildAuditEnv({
  DairyPaymentCollectionMode mode = DairyPaymentCollectionMode.both,
  DateTime? startDate,
}) async {
  final today = startDate ?? DateTime(2026, 10, 5);
  final repo = InMemoryDairyRepository(clockProvider: () => today);
  final tenant = repo.createTenant(
    name: 'Audit Dairy',
    marathiName: 'ऑडिट डेअरी',
    location: 'Sangamner',
    phone: '9876543210',
    initialManagerName: 'Mgr',
    initialManagerPhone: '9876543210',
    initialManagerEmail: 'mgr@audit.in',
    initialManagerPassword: 'Password@123',
  );
  repo.updateTenantSettings(
    tenantId: tenant.id,
    ownerOrManagerName: 'Mgr',
    contactNo: '9876543210',
    musterFrequency: MusterFrequency.days15,
    paymentCollectionMode: mode,
  );
  final mgr = repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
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
    unitPrice: 1000,
    initialStock: 10,
    lowStockThreshold: 3,
  );
  final f1 = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Alpha',
    marathiName: 'अल्फा',
    cattleGroupCode: 'M-1',
    phone: '9800000001',
  );
  final f2 = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Beta',
    marathiName: 'बीटा',
    cattleGroupCode: 'M-2',
    phone: '9800000002',
  );
  final appState = AppState(
    repository: repo,
    preferences: _CalcPrefs(
      UserSession(
        isAuthenticated: true,
        loginRole: UserRole.manager,
        role: UserRole.manager,
        activeTenantId: tenant.id,
        activeManagerId: mgr.id,
      ),
    ),
    authService: InMemoryAuthService(),
    clockProvider: () => today,
  );
  await appState.loadPreferences();
  return (
    repo: repo,
    appState: appState,
    tenant: tenant,
    cycle: cycle,
    feed: feed,
    f1: f1,
    f2: f2,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  group('Forensic Calculations Audit', () {
    test('FIFO fractional 3-lot pricing, remaining stock value, and zero-stock cleanup', () async {
      final env = await _buildAuditEnv();
      // Start: 10 @ 1000 (10,000)
      // Add lot 2: 2.5 @ 1200 (3,000)
      // Add lot 3: 5.0 @ 1500.50 (7,502.50)
      // Total stock = 17.5, Total value = 20,502.50
      env.repo.restockFeed(
        tenantId: env.tenant.id,
        feedItemId: env.feed.id,
        quantityToAdd: 2.5,
        newUnitPrice: 1200,
      );
      env.repo.restockFeed(
        tenantId: env.tenant.id,
        feedItemId: env.feed.id,
        quantityToAdd: 5.0,
        newUnitPrice: 1500.50,
      );
      var item = env.repo.snapshot.feedItems.firstWhere((f) => f.id == env.feed.id);
      expect(item.stockQty, closeTo(17.5, 1e-6));
      expect(item.stockValue, closeTo(20502.50, 1e-4));

      // Issue 13.75 -> 10*1000 + 2.5*1200 + 1.25*1500.50 = 10000 + 3000 + 1875.625 = 14875.625
      final preview = item.previewFifoIssue(13.75);
      expect(preview.totalCost, closeTo(14875.625, 1e-6));
      final entry = env.repo.issueFeed(
        tenantId: env.tenant.id,
        musterCycleId: env.cycle.id,
        farmerId: env.f1.id,
        feedItemId: env.feed.id,
        quantity: 13.75,
        issuedDate: DateTime(2026, 10, 5),
      );
      expect(entry.totalCost, closeTo(14875.625, 1e-6));

      item = env.repo.snapshot.feedItems.firstWhere((f) => f.id == env.feed.id);
      // Remaining: 3.75 @ 1500.50 = 5626.875
      expect(item.stockQty, closeTo(3.75, 1e-6));
      expect(item.stockValue, closeTo(5626.875, 1e-4));
      expect(item.activeUnitPrice, closeTo(1500.50, 1e-6));
      expect(item.isLowStock, isFalse);

      // Issue remaining 3.75 -> 0 stock, 0 value, lowStock = true (0 <= 3)
      env.repo.issueFeed(
        tenantId: env.tenant.id,
        musterCycleId: env.cycle.id,
        farmerId: env.f2.id,
        feedItemId: env.feed.id,
        quantity: 3.75,
        issuedDate: DateTime(2026, 10, 5),
      );
      item = env.repo.snapshot.feedItems.firstWhere((f) => f.id == env.feed.id);
      expect(item.stockQty, 0.0);
      expect(item.stockValue, 0.0);
      expect(item.stockFillRatio, 0.0);
      expect(item.isLowStock, isTrue);
    });

    test('paisa precision and 0.01 tolerance settle cleanly without phantom pending', () async {
      final env = await _buildAuditEnv();
      final pFeed = env.repo.addFeedItem(
        tenantId: env.tenant.id,
        type: FeedType.pellets,
        nameEn: 'Paisa Feed',
        nameMr: 'पैसा फीड',
        unit: FeedUnit.kg,
        unitWeightKg: 1,
        unitPrice: 333.33,
        initialStock: 10,
        lowStockThreshold: 0,
      );
      env.repo.issueFeed(
        tenantId: env.tenant.id,
        musterCycleId: env.cycle.id,
        farmerId: env.f1.id,
        feedItemId: pFeed.id,
        quantity: 3, // 999.99
        issuedDate: DateTime(2026, 10, 5),
      );
      env.repo.recordPayment(
        tenantId: env.tenant.id,
        musterCycleId: env.cycle.id,
        farmerId: env.f1.id,
        amount: 999.985, // 0.005 diff -> within 0.01 tolerance
        paymentDate: DateTime(2026, 10, 5),
        mode: PaymentMode.cash,
      );
      final s1 = env.repo
          .computeFarmerMusterSummaries(env.tenant.id, env.cycle.id)
          .firstWhere((s) => s.farmer.id == env.f1.id);
      expect(s1.netPendingBalance, 0.0);

      final next = env.repo.settleAndStartNextMusterCycle(
        tenantId: env.tenant.id,
        currentCycleId: env.cycle.id,
      );
      final s1Next = env.repo
          .computeFarmerMusterSummaries(env.tenant.id, next.id)
          .firstWhere((s) => s.farmer.id == env.f1.id);
      expect(s1Next.openingCarryForward, 0.0);
    });

    test('3-cycle rolling carry-forward (including empty cycle & advance) reconciles across Muster, Month, Year, and Custom reports', () async {
      final env = await _buildAuditEnv(startDate: DateTime(2026, 10, 5));
      // Cycle 1 (1-15 Oct):
      // f1: feed 3000, pay 1200 -> closing +1800
      // f2: feed 1000, pay 1500 -> closing -500 (advance credit)
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: env.cycle.id, farmerId: env.f1.id, feedItemId: env.feed.id, quantity: 3, issuedDate: DateTime(2026, 10, 5));
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: env.cycle.id, farmerId: env.f2.id, feedItemId: env.feed.id, quantity: 1, issuedDate: DateTime(2026, 10, 5));
      env.repo.recordBulkPayments(
        tenantId: env.tenant.id,
        musterCycleId: env.cycle.id,
        entries: [
          BulkPaymentItem(farmerId: env.f1.id, amount: 1200),
          BulkPaymentItem(farmerId: env.f2.id, amount: 1500),
        ],
        paymentDate: DateTime(2026, 10, 10),
        mode: PaymentMode.adjustment,
      );
      final cycle2 = env.repo.settleAndStartNextMusterCycle(
        tenantId: env.tenant.id,
        currentCycleId: env.cycle.id,
      );

      // Cycle 2 (16-31 Oct): completely EMPTY cycle -> balances must carry untouched!
      final cycle3 = env.repo.settleAndStartNextMusterCycle(
        tenantId: env.tenant.id,
        currentCycleId: cycle2.id,
      );

      // Cycle 3 (1-15 Nov): f1 takes 1000, f2 takes 800 (feed price 1000 -> 0.8)
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: cycle3.id, farmerId: env.f1.id, feedItemId: env.feed.id, quantity: 1, issuedDate: DateTime(2026, 11, 2));
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: cycle3.id, farmerId: env.f2.id, feedItemId: env.feed.id, quantity: 0.8, issuedDate: DateTime(2026, 11, 2));

      // Check Muster Cycle 3
      final musterReport = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.muster,
        cycleId: cycle3.id,
      );
      // Check Nov 2026 Month report
      final novReport = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.month,
        month: DateTime(2026, 11, 1),
      );
      // Check Empty Future Month Dec 2026 report
      final decReport = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.month,
        month: DateTime(2026, 12, 1),
      );
      // Check Custom Date-to-Date (1 Nov - 15 Nov 2026)
      final customNov = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.customRange,
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 15),
      );
      // Check Year 2026 report
      final yearReport = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.year,
        year: 2026,
      );

      // f1: opening 1800, feed 1000, pending 2800
      // f2: opening -500, feed 800, pending 300
      // Sum opening = 1300, feed = 1800, pending = 3100
      for (final r in [musterReport, novReport, customNov]) {
        expect(r.totalOpeningBalance, closeTo(1300, 1e-4));
        expect(r.totalFeedAmount, closeTo(1800, 1e-4));
        expect(r.totalPaymentsAmount, closeTo(0, 1e-4));
        expect(r.totalPendingBalance, closeTo(3100, 1e-4));
      }
      // Dec 2026 (empty future month) carries exact ending balances: 2800 + 300 = 3100
      expect(decReport.totalOpeningBalance, closeTo(3100, 1e-4));
      expect(decReport.totalFeedAmount, closeTo(0, 1e-4));
      expect(decReport.totalPendingBalance, closeTo(3100, 1e-4));
      // Full year 2026: feed = 4000 + 1800 = 5800, paid = 2700, pending = 2800 + 300 = 3100
      expect(yearReport.totalOpeningBalance, closeTo(0, 1e-4));
      expect(yearReport.totalFeedAmount, closeTo(5800, 1e-4));
      expect(yearReport.totalPaymentsAmount, closeTo(2700, 1e-4));
      expect(yearReport.totalPendingBalance, closeTo(3100, 1e-4));
    });

    test('milkBillDeduction mode matches exactly across Muster, Custom Date-to-Date, and future Month reports', () async {
      final env = await _buildAuditEnv(
        mode: DairyPaymentCollectionMode.milkBillDeduction,
        startDate: DateTime(2026, 10, 5),
      );
      // Cycle 1 (1-15 Oct): UNPAID milk-bill cycle (legacy auto-cut non-deferred):
      // f1: 1 non-deferred (1000) + 2 deferred (2000) -> ONLY 2000 carries forward!
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: env.cycle.id, farmerId: env.f1.id, feedItemId: env.feed.id, quantity: 1, issuedDate: DateTime(2026, 10, 5), deferToNextMuster: false);
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: env.cycle.id, farmerId: env.f1.id, feedItemId: env.feed.id, quantity: 2, issuedDate: DateTime(2026, 10, 6), deferToNextMuster: true);
      final cycle2 = env.repo.settleAndStartNextMusterCycle(
        tenantId: env.tenant.id,
        currentCycleId: env.cycle.id,
      );

      // Cycle 2 (16-31 Oct): EXPLICIT Bulk Settle payment recorded:
      // f1: 1 non-deferred (1000) + 1 deferred (1000), explicit pay = 1500
      // Closing = 2000 + 2000 - 1500 = 2500 (NO double deduction!)
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: cycle2.id, farmerId: env.f1.id, feedItemId: env.feed.id, quantity: 1, issuedDate: DateTime(2026, 10, 18), deferToNextMuster: false);
      env.repo.issueFeed(tenantId: env.tenant.id, musterCycleId: cycle2.id, farmerId: env.f1.id, feedItemId: env.feed.id, quantity: 1, issuedDate: DateTime(2026, 10, 19), deferToNextMuster: true);
      env.repo.recordBulkPayments(
        tenantId: env.tenant.id,
        musterCycleId: cycle2.id,
        entries: [BulkPaymentItem(farmerId: env.f1.id, amount: 1500)],
        paymentDate: DateTime(2026, 10, 25),
        mode: PaymentMode.adjustment,
      );
      final cycle3 = env.repo.settleAndStartNextMusterCycle(
        tenantId: env.tenant.id,
        currentCycleId: cycle2.id,
      );

      final musterNov = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.muster,
        cycleId: cycle3.id,
      );
      final monthNov = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.month,
        month: DateTime(2026, 11, 1),
      );
      final customNov = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.customRange,
        startDate: DateTime(2026, 11, 1),
        endDate: DateTime(2026, 11, 15),
      );
      final decEmpty = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.month,
        month: DateTime(2026, 12, 1),
      );

      // All 4 views MUST agree on exact opening balance = 2500!
      for (final r in [musterNov, monthNov, customNov, decEmpty]) {
        final f1Row = r.memberRows.firstWhere((row) => row.farmer.id == env.f1.id);
        expect(f1Row.openingBalance, closeTo(2500, 1e-4));
        expect(f1Row.pendingBalance, closeTo(2500, 1e-4));
      }
    });

    test('customRange end-of-day millisecond boundary includes entries at 23:59:59.750', () async {
      final env = await _buildAuditEnv(startDate: DateTime(2026, 10, 5));
      env.repo.issueFeed(
        tenantId: env.tenant.id,
        musterCycleId: env.cycle.id,
        farmerId: env.f1.id,
        feedItemId: env.feed.id,
        quantity: 1,
        issuedDate: DateTime(2026, 10, 5, 23, 59, 59, 750),
      );
      final report = env.appState.buildPeriodReport(
        periodType: ReportPeriodType.customRange,
        startDate: DateTime(2026, 10, 5),
        endDate: DateTime(2026, 10, 5),
      );
      expect(report.totalFeedAmount, closeTo(1000, 1e-4));
    });

    test('MusterCalendarHelper covers every day of 28/29/30/31-day months with zero gaps or overlaps', () {
      for (final year in [2024, 2026, 2028]) {
        for (var month = 1; month <= 12; month++) {
          final expectedDays = MusterCalendarHelper.daysInMonth(year, month);
          for (final freq in MusterFrequency.values) {
            final schedule = MusterCalendarHelper.buildMonthSchedule(
              year,
              month,
              freq,
            );
            expect(schedule.first.start.day, 1);
            expect(schedule.last.end.day, expectedDays);
            var totalDays = 0;
            for (var i = 0; i < schedule.length; i++) {
              totalDays += schedule[i].end.day - schedule[i].start.day + 1;
              if (i > 0) {
                expect(schedule[i].start.day, schedule[i - 1].end.day + 1);
              }
            }
            expect(totalDays, expectedDays);
          }
        }
      }
      expect(MusterCalendarHelper.daysInMonth(2024, 2), 29);
      expect(MusterCalendarHelper.daysInMonth(2026, 2), 28);
      expect(MusterCalendarHelper.daysInMonth(2028, 2), 29);
    });
  });
}

import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/feed_management_screen.dart';
import 'package:dairy_feed_saas/screens/manager_dashboard_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _TestPrefs implements PreferencesService {
  _TestPrefs(this._session);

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
  FarmerAccount farmer,
  FeedItem feed,
  MusterCycle cycle,
}) _seedRepo(DateTime today) {
  final repo = InMemoryDairyRepository(clockProvider: () => today);
  final tenant = repo.createTenant(
    name: 'Sahyadri Dairy',
    marathiName: 'सह्याद्री डेअरी',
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
    name: 'Ramesh Patil',
    marathiName: 'रमेश पाटील',
    cattleGroupCode: 'M-1',
    phone: '9800000001',
  );
  final feed = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.pellets,
    nameEn: 'Hira Gold',
    nameMr: 'हिरा गोल्ड',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 2000,
    initialStock: 100,
    lowStockThreshold: 15,
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );

  // Earlier in active muster (Dec 18): 3 bags = ₹6,000, paid ₹2,000
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmer.id,
    feedItemId: feed.id,
    quantity: 3,
    issuedDate: DateTime(2026, 12, 18, 9, 0),
  );
  repo.recordPayment(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmer.id,
    amount: 2000,
    paymentDate: DateTime(2026, 12, 18, 10, 0),
    mode: PaymentMode.cash,
  );

  // Today (Dec 30): 2 bags = ₹4,000, paid ₹1,000
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmer.id,
    feedItemId: feed.id,
    quantity: 2,
    issuedDate: DateTime(2026, 12, 30, 8, 30),
  );
  repo.recordPayment(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmer.id,
    amount: 1000,
    paymentDate: DateTime(2026, 12, 30, 11, 0),
    mode: PaymentMode.upi,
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

  test('addFeedItem logs opening StockRestockEntry and restockFeed saves rate & note', () {
    final today = DateTime(2026, 12, 30, 10, 0);
    final s = _seedRepo(today);

    final initialLogs = s.repo.snapshot.restockEntries
        .where((r) => r.feedItemId == s.feed.id)
        .toList();
    expect(initialLogs.length, 1);
    expect(initialLogs.first.quantityAdded, 100);
    expect(initialLogs.first.unitPrice, 2000);
    expect(initialLogs.first.note, 'Opening stock');

    s.repo.restockFeed(
      tenantId: s.tenant.id,
      feedItemId: s.feed.id,
      quantityToAdd: 40,
      newUnitPrice: 2200,
      note: 'Bill #45 - ABC Mills',
    );
    final updatedLogs = s.repo.snapshot.restockEntries
        .where((r) => r.feedItemId == s.feed.id)
        .toList();
    expect(updatedLogs.length, 2);
    expect(updatedLogs.first.quantityAdded, 40);
    expect(updatedLogs.first.unitPrice, 2200);
    expect(updatedLogs.first.note, 'Bill #45 - ABC Mills');
  });

  testWidgets('Home dashboard date-wise selector recalculates KPIs and resets cleanly',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30, 14, 0);
    final s = _seedRepo(today);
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
          home: Scaffold(
            body: ManagerDashboardScreen(
              onOpenFeedTab: () {},
              onOpenMusterTab: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Default active muster: 5 bags = ₹10,000 issued, ₹3,000 paid, ₹7,000 pending
    final issuedCard = find.byKey(const Key('dashboard_total_issued_card'));
    expect(find.textContaining('₹10,000'), findsWidgets);
    expect(find.textContaining('₹3,000'), findsWidgets);
    expect(find.textContaining('₹7,000'), findsWidgets);
    expect(
      find.descendant(of: issuedCard, matching: find.textContaining('5 Bags')),
      findsOneWidget,
    );

    // Open unified date-wise picker and choose Date to Date -> Today -> Apply
    await tester.tap(find.byKey(const Key('dashboard_period_selector_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Date to Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply_date_range_btn')));
    await tester.pumpAndSettle();

    // Today (Dec 30): opening = 6,000 - 2,000 = ₹4,000; issued = ₹4,000 (2 Bags);
    // paid = ₹1,000; pending = ₹7,000
    expect(find.text('Selected Date'), findsOneWidget);
    expect(find.text('1 Day'), findsOneWidget);
    expect(
      find.descendant(of: issuedCard, matching: find.textContaining('2 Bags')),
      findsOneWidget,
    );
    expect(find.textContaining('₹1,000'), findsWidgets);
    expect(find.byKey(const Key('dashboard_reset_period_btn')), findsOneWidget);

    // Tap Active reset chip -> back to Active Muster (5 Bags, ₹10,000)
    await tester.tap(find.byKey(const Key('dashboard_reset_period_btn')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dashboard_reset_period_btn')), findsNothing);
    expect(
      find.descendant(of: issuedCard, matching: find.textContaining('5 Bags')),
      findsOneWidget,
    );
    expect(find.textContaining('₹10,000'), findsWidgets);

    // Also switch to Marathi and ensure zero layout overflow on 360x800
    await appState.toggleLanguage();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('Feed Stock History dialog shows restock logs, active FIFO lots, and legacy fallback',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30, 14, 0);
    final s = _seedRepo(today);

    // Add a legacy feed with stockLots but no StockRestockEntry
    final legacyFeed = FeedItem(
      id: 'legacy_feed_1',
      tenantId: s.tenant.id,
      type: FeedType.cottonseedCake,
      nameEn: 'Legacy Cake',
      nameMr: 'जुनी पेंड',
      unit: FeedUnit.bag50Kg,
      unitPrice: 1500,
      stockQty: 25,
      lowStockThreshold: 5,
      maxStockQty: 50,
      updatedAt: DateTime(2026, 12, 10, 9, 0),
      stockLots: [
        FeedStockLot(
          id: 'legacy_lot_1',
          unitPrice: 1500,
          initialQty: 50,
          remainingQty: 25,
          receivedDate: DateTime(2026, 12, 10, 9, 0),
        ),
      ],
    );
    s.repo.replaceSnapshot(
      s.repo.snapshot.copyWith(
        feedItems: [...s.repo.snapshot.feedItems, legacyFeed],
      ),
    );

    // Restock Hira Gold with a new rate + supplier note
    s.repo.restockFeed(
      tenantId: s.tenant.id,
      feedItemId: s.feed.id,
      quantityToAdd: 30,
      newUnitPrice: 2250,
      note: 'Shree Traders Bill 102',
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
          home: const Scaffold(body: FeedManagementScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Open History for Hira Gold
    final hiraHistoryBtn = find.byKey(Key('feed_history_btn_${s.feed.id}'));
    await tester.ensureVisible(hiraHistoryBtn);
    await tester.pumpAndSettle();
    await tester.tap(hiraHistoryBtn);
    await tester.pumpAndSettle();

    expect(find.text('Hira Gold — Stock History'), findsOneWidget);
    expect(find.text('+130'), findsOneWidget); // 100 opening + 30 restock
    expect(find.text('Shree Traders Bill 102'), findsOneWidget);
    expect(find.text('Opening Stock'), findsOneWidget);
    expect(find.text('Stock Restocked'), findsOneWidget);

    // Switch to Active Lots tab
    await tester.tap(find.textContaining('Active Lots'));
    await tester.pumpAndSettle();
    expect(find.text('Active Rate (FIFO)'), findsOneWidget);
    expect(find.textContaining('Left: 95 / 100'), findsOneWidget); // 100 - 5 issued
    expect(find.textContaining('Sold: 5'), findsOneWidget);

    // Close and open History for Legacy Cake (no StockRestockEntry)
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(const Key('feed_history_btn_legacy_feed_1')),
      200,
    );
    await tester.ensureVisible(
      find.byKey(const Key('feed_history_btn_legacy_feed_1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('feed_history_btn_legacy_feed_1')));
    await tester.pumpAndSettle();

    expect(find.text('Opening / Lot Stock'), findsOneWidget);
    expect(find.text('+50'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Check Marathi mode renders cleanly with zero overflow
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    await appState.toggleLanguage();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      hiraHistoryBtn,
      -200,
    );
    await tester.ensureVisible(hiraHistoryBtn);
    await tester.pumpAndSettle();
    await tester.tap(hiraHistoryBtn);
    await tester.pumpAndSettle();
    expect(find.text('हिरा गोल्ड — साठा इतिहास'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home Feed Issued and Payments Received cards open detail popups with date/time and pinned totals',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30, 14, 0);
    final s = _seedRepo(today);
    final dec18Issue = s.repo.snapshot.feedIssues
        .firstWhere((i) => i.issuedDate.day == 18);

    // Record a real Muster Settlement cutting 2 bags from Dec 18 (₹4,000).
    // This creates a linked PaymentRecord of ₹4,000 and marks settledQty = 2.
    s.repo.recordMusterSettlement(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      periodLabel: '16–31 Dec 2026',
      startDate: s.cycle.startDate,
      endDate: s.cycle.endDate,
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: [
        MusterSettlementMemberLine(
          farmerId: s.farmer.id,
          farmerNameEn: s.farmer.name,
          farmerNameMr: s.farmer.marathiName,
          memberCode: s.farmer.cattleGroupCode,
          totalBags: 5,
          totalAmount: 10000,
          cutBags: 2,
          cutAmount: 4000,
          pendingBags: 3,
          pendingAmount: 6000,
          selectedIssueCuts: {dec18Issue.id: 2},
        ),
      ],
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
          home: Scaffold(
            body: ManagerDashboardScreen(
              onOpenFeedTab: () {},
              onOpenMusterTab: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Card 1 shows Feed Issued bag count (5 Bags), Card 2 shows Total Feed Payment (₹10,000)
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_total_issued_card')),
        matching: find.text('5 Bags'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_payments_card')),
        matching: find.text('Total Feed Payment'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_payments_card')),
        matching: find.text('₹10,000'),
      ),
      findsOneWidget,
    );

    // 1. Tap Feed Issued card -> popup shows date/time, member, feed, status, pinned total
    await tester.tap(find.byKey(const Key('dashboard_total_issued_card')));
    await tester.pumpAndSettle();
    final issuedDlg = find.byKey(const Key('dashboard_feed_issued_dialog'));
    expect(issuedDlg, findsOneWidget);
    expect(find.text('Feed Issued Details'), findsOneWidget);
    expect(find.textContaining('30 Dec 2026 • 08:30 AM'), findsOneWidget);
    expect(find.textContaining('18 Dec 2026 • 09:00 AM'), findsOneWidget);
    expect(
      find.descendant(of: issuedDlg, matching: find.text('Total Bags: 5 Bags')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: issuedDlg, matching: find.text('₹10,000')),
      findsOneWidget,
    );
    await tester.tap(find.descendant(of: issuedDlg, matching: find.text('Close')));
    await tester.pumpAndSettle();

    // 2. Tap Total Feed Payment card -> defaults to All Bags (5 Bags / ₹10,000), switch to Received (2 Bags / ₹7,000)
    await tester.tap(find.byKey(const Key('dashboard_payments_card')));
    await tester.pumpAndSettle();
    final payDlg = find.byKey(const Key('dashboard_payments_dialog'));
    expect(payDlg, findsOneWidget);
    expect(find.text('Total Feed Payment Details'), findsOneWidget);
    expect(
      tester.widget<Text>(find.byKey(const Key('payments_dialog_total_bags'))).data,
      '5 Bags',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('payments_dialog_total_money'))).data,
      '₹10,000',
    );
    await tester.tap(find.descendant(of: payDlg, matching: find.textContaining('Received')));
    await tester.pumpAndSettle();
    expect(find.text('Received Payments & Bags'), findsOneWidget);
    expect(find.textContaining('Hira Gold (18 Dec): 2 × ₹2,000 = ₹4,000'), findsOneWidget);
    expect(find.text('Direct payment'), findsNWidgets(2)); // Dec 18 Cash + Dec 30 UPI
    expect(
      tester.widget<Text>(find.byKey(const Key('payments_dialog_total_bags'))).data,
      '2 Bags',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('payments_dialog_total_money'))).data,
      '₹7,000', // ₹4,000 cut + ₹2,000 cash + ₹1,000 UPI
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(of: payDlg, matching: find.text('Close')));
    await tester.pumpAndSettle();

    // 3. Tap Settled card -> shows 2 settled bags from Dec 18 (₹4,000) with member name
    await tester.tap(find.byKey(const Key('dashboard_settled_card')));
    await tester.pumpAndSettle();
    final settledDlg = find.byKey(const Key('dashboard_settled_bags_dialog'));
    expect(settledDlg, findsOneWidget);
    expect(find.text('Settled Bags'), findsOneWidget);
    expect(
      find.descendant(of: settledDlg, matching: find.text('M-1 • Ramesh Patil')),
      findsOneWidget,
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('settled_dialog_total_bags'))).data,
      '2 Bags',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('settled_dialog_total_amount'))).data,
      '₹4,000',
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(of: settledDlg, matching: find.text('Close')));
    await tester.pumpAndSettle();

    // 4. Tap Pending card -> shows 3 unsettled bags (1 from Dec 18 + 2 from Dec 30 = ₹6,000)
    await tester.tap(find.byKey(const Key('dashboard_pending_card')));
    await tester.pumpAndSettle();
    final pendingDlg = find.byKey(const Key('dashboard_pending_bags_dialog'));
    expect(pendingDlg, findsOneWidget);
    expect(find.text('Pending Bags for Payment'), findsOneWidget);
    expect(
      find.descendant(of: pendingDlg, matching: find.text('M-1 • Ramesh Patil')),
      findsNWidgets(2),
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('pending_dialog_total_bags'))).data,
      '3 Bags',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('pending_dialog_total_amount'))).data,
      '₹6,000',
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.descendant(of: pendingDlg, matching: find.text('Close')));
    await tester.pumpAndSettle();

    // 5. Switch to Marathi and check Payments + Settled + Pending cards/popups on 360x800
    await appState.toggleLanguage();
    await tester.pumpAndSettle();
    expect(find.text('सेटल बॅग'), findsOneWidget);
    expect(find.text('बाकी'), findsOneWidget);
    expect(find.text('खाद्य वाटप'), findsOneWidget);
    expect(find.text('एकूण खाद्य रक्कम'), findsOneWidget);
    await tester.tap(find.byKey(const Key('dashboard_pending_card')));
    await tester.pumpAndSettle();
    expect(find.text('बाकी बॅग (पेमेंटसाठी)'), findsOneWidget);
    expect(find.text('एकूण बाकी बॅग'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('बंद करा'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('dashboard_payments_card')));
    await tester.pumpAndSettle();
    expect(find.text('एकूण खाद्य रक्कम तपशील'), findsOneWidget);
    expect(find.text('एकूण बॅग'), findsOneWidget);
    expect(find.text('एकूण रक्कम'), findsOneWidget);
    await tester.tap(find.textContaining('जमा ('));
    await tester.pumpAndSettle();
    expect(find.text('जमा पेमेंट व बॅग तपशील'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Feed Stock top row History card opens all-feeds restock history with date/time and filters',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30, 14, 0);
    final s = _seedRepo(today);
    s.repo.addFeedItem(
      tenantId: s.tenant.id,
      type: FeedType.cottonseedCake,
      nameEn: 'Suraj Cake',
      nameMr: 'सूरज ढेप',
      unit: FeedUnit.bag50Kg,
      unitPrice: 1800,
      initialStock: 20,
      lowStockThreshold: 5,
    );
    s.repo.restockFeed(
      tenantId: s.tenant.id,
      feedItemId: s.feed.id,
      quantityToAdd: 25,
      newUnitPrice: 2100,
      note: 'Morning Truck #7',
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
          home: const Scaffold(body: FeedManagementScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap 3rd top card (History) -> opens All Feed Stock History popup (3 entries: 2 opening + 1 restock)
    final allHistCard = find.byKey(const Key('feed_all_stock_history_card'));
    expect(allHistCard, findsOneWidget);
    await tester.tap(allHistCard);
    await tester.pumpAndSettle();

    final dlg = find.byKey(const Key('all_feed_stock_history_dialog'));
    expect(dlg, findsOneWidget);
    expect(find.text('All Feed Stock History'), findsOneWidget);
    expect(find.text('Morning Truck #7'), findsOneWidget);
    expect(find.text('+145'), findsOneWidget); // 100 + 20 + 25
    expect(find.textContaining('30 Dec 2026 • 02:00 PM'), findsWidgets);

    // Filter Restocks only -> hides Opening entries, shows +25 only
    await tester.tap(find.descendant(of: dlg, matching: find.text('Restocks')));
    await tester.pumpAndSettle();
    expect(find.text('+25'), findsOneWidget);
    expect(find.text('Suraj Cake'), findsNothing);
    expect(tester.takeException(), isNull);

    // Switch to Marathi on 360x800 -> zero overflow
    await tester.tap(find.descendant(of: dlg, matching: find.text('Close')));
    await tester.pumpAndSettle();
    await appState.toggleLanguage();
    await tester.pumpAndSettle();
    await tester.tap(allHistCard);
    await tester.pumpAndSettle();
    expect(find.text('सर्व साठा इतिहास'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

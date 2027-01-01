import 'dart:convert';

import 'package:dairy_feed_saas/localization/app_strings.dart';
import 'package:dairy_feed_saas/main.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/pdf_report_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _BulkPrefs implements PreferencesService {
  _BulkPrefs(this._session);

  ThemeMode _theme = ThemeMode.light;
  AppLanguage _lang = AppLanguage.english;
  String _adminName = 'TechVision Admin';
  UserSession _session;

  @override
  Future<AppLanguage> loadLanguage() async => _lang;

  @override
  Future<UserSession> loadSession() async => _session;

  @override
  Future<ThemeMode> loadThemeMode() async => _theme;

  @override
  Future<String> loadAdminName() async => _adminName;

  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;

  @override
  Future<void> saveSession(UserSession session) async => _session = session;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;

  AppThemePreset _preset = AppThemePreset.skyBlue;

  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;

  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;

  @override
  Future<void> saveAdminName(String name) async => _adminName = name;

  bool _appLock = false;
  @override
  Future<bool> loadAppLockEnabled() async => _appLock;
  @override
  Future<void> saveAppLockEnabled(bool enabled) async => _appLock = enabled;
}

({
  InMemoryDairyRepository repo,
  String primaryTenantId,
  String primaryManagerId,
  String secondaryTenantId,
  int totalIssues,
  int totalPayments,
}) _seedBulkData() {
  var currentClock = DateTime(2026, 7, 15, 10, 0);
  final repo = InMemoryDairyRepository(clockProvider: () => currentClock);

  final primary = repo.createTenant(
    name: 'Sahyadri Mega Dairy Agro Feed',
    marathiName: 'सह्याद्री मेगा डेअरी अ‍ॅग्रो फीड',
    location: 'Baramati, Pune',
    phone: '9822000100',
    initialManagerName: 'Sanjay Deshmukh',
    initialManagerPhone: '9822000101',
    initialManagerEmail: 'sanjay@sahyadri.in',
    initialManagerPassword: 'Password@123',
  );
  final primaryMgr =
      repo.snapshot.managers.firstWhere((m) => m.tenantId == primary.id);

  // Add second manager (disabled) on primary tenant
  final disabledMgr = repo.addManager(
    tenantId: primary.id,
    fullName: 'Vikram Pawar',
    phone: '9822000102',
    email: 'vikram@sahyadri.in',
    password: 'Password@456',
  );
  repo.toggleManagerActive(disabledMgr.id);

  // Second dairy in 10-day muster mode for multi-tenant isolation verification
  final secondary = repo.createTenant(
    name: 'Godavari Krishi Dairy',
    marathiName: 'गोदावरी कृषी डेअरी',
    location: 'Kopargaon, Ahilyanagar',
    phone: '9822000200',
    initialManagerName: 'Amit Kale',
    initialManagerPhone: '9822000201',
    initialManagerEmail: 'amit@godavari.in',
    initialManagerPassword: 'Password@789',
  );
  repo.updateTenantSettings(
    tenantId: secondary.id,
    ownerOrManagerName: 'Amit Kale',
    contactNo: '9822000201',
    musterFrequency: MusterFrequency.days10,
  );
  repo.addFarmer(
    tenantId: secondary.id,
    name: 'Godavari Member One',
    marathiName: 'गोदावरी सभासद १',
    cattleGroupCode: 'M-1',
    phone: '9700000001',
  );

  // 12 feed items across all categories (including low-stock and multi-lot FIFO)
  const feedDefs = <(FeedType, String, String, FeedUnit, double, double, double, double)>[
    (FeedType.pellets, 'Indranil Gold Pellets', 'इंद्रनील गोल्ड पेंड', FeedUnit.bag50Kg, 50, 1650, 450, 40),
    (FeedType.pellets, 'Hira Super Feed', 'हिरा सुपर फीड', FeedUnit.bag50Kg, 50, 1520, 380, 35),
    (FeedType.pellets, 'Gokul Milk Booster', 'गोकुळ मिल्क बूस्टर', FeedUnit.bag25Kg, 25, 890, 260, 30),
    (FeedType.cottonseedCake, 'Saraki Pend Special', 'सरकी पेंड स्पेशल', FeedUnit.bag50Kg, 50, 1780, 300, 25),
    (FeedType.cottonseedCake, 'Khajur Cotton Cake', 'खजूर कॉटन केक', FeedUnit.bag50Kg, 50, 1620, 18, 25), // Low stock
    (FeedType.mineralMixture, 'Chelated Mineral Mix', 'चिलीटेड मिनरल मिक्स', FeedUnit.kg, 1, 120, 500, 60),
    (FeedType.mineralMixture, 'CalciGold Power', 'कॅल्सीगोल्ड पावडर', FeedUnit.bag25Kg, 25, 950, 12, 20), // Low stock
    (FeedType.bypassFat, 'EnergyMax Bypass Fat', 'एनर्जीमॅक्स बायपास फॅट', FeedUnit.kg, 1, 210, 420, 50),
    (FeedType.bypassFat, 'ProMilk Fat Plus', 'प्रोमिल्क फॅट प्लस', FeedUnit.kg, 1, 240, 22, 30), // Low stock
    (FeedType.fodderSilage, 'Maize Green Silage', 'मका हिरवा मुरघास', FeedUnit.ton, 1000, 6200, 90, 10),
    (FeedType.fodderSilage, 'Dry Sugarcane Tops', 'वाळलेले ऊस वाडे', FeedUnit.bag50Kg, 50, 340, 320, 30),
    (FeedType.pellets, 'Shree Balaji Dairy Mix', 'श्री बालाजी डेअरी मिक्स', FeedUnit.bag50Kg, 50, 1590, 290, 25),
  ];
  final feeds = <FeedItem>[];
  for (final d in feedDefs) {
    feeds.add(
      repo.addFeedItem(
        tenantId: primary.id,
        type: d.$1,
        nameEn: d.$2,
        nameMr: d.$3,
        unit: d.$4,
        unitWeightKg: d.$5,
        unitPrice: d.$6,
        initialStock: d.$7,
        lowStockThreshold: d.$8,
      ),
    );
  }
  // Restock first 2 feeds at new rates to create real FIFO multi-lot pricing
  repo.restockFeed(
    tenantId: primary.id,
    feedItemId: feeds[0].id,
    quantityToAdd: 200,
    newUnitPrice: 1750,
  );
  repo.restockFeed(
    tenantId: primary.id,
    feedItemId: feeds[1].id,
    quantityToAdd: 150,
    newUnitPrice: 1620,
  );

  // 60 realistic members (mix of short & longer names)
  const firstNames = [
    'Ramesh', 'Suresh', 'Mahesh', 'Dinesh', 'Ganesh', 'Rajesh', 'Vijay',
    'Ajay', 'Nitin', 'Prakash', 'Santosh', 'Sachin', 'Amol', 'Kiran', 'Sandip',
  ];
  const lastNames = ['Patil', 'Kale', 'Shinde', 'Deshmukh'];
  const mrFirst = [
    'रमेश', 'सुरेश', 'महेश', 'दिनेश', 'गणेश', 'राजेश', 'विजय',
    'अजय', 'नितीन', 'प्रकाश', 'संतोष', 'सचिन', 'अमोल', 'किरण', 'संदीप',
  ];
  const mrLast = ['पाटील', 'काळे', 'शिंदे', 'देशमुख'];

  final farmers = <FarmerAccount>[];
  for (var i = 0; i < 60; i++) {
    final fn = firstNames[i % firstNames.length];
    final ln = lastNames[(i ~/ firstNames.length) % lastNames.length];
    final mfn = mrFirst[i % mrFirst.length];
    final mln = mrLast[(i ~/ mrFirst.length) % mrLast.length];
    farmers.add(
      repo.addFarmer(
        tenantId: primary.id,
        name: '$fn $ln',
        marathiName: '$mfn $mln',
        cattleGroupCode: 'M-${i + 1}',
        phone: '98230${(10000 + i).toString()}',
      ),
    );
  }

  // Simulate 11 sequential 15-day muster cycles (Jul 2 -> Dec 2026)
  var issueCount = 0;
  var paymentCount = 0;
  var activeCycle = repo.snapshot.musterCycles
      .firstWhere((c) => c.tenantId == primary.id && c.status == MusterStatus.active);

  const modes = [PaymentMode.cash, PaymentMode.upi, PaymentMode.bankTransfer];
  for (var c = 0; c < 10; c++) {
    final cycleStart = activeCycle.startDate;
    final cycleDays = activeCycle.endDate.difference(cycleStart).inDays + 1;

    // Issue ~40 feed entries per cycle across rotating members
    for (var k = 0; k < 42; k++) {
      final farmer = farmers[(c * 7 + k * 3) % farmers.length];
      final feed = feeds[(c + k) % 4]; // Use well-stocked feeds with FIFO lots
      final qty = (k % 3) + 1.0;
      final dayOffset = k % cycleDays;
      final issueDate = cycleStart.add(Duration(days: dayOffset, hours: 8 + (k % 9)));
      repo.issueFeed(
        tenantId: primary.id,
        musterCycleId: activeCycle.id,
        farmerId: farmer.id,
        feedItemId: feed.id,
        quantity: qty,
        issuedDate: issueDate,
      );
      issueCount++;
    }

    // Record ~26 payments per cycle across rotating members
    for (var p = 0; p < 26; p++) {
      final farmer = farmers[(c * 5 + p * 2) % farmers.length];
      final amt = 1000.0 + ((p % 5) * 500.0);
      final dayOffset = (p * 2) % cycleDays;
      final payDate = cycleStart.add(Duration(days: dayOffset, hours: 14));
      repo.recordPayment(
        tenantId: primary.id,
        musterCycleId: activeCycle.id,
        farmerId: farmer.id,
        amount: amt,
        paymentDate: payDate,
        mode: modes[p % modes.length],
      );
      paymentCount++;
    }

    if (c < 9) {
      activeCycle = repo.settleAndStartNextMusterCycle(
        tenantId: primary.id,
        currentCycleId: activeCycle.id,
      );
      currentClock = activeCycle.endDate;
    }
  }

  return (
    repo: repo,
    primaryTenantId: primary.id,
    primaryManagerId: primaryMgr.id,
    secondaryTenantId: secondary.id,
    totalIssues: issueCount,
    totalPayments: paymentCount,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  test(
    'Bulk dataset integrity, FIFO pricing, PDF export (60 members), and backup/restore round-trip',
    () async {
      final seeded = _seedBulkData();
      final repo = seeded.repo;
      expect(seeded.totalIssues, 420);
      expect(seeded.totalPayments, 260);
      expect(
        repo.snapshot.farmers.where((f) => f.tenantId == seeded.primaryTenantId),
        hasLength(60),
      );
      expect(
        repo.snapshot.feedItems.where((f) => f.tenantId == seeded.primaryTenantId),
        hasLength(12),
      );
      expect(
        repo.snapshot.musterCycles.where((c) => c.tenantId == seeded.primaryTenantId),
        hasLength(10),
      );

      // Multi-tenant isolation: secondary dairy still has only 1 member and 0 issues
      expect(
        repo.snapshot.farmers.where((f) => f.tenantId == seeded.secondaryTenantId),
        hasLength(1),
      );
      expect(
        repo.snapshot.feedIssues.where((i) => i.tenantId == seeded.secondaryTenantId),
        isEmpty,
      );

      final prefs = _BulkPrefs(
        UserSession(
          isAuthenticated: true,
          loginRole: UserRole.manager,
          role: UserRole.manager,
          activeTenantId: seeded.primaryTenantId,
          activeManagerId: seeded.primaryManagerId,
        ),
      );
      final appState = AppState(
        repository: repo,
        preferences: prefs,
        authService: InMemoryAuthService(),
        clockProvider: () => DateTime(2026, 12, 10),
      );
      await appState.loadPreferences();

      // Custom Date-to-Date report over bulk data (60 members, cross-cycle)
      final customReport = appState.buildPeriodReport(
        periodType: ReportPeriodType.customRange,
        startDate: DateTime(2026, 9, 1),
        endDate: DateTime(2026, 11, 15),
      );
      expect(customReport.memberRows, hasLength(60));
      expect(customReport.totalFeedAmount, greaterThan(0));
      expect(customReport.totalPaymentsAmount, greaterThan(0));

      // Multi-page PDF export with all 60 members succeeds
      final pdfBytes = await PdfReportService.buildGroupReportPdf(
        tenant: appState.activeTenant,
        report: customReport,
        language: AppLanguage.english,
        strings: StringsProvider.of(AppLanguage.english),
      );
      expect(pdfBytes.length, greaterThan(4000));
      expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');

      // WhatsApp share text formats cleanly for 60 members
      final shareText = ShareService.buildPeriodReportText(
        tenant: appState.activeTenant,
        report: customReport,
        language: AppLanguage.english,
        strings: StringsProvider.of(AppLanguage.english),
      );
      expect(shareText, contains('M-60'));

      // Full backup export -> JSON encode/decode -> restore into clean repo
      final backupMap = repo.exportTenantBackupData(seeded.primaryTenantId);
      final jsonStr = jsonEncode(backupMap);
      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;

      final freshRepo = InMemoryDairyRepository(
        clockProvider: () => DateTime(2026, 12, 10),
      );
      final restored = freshRepo.restoreTenantBackupData(
        tenantId: seeded.primaryTenantId,
        backupMap: decoded,
      );
      expect(restored, isTrue);
      expect(
        freshRepo.snapshot.farmers.where((f) => f.tenantId == seeded.primaryTenantId),
        hasLength(60),
      );
      expect(
        freshRepo.snapshot.feedItems.where((f) => f.tenantId == seeded.primaryTenantId),
        hasLength(12),
      );
      expect(
        freshRepo.snapshot.feedIssues.where((i) => i.tenantId == seeded.primaryTenantId),
        hasLength(420),
      );
      expect(
        freshRepo.snapshot.payments.where((p) => p.tenantId == seeded.primaryTenantId),
        hasLength(260),
      );
    },
  );

  testWidgets(
    'Full manager workflow under bulk data (60 members, 12 feeds, 420 issues) on compact 360x800 and 430x932 screens with zero overflows',
    (tester) async {
      final seeded = _seedBulkData();

      for (final screenSize in const [Size(360, 800), Size(430, 932)]) {
        tester.view.physicalSize = screenSize;
        tester.view.devicePixelRatio = 1.0;

        final prefs = _BulkPrefs(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.manager,
            role: UserRole.manager,
            activeTenantId: seeded.primaryTenantId,
            activeManagerId: seeded.primaryManagerId,
          ),
        );
        final appState = AppState(
          repository: seeded.repo,
          preferences: prefs,
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2026, 12, 10),
        );
        await appState.loadPreferences();

        await tester.pumpWidget(
          DairyFeedApp(key: ValueKey(screenSize), appState: appState),
        );
        await tester.pumpAndSettle();

        // 1. Simplified Dashboard renders ONLY the 4 KPI cards (Feed Issued, Payments, Settled, Pending)
        expect(find.byKey(const Key('dashboard_total_issued_card')), findsOneWidget);
        expect(find.byKey(const Key('dashboard_payments_card')), findsOneWidget);
        expect(find.byKey(const Key('dashboard_settled_card')), findsOneWidget);
        expect(find.byKey(const Key('dashboard_pending_card')), findsOneWidget);
        expect(find.byKey(const Key('dashboard_feed_stock_card')), findsNothing);
        expect(find.text('Available Feed Stock'), findsNothing);
        expect(find.text('Recent Feed Ledger'), findsOneWidget);

        // 2. Feed Stock: 12 items, low stock summary = 3, history card present, search works, FIFO badge renders
        await tester.tap(find.text('Feed Stock'));
        await tester.pumpAndSettle();
        expect(find.text('Low Stock'), findsOneWidget);
        expect(find.byKey(const Key('feed_all_stock_history_card')), findsOneWidget);
        expect(find.text('3'), findsWidgets);
        await tester.enterText(
          find.byKey(const Key('feed_search_field')),
          'Indranil',
        );
        await tester.pumpAndSettle();
        expect(find.text('Indranil Gold Pellets'), findsOneWidget);
        expect(find.text('Stock Lots (Old → New Rate)'), findsOneWidget);
        await tester.enterText(find.byKey(const Key('feed_search_field')), '');
        await tester.pumpAndSettle();

        // 3. Members: 60 members lazy-scroll, search by ID M-45, open Profile, Date to Date
        await tester.tap(find.text('Members'));
        await tester.pumpAndSettle();
        expect(find.text('Dairy Members (60)'), findsOneWidget);
        await tester.enterText(find.byType(TextField).first, 'M-45');
        await tester.pump(const Duration(milliseconds: 250));
        await tester.pumpAndSettle();
        expect(find.textContaining('M-45 •'), findsOneWidget);
        await tester.tap(find.text('View Profile').first);
        await tester.pumpAndSettle();
        expect(find.text('Member Profile'), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // 4. Muster Billing: unified period selector, mini-dashboard, member search (60 -> 1), prev cycle
        await tester.tap(find.byType(NavigationDestination).at(3));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('muster_unified_period_btn')), findsOneWidget);
        expect(find.byKey(const Key('muster_mini_dashboard')), findsOneWidget);
        await tester.enterText(find.byType(TextField).first, 'M-49');
        await tester.pumpAndSettle();
        expect(find.textContaining('M-49 •'), findsOneWidget);
        await tester.enterText(find.byType(TextField).first, '');
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.byKey(const Key('muster_prev_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('muster_prev_btn')));
        await tester.pumpAndSettle();

        // 5. Reports: 2-tab clean UI, 60-member list, unified Date-to-Date dialog, Marathi & Dark mode
        await tester.tap(find.text('Reports'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reports_mode_switcher')), findsOneWidget);
        expect(find.text('Members (60)'), findsOneWidget);
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('picker_tab_custom_dates')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Last 30 Days'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('apply_date_range_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('reports_all_print_btn')), findsOneWidget);
        expect(find.byKey(const Key('reports_all_share_pdf_btn')), findsOneWidget);

        // Check Marathi + Dark mode on compact viewport
        await appState.toggleLanguage();
        await appState.toggleTheme();
        await tester.pumpAndSettle();

        // Check Dashboard in Marathi + Dark mode
        await tester.tap(find.byType(NavigationDestination).at(0));
        await tester.pumpAndSettle();
      }

      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
    },
  );
}

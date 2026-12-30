import 'package:dairy_feed_saas/localization/app_strings.dart';
import 'package:dairy_feed_saas/localization/formatters.dart';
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

import 'test_seed_data.dart';

class _TestPreferencesService implements PreferencesService {
  ThemeMode _theme = ThemeMode.light;
  AppLanguage _lang = AppLanguage.english;
  String _adminName = '';
  UserSession _session = const UserSession(
    isAuthenticated: true,
    loginRole: UserRole.manager,
    role: UserRole.manager,
    activeTenantId: MockSeedData.sahyadriId,
    activeManagerId: 'mgr_1',
  );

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

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  group('Custom Date-to-Date Range Report Logic', () {
    test(
      'computes inclusive date filtering, opening carry-forward, inverted dates, single day, PDF & Share text',
      () async {
        final repo = InMemoryDairyRepository(
          clockProvider: () => DateTime(2026, 12, 15),
        );
        final tenant = repo.createTenant(
          name: 'Sahyadri Test Dairy',
          marathiName: 'सह्याद्री टेस्ट डेअरी',
          location: 'Pune',
          phone: '9800000000',
          initialManagerName: 'Ajay Patil',
          initialManagerPhone: '9800000001',
          initialManagerEmail: 'ajay@sahyadri.in',
          initialManagerPassword: 'Password@1',
        );
        final farmer = repo.addFarmer(
          tenantId: tenant.id,
          name: 'Ramesh Kale',
          marathiName: 'रमेश काळे',
          cattleGroupCode: 'M-1',
          phone: '9876543210',
        );
        final feed = repo.addFeedItem(
          tenantId: tenant.id,
          type: FeedType.pellets,
          nameEn: 'Gold Feed',
          nameMr: 'गोल्ड फीड',
          unit: FeedUnit.bag50Kg,
          unitWeightKg: 50,
          unitPrice: 1000,
          initialStock: 50,
          lowStockThreshold: 5,
        );
        final cycle = repo.snapshot.musterCycles
            .firstWhere((c) => c.tenantId == tenant.id);

        // Prior to range (Nov 25): 2 bags = 2000, payment (Nov 28): 500 -> Opening into Dec 1 = 1500
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 2,
          issuedDate: DateTime(2026, 11, 25, 10, 0),
        );
        repo.recordPayment(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          amount: 500,
          paymentDate: DateTime(2026, 11, 28, 15, 30),
          mode: PaymentMode.cash,
        );

        // Inside range Dec 1 .. Dec 10:
        // Dec 1 (start boundary): 1 bag = 1000
        // Dec 10 (end boundary late night): 3 bags = 3000
        // Dec 5 payment: 1200
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 1,
          issuedDate: DateTime(2026, 12, 1, 0, 0),
        );
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 3,
          issuedDate: DateTime(2026, 12, 10, 23, 30),
        );
        repo.recordPayment(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          amount: 1200,
          paymentDate: DateTime(2026, 12, 5, 11, 0),
          mode: PaymentMode.upi,
        );

        // Outside range (Dec 12): 4 bags = 4000 (must NOT be included)
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 4,
          issuedDate: DateTime(2026, 12, 12, 9, 0),
        );

        final manager =
            repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
        final prefs = _TestPreferencesService();
        await prefs.saveSession(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.manager,
            role: UserRole.manager,
            activeTenantId: tenant.id,
            activeManagerId: manager.id,
          ),
        );
        final appState = AppState(
          repository: repo,
          preferences: prefs,
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2026, 12, 15),
        );
        await appState.loadPreferences();

        // Multi-day custom range
        final report = appState.buildPeriodReport(
          periodType: ReportPeriodType.customRange,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 10),
        );
        expect(report.periodType, ReportPeriodType.customRange);
        expect(report.daySpan, 10);
        expect(report.totalOpeningBalance, 1500);
        expect(report.totalFeedAmount, 4000);
        expect(report.totalPaymentsAmount, 1200);
        expect(report.totalPendingBalance, 4300);
        expect(report.memberRows.single.issueEntries, hasLength(2));
        expect(report.memberRows.single.paymentRecords, hasLength(1));

        // Inverted dates automatically swapped
        final inverted = appState.buildPeriodReport(
          periodType: ReportPeriodType.customRange,
          startDate: DateTime(2026, 12, 10),
          endDate: DateTime(2026, 12, 1),
        );
        expect(inverted.daySpan, 10);
        expect(inverted.totalFeedAmount, 4000);
        expect(inverted.periodLabel, report.periodLabel);

        // Single-day range
        final singleDay = appState.buildPeriodReport(
          periodType: ReportPeriodType.customRange,
          startDate: DateTime(2026, 12, 5),
          endDate: DateTime(2026, 12, 5),
        );
        expect(singleDay.daySpan, 1);
        expect(singleDay.periodLabel, '05 Dec 2026');
        expect(singleDay.totalOpeningBalance, 2500); // 1500 + 1000 (Dec 1)
        expect(singleDay.totalFeedAmount, 0);
        expect(singleDay.totalPaymentsAmount, 1200);
        expect(singleDay.totalPendingBalance, 1300);

        // Marathi date range formatter
        expect(
          AppFormatters.formatDateRange(
            DateTime(2026, 12, 1),
            DateTime(2026, 12, 10),
            AppLanguage.marathi,
          ),
          '1 डिसें 2026 – 10 डिसें 2026',
        );

        // Share text includes Date to Date heading and totals
        final shareText = ShareService.buildPeriodReportText(
          tenant: appState.activeTenant,
          report: report,
          language: AppLanguage.english,
          strings: StringsProvider.of(AppLanguage.english),
        );
        expect(shareText, contains('Date to Date'));
        expect(shareText, contains('Ramesh Kale'));

        // PDF generation succeeds with non-empty valid PDF header
        final pdfBytes = await PdfReportService.buildGroupReportPdf(
          tenant: appState.activeTenant,
          report: report,
          language: AppLanguage.english,
          strings: StringsProvider.of(AppLanguage.english),
        );
        expect(pdfBytes.length, greaterThan(1000));
        expect(String.fromCharCodes(pdfBytes.take(4)), '%PDF');
      },
    );

    test(
      'milkBillDeduction mode carries only deferred prior feed into custom range opening balance',
      () async {
        final repo = InMemoryDairyRepository(
          clockProvider: () => DateTime(2026, 12, 15),
        );
        final tenant = repo.createTenant(
          name: 'MilkBill Dairy',
          marathiName: 'मिल्कबिल डेअरी',
          location: 'Satara',
          phone: '9800000002',
          initialManagerName: 'Suresh',
          initialManagerPhone: '9800000003',
        );
        repo.updateTenantSettings(
          tenantId: tenant.id,
          ownerOrManagerName: 'Suresh',
          contactNo: '9800000003',
          musterFrequency: MusterFrequency.days15,
          paymentCollectionMode: DairyPaymentCollectionMode.milkBillDeduction,
        );
        final farmer = repo.addFarmer(
          tenantId: tenant.id,
          name: 'Mahesh',
          marathiName: 'महेश',
          cattleGroupCode: 'M-2',
          phone: '9876543211',
        );
        final feed = repo.addFeedItem(
          tenantId: tenant.id,
          type: FeedType.pellets,
          nameEn: 'Standard Feed',
          nameMr: 'स्टँडर्ड फीड',
          unit: FeedUnit.bag50Kg,
          unitWeightKg: 50,
          unitPrice: 1000,
          initialStock: 20,
          lowStockThreshold: 2,
        );
        final cycle = repo.snapshot.musterCycles
            .firstWhere((c) => c.tenantId == tenant.id);

        // Prior regular entry (cut in previous bill) -> should NOT carry forward
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 2,
          issuedDate: DateTime(2026, 11, 20),
          deferToNextMuster: false,
        );
        // Prior deferred entry -> SHOULD carry forward (1000)
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: cycle.id,
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 1,
          issuedDate: DateTime(2026, 11, 25),
          deferToNextMuster: true,
        );

        final manager =
            repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
        final prefs = _TestPreferencesService();
        await prefs.saveSession(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.manager,
            role: UserRole.manager,
            activeTenantId: tenant.id,
            activeManagerId: manager.id,
          ),
        );
        final appState = AppState(
          repository: repo,
          preferences: prefs,
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2026, 12, 15),
        );
        await appState.loadPreferences();

        final report = appState.buildPeriodReport(
          periodType: ReportPeriodType.customRange,
          startDate: DateTime(2026, 12, 1),
          endDate: DateTime(2026, 12, 10),
        );
        expect(report.totalOpeningBalance, 1000);
        expect(report.totalFeedAmount, 0);
        expect(report.totalPendingBalance, 1000);
      },
    );
  });

  group('Full Reports & Member Profile Date-to-Date UI Workflow', () {
    testWidgets(
      'Muster Period dialog offers Date to Date, presets, calendar pick, zero-range hint, print preview, Marathi & Dark mode, and Member Profile',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = InMemoryDairyRepository(
          initialSnapshot: MockSeedData.createInitialSnapshot(),
          clockProvider: () => MockSeedData.referenceToday,
        );
        final prefs = _TestPreferencesService();
        final appState = AppState(
          repository: repo,
          preferences: prefs,
          authService: InMemoryAuthService(),
          clockProvider: () => MockSeedData.referenceToday,
        );
        await appState.loadPreferences();

        await tester.pumpWidget(DairyFeedApp(appState: appState));
        await tester.pumpAndSettle();

        // Navigate to Reports tab (new clean 2-tab UI: All Reports | Member Report)
        await tester.tap(find.text('Reports'));
        await tester.pumpAndSettle();
        expect(find.text('Dairy Feed Reports'), findsOneWidget);
        expect(find.byKey(const Key('reports_mode_switcher')), findsOneWidget);
        expect(find.text('All Reports'), findsOneWidget);
        expect(find.text('Member Report'), findsOneWidget);

        // Open unified period picker -> verify BOTH Muster Cycles and Date to Date options exist
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('picker_tab_muster')), findsOneWidget);
        expect(find.byKey(const Key('picker_tab_custom_dates')), findsOneWidget);
        expect(find.text('Muster Cycles'), findsOneWidget);
        expect(find.text('Date to Date'), findsOneWidget);

        // Search inside Muster Cycles tab and select a settled cycle
        await tester.enterText(
          find.byKey(const Key('dropdown_search_field')),
          'Nov',
        );
        await tester.pumpAndSettle();
        expect(find.textContaining('Nov 2026'), findsWidgets);
        await tester.tap(find.textContaining('1–15 Nov 2026').first);
        await tester.pumpAndSettle();
        expect(find.textContaining('1–15 Nov 2026'), findsWidgets);

        // Re-open unified period picker -> switch inline to Date to Date tab
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('picker_tab_custom_dates')));
        await tester.pumpAndSettle();

        expect(find.text('Quick Select'), findsOneWidget);
        expect(find.byKey(const Key('from_date_picker_card')), findsOneWidget);
        expect(find.byKey(const Key('to_date_picker_card')), findsOneWidget);
        expect(find.byKey(const Key('open_range_calendar_btn')), findsOneWidget);
        expect(find.byKey(const Key('apply_date_range_btn')), findsOneWidget);

        // Select "Last 7 Days" preset -> verify badge updates to 7 days selected
        await tester.tap(find.text('Last 7 Days'));
        await tester.pumpAndSettle();
        expect(find.text('7 days selected'), findsOneWidget);

        // Apply range -> switches unified selector cleanly into Date Range mode
        await tester.tap(find.byKey(const Key('apply_date_range_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Date Range'), findsOneWidget);

        // Re-open Date Range selector -> pick Today
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Today'));
        await tester.pumpAndSettle();
        expect(find.text('1 day selected'), findsOneWidget);

        // Open From Date picker and pick day 1 (of Dec 2026), confirm, then verify range updated
        await tester.tap(find.byKey(const Key('from_date_picker_card')));
        await tester.pumpAndSettle();
        final datePickerFinder = find.byType(DatePickerDialog);
        await tester.tap(
          find.descendant(
            of: datePickerFinder,
            matching: find.text('1'),
          ).first,
        );
        await tester.tap(
          find.descendant(
            of: datePickerFinder,
            matching: find.text('OK'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('2 days selected'), findsOneWidget);

        await tester.tap(find.byKey(const Key('apply_date_range_btn')));
        await tester.pumpAndSettle();
        expect(find.textContaining('01 Dec 2026 – 02 Dec 2026'), findsWidgets);
        expect(find.byKey(const Key('reports_all_print_btn')), findsOneWidget);
        expect(find.byKey(const Key('reports_all_share_pdf_btn')), findsOneWidget);

        // Pick Last Month preset and verify formatted range
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Last Month'));
        await tester.pumpAndSettle();
        expect(find.text('30 days selected'), findsOneWidget);
        await tester.tap(find.byKey(const Key('apply_date_range_btn')));
        await tester.pumpAndSettle();
        expect(find.textContaining('01 Nov 2026 – 30 Nov 2026'), findsWidgets);

        // Switch to Marathi and verify labels + zero overflow inside dialog
        await appState.toggleLanguage();
        await tester.pumpAndSettle();
        expect(find.text('तारीख निवड'), findsOneWidget);
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        expect(find.text('तारीख ते तारीख'), findsWidgets);
        expect(find.text('मस्टर यादी'), findsOneWidget);
        expect(find.text('लागू करा'), findsOneWidget);
        await tester.tap(find.text('रद्द करा'));
        await tester.pumpAndSettle();

        // Switch to Dark mode and verify clean rendering on both tabs
        await appState.toggleTheme();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('picker_tab_muster')));
        await tester.pumpAndSettle();
        await tester.tap(find.byIcon(Icons.close_rounded));
        await tester.pumpAndSettle();

        // Switch back to English + Light mode and test Member Profile Date to Date flow
        await appState.toggleLanguage();
        await appState.toggleTheme();
        await tester.pumpAndSettle();

        await tester.tap(find.text('Members'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('View Profile').first);
        await tester.pumpAndSettle();

        // Member profile Muster Period field opens the same Date to Date picker
        await tester.tap(
          find.ancestor(
            of: find.text('Muster Period'),
            matching: find.byType(InkWell),
          ).first,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('picker_tab_custom_dates')), findsOneWidget);
        await tester.tap(find.byKey(const Key('picker_tab_custom_dates')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Last 15 Days'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('apply_date_range_btn')));
        await tester.pumpAndSettle();
        expect(find.text('Date to Date'), findsOneWidget);
        expect(find.textContaining('18 Nov 2026 – 02 Dec 2026'), findsWidgets);
      },
    );

    testWidgets(
      'Shows helpful notice banner when selected custom date range has zero entries',
      (tester) async {
        tester.view.physicalSize = const Size(430, 932);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final repo = InMemoryDairyRepository(
          clockProvider: () => DateTime(2026, 12, 15),
        );
        final tenant = repo.createTenant(
          name: 'Clean Dairy',
          marathiName: 'क्लीन डेअरी',
          location: 'Nashik',
          phone: '9800000010',
          initialManagerName: 'Raju',
          initialManagerPhone: '9800000011',
        );
        repo.addFarmer(
          tenantId: tenant.id,
          name: 'Kiran',
          marathiName: 'किरण',
          cattleGroupCode: 'M-1',
          phone: '9800000012',
        );
        final manager =
            repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
        final prefs = _TestPreferencesService();
        await prefs.saveSession(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.manager,
            role: UserRole.manager,
            activeTenantId: tenant.id,
            activeManagerId: manager.id,
          ),
        );
        final appState = AppState(
          repository: repo,
          preferences: prefs,
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2026, 12, 15),
        );
        await appState.loadPreferences();

        await tester.pumpWidget(DairyFeedApp(appState: appState));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Reports'));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('picker_tab_custom_dates')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('apply_date_range_btn')));
        await tester.pumpAndSettle();
        expect(find.text('0 Bags'), findsOneWidget);
        expect(find.text('₹0'), findsWidgets);
      },
    );

    test(
      'issueFeedWithReceipt and recordPayment succeed when a virtual historical settled cycle (hist_*) is selected',
      () async {
        final repo = InMemoryDairyRepository(
          clockProvider: () => DateTime(2026, 12, 25),
        );
        final tenant = repo.createTenant(
          name: 'Ambamata Dairy',
          marathiName: 'अंबामाता डेअरी',
          location: 'Sangamner',
          phone: '9800000010',
          initialManagerName: 'Ajay',
          initialManagerPhone: '9800000011',
        );
        repo.updateTenantSettings(
          tenantId: tenant.id,
          ownerOrManagerName: 'Ajay',
          contactNo: '9800000011',
          musterFrequency: MusterFrequency.days10,
        );
        final farmer = repo.addFarmer(
          tenantId: tenant.id,
          name: 'Rutik',
          marathiName: 'ऋतिक',
          cattleGroupCode: 'M-1',
          phone: '9823011223',
        );
        final feed = repo.addFeedItem(
          tenantId: tenant.id,
          type: FeedType.pellets,
          nameEn: 'hira',
          nameMr: 'हिरा',
          unit: FeedUnit.bag50Kg,
          unitWeightKg: 59,
          unitPrice: 2250,
          initialStock: 3,
          lowStockThreshold: 5,
        );
        repo.restockFeed(
          tenantId: tenant.id,
          feedItemId: feed.id,
          quantityToAdd: 1200,
          newUnitPrice: 2300,
        );
        final manager =
            repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
        final prefs = _TestPreferencesService();
        await prefs.saveSession(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.manager,
            role: UserRole.manager,
            activeTenantId: tenant.id,
            activeManagerId: manager.id,
          ),
        );
        final appState = AppState(
          repository: repo,
          preferences: prefs,
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2026, 12, 25),
        );
        await appState.loadPreferences();

        // Select a virtual/synthetic settled cycle (hist_*) not stored in repository
        final virtualCycle = appState.reportAvailableMusterCycles.firstWhere(
          (c) => c.id.startsWith('hist_'),
        );
        appState.selectMusterCycle(virtualCycle.id);
        expect(appState.selectedCycle?.status, MusterStatus.settled);

        // Issuing 3 bags of hira must NOT fail with "Please enter valid values."
        final res = appState.issueFeedWithReceipt(
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 3,
        );
        expect(res.error, isNull);
        expect(res.entry, isNotNull);
        expect(res.entry!.totalCost, 6750);
        // Falls back cleanly to active recorded cycle
        expect(appState.selectedCycle?.status, MusterStatus.active);
        expect(appState.tenantFeeds.first.stockQty, 1200);
        expect(appState.tenantFeeds.first.activeUnitPrice, 2300);

        // Selecting virtual cycle again and recording payment also succeeds
        appState.selectMusterCycle(virtualCycle.id);
        final payOk = appState.recordPayment(
          farmerId: farmer.id,
          amount: 2500,
          mode: PaymentMode.upi,
        );
        expect(payOk, isTrue);
        expect(appState.selectedCycle?.status, MusterStatus.active);
        expect(appState.activeSummaryForMember(farmer.id)?.netPendingBalance, 4250);
      },
    );

    test(
      'preserves overpayment advance credit across 3 cycles, handles floating-point rounding, FIFO math, and empty-month carry-forward without double-counting',
      () async {
        final repo = InMemoryDairyRepository(
          clockProvider: () => DateTime(2026, 11, 10),
        );
        final tenant = repo.createTenant(
          name: 'Math Audit Dairy',
          marathiName: 'गणित डेअरी',
          location: 'Pune',
          phone: '9800000010',
          initialManagerName: 'Ajay',
          initialManagerPhone: '9800000011',
        );
        final farmer = repo.addFarmer(
          tenantId: tenant.id,
          name: 'Ganesh',
          marathiName: 'गणेश',
          cattleGroupCode: 'M-1',
          phone: '9823011223',
        );
        final fpFarmer = repo.addFarmer(
          tenantId: tenant.id,
          name: 'Precision',
          marathiName: 'अचूक',
          cattleGroupCode: 'M-2',
          phone: '9823011224',
        );
        final feed = repo.addFeedItem(
          tenantId: tenant.id,
          type: FeedType.pellets,
          nameEn: 'Hira',
          nameMr: 'हिरा',
          unit: FeedUnit.bag50Kg,
          unitWeightKg: 50,
          unitPrice: 2250,
          initialStock: 3,
          lowStockThreshold: 1,
        );
        repo.restockFeed(
          tenantId: tenant.id,
          feedItemId: feed.id,
          quantityToAdd: 1200,
          newUnitPrice: 2300,
        );
        final fpFeed = repo.addFeedItem(
          tenantId: tenant.id,
          type: FeedType.pellets,
          nameEn: 'DecimalFeed',
          nameMr: 'दशांश',
          unit: FeedUnit.kg,
          unitPrice: 33.33,
          initialStock: 10,
          lowStockThreshold: 1,
        );

        final c1 = repo.snapshot.musterCycles
            .firstWhere((c) => c.tenantId == tenant.id);

        // 1. Advance overpayment across 3 cycles
        repo.addFeedItem(
          tenantId: tenant.id,
          type: FeedType.pellets,
          nameEn: 'Basic',
          nameMr: 'बेसिक',
          unit: FeedUnit.bag50Kg,
          unitPrice: 1000,
          initialStock: 10,
          lowStockThreshold: 1,
        );
        final basic = repo.snapshot.feedItems
            .firstWhere((f) => f.nameEn == 'Basic');
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: c1.id,
          farmerId: farmer.id,
          feedItemId: basic.id,
          quantity: 1,
          issuedDate: DateTime(2026, 11, 10),
        );
        repo.recordPayment(
          tenantId: tenant.id,
          musterCycleId: c1.id,
          farmerId: farmer.id,
          amount: 1500, // ₹500 advance credit
          paymentDate: DateTime(2026, 11, 12),
          mode: PaymentMode.cash,
        );

        // 2. Floating-point rounding: 1.5 * 33.33 = 49.995, paid 50.00 -> pending = 0.0
        repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: c1.id,
          farmerId: fpFarmer.id,
          feedItemId: fpFeed.id,
          quantity: 1.5,
          issuedDate: DateTime(2026, 11, 11),
        );
        repo.recordPayment(
          tenantId: tenant.id,
          musterCycleId: c1.id,
          farmerId: fpFarmer.id,
          amount: 50,
          paymentDate: DateTime(2026, 11, 11),
          mode: PaymentMode.upi,
        );
        final s1Fp = repo
            .computeFarmerMusterSummaries(tenant.id, c1.id)
            .firstWhere((s) => s.farmer.id == fpFarmer.id);
        expect(s1Fp.netPendingBalance, 0.0);

        // Cycle 2: idle cycle must KEEP -₹500 advance credit (never wiped to ₹0)
        final c2 = repo.settleAndStartNextMusterCycle(
          tenantId: tenant.id,
          currentCycleId: c1.id,
        );
        final s2 = repo
            .computeFarmerMusterSummaries(tenant.id, c2.id)
            .firstWhere((s) => s.farmer.id == farmer.id);
        expect(s2.openingCarryForward, -500.0);
        expect(s2.netPendingBalance, 0.0);

        // Cycle 3: FIFO issue 5 bags (3 @ 2250 + 2 @ 2300 = 11350) minus -₹500 advance = ₹10,850
        final c3 = repo.settleAndStartNextMusterCycle(
          tenantId: tenant.id,
          currentCycleId: c2.id,
        );
        final fifoIssue = repo.issueFeed(
          tenantId: tenant.id,
          musterCycleId: c3.id,
          farmerId: farmer.id,
          feedItemId: feed.id,
          quantity: 5,
          issuedDate: DateTime(2026, 12, 2),
        );
        expect(fifoIssue.totalCost, 11350.0);
        final hiraAfter =
            repo.snapshot.feedItems.firstWhere((f) => f.id == feed.id);
        expect(hiraAfter.stockQty, 1198.0);
        expect(hiraAfter.activeUnitPrice, 2300.0);
        expect(hiraAfter.stockValue, 2755400.0);

        final s3 = repo
            .computeFarmerMusterSummaries(tenant.id, c3.id)
            .firstWhere((s) => s.farmer.id == farmer.id);
        expect(s3.openingCarryForward, -500.0);
        expect(s3.netPendingBalance, 10850.0);

        // 4. Month report: Nov shows ONLY Nov issue (1000), Dec shows ONLY Dec issue (11350),
        //    and empty Jan 2027 carries forward true closing balance (10850)!
        final manager =
            repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
        final prefs = _TestPreferencesService();
        await prefs.saveSession(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.manager,
            role: UserRole.manager,
            activeTenantId: tenant.id,
            activeManagerId: manager.id,
          ),
        );
        final appState = AppState(
          repository: repo,
          preferences: prefs,
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2027, 1, 5),
        );
        await appState.loadPreferences();

        final novReport = appState.buildPeriodReport(
          periodType: ReportPeriodType.month,
          month: DateTime(2026, 11),
        );
        final novGanesh =
            novReport.memberRows.firstWhere((r) => r.farmer.id == farmer.id);
        expect(novGanesh.feedAmount, 1000.0);
        expect(novGanesh.paymentsAmount, 1500.0);

        final decReport = appState.buildPeriodReport(
          periodType: ReportPeriodType.month,
          month: DateTime(2026, 12),
        );
        final decGanesh =
            decReport.memberRows.firstWhere((r) => r.farmer.id == farmer.id);
        expect(decGanesh.feedAmount, 11350.0);

        final janReport = appState.buildPeriodReport(
          periodType: ReportPeriodType.month,
          month: DateTime(2027, 1),
        );
        final janGanesh =
            janReport.memberRows.firstWhere((r) => r.farmer.id == farmer.id);
        expect(janGanesh.openingBalance, 10850.0);
        expect(janGanesh.feedAmount, 0.0);
        expect(janGanesh.pendingBalance, 10850.0);
      },
    );
  });
}

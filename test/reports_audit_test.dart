import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/reports_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/pdf_report_service.dart';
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

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  testWidgets(
      'ReportsScreen verifies All Reports math, Opening Carry Forward, Member Report partial/settled/pending badges, Previous Settled Reports preview, Dairy Code, and 320x640 EN/MR layout',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30, 12, 0);
    final repo = InMemoryDairyRepository(clockProvider: () => today);
    final tenant = repo.createTenant(
      name: 'Report Audit Dairy',
      marathiName: 'अहवाल ऑडिट डेअरी',
      location: 'Sangamner',
      phone: '9876543210',
      initialManagerName: 'Rutik',
      initialManagerPhone: '9876543210',
      initialManagerEmail: 'rutik@test.com',
      initialManagerPassword: 'Password@123',
    );
    repo.updateTenantSettings(
      tenantId: tenant.id,
      dairyCode: 'DR-09',
      ownerOrManagerName: 'Rutik',
      contactNo: '9876543210',
      musterFrequency: MusterFrequency.days15,
    );
    final manager =
        repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
    final m1 = repo.addFarmer(
      tenantId: tenant.id,
      name: 'Ramesh Patil',
      marathiName: 'रमेश पाटील',
      cattleGroupCode: 'M-1',
      phone: '9800000001',
    );
    final m2 = repo.addFarmer(
      tenantId: tenant.id,
      name: 'Suresh Deshmukh',
      marathiName: 'सुरेश देशमुख',
      cattleGroupCode: 'M-2',
      phone: '9800000002',
    );
    final feed = repo.addFeedItem(
      tenantId: tenant.id,
      type: FeedType.pellets,
      nameEn: 'Gold Feed',
      nameMr: 'गोल्ड फीड',
      unit: FeedUnit.bag50Kg,
      unitPrice: 2000,
      initialStock: 100,
      lowStockThreshold: 10,
    );
    final cycle = repo.snapshot.musterCycles.firstWhere(
      (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
    );

    // Earlier issue (Dec 10) -> carried forward as Opening Balance into custom range Dec 16-31
    repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: m1.id,
      feedItemId: feed.id,
      quantity: 2,
      issuedDate: DateTime(2026, 12, 10, 9, 0),
    );
    // Current period issues (Dec 18 & Dec 20)
    final i1 = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: m1.id,
      feedItemId: feed.id,
      quantity: 3,
      issuedDate: DateTime(2026, 12, 18, 9, 0),
    );
    final i2 = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: m2.id,
      feedItemId: feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 20, 9, 0),
    );

    // Settle 1 of 3 bags for m1 (Partial!) and 1 of 1 bag for m2 (Settled!)
    final rec = repo.recordMusterSettlement(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      periodLabel: '16–31 Dec 2026',
      startDate: DateTime(2026, 12, 16),
      endDate: DateTime(2026, 12, 31),
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: [
        MusterSettlementMemberLine(
          farmerId: m1.id,
          farmerNameEn: m1.name,
          farmerNameMr: m1.marathiName,
          memberCode: m1.cattleGroupCode,
          totalBags: 3,
          totalAmount: 6000,
          cutBags: 1,
          cutAmount: 2000,
          pendingBags: 2,
          pendingAmount: 4000,
          selectedIssueCuts: {i1.id: 1},
        ),
        MusterSettlementMemberLine(
          farmerId: m2.id,
          farmerNameEn: m2.name,
          farmerNameMr: m2.marathiName,
          memberCode: m2.cattleGroupCode,
          totalBags: 1,
          totalAmount: 2000,
          cutBags: 1,
          cutAmount: 2000,
          pendingBags: 0,
          pendingAmount: 0,
          selectedIssueCuts: {i2.id: 1},
        ),
      ],
    );

    final appState = AppState(
      repository: repo,
      preferences: _TestPrefs(
        UserSession(
          isAuthenticated: true,
          loginRole: UserRole.manager,
          role: UserRole.manager,
          activeTenantId: tenant.id,
          activeManagerId: manager.id,
        ),
      ),
      authService: InMemoryAuthService(),
      clockProvider: () => today,
    );
    await appState.loadPreferences();

    // Verify exact mathematical invariant on custom date range Dec 16..31:
    // Opening (Dec 10) = ₹4,000; Feed (Dec 18 + Dec 20) = ₹8,000; Paid = ₹4,000; Remaining = ₹8,000
    final rangeReport = appState.buildPeriodReport(
      periodType: ReportPeriodType.customRange,
      startDate: DateTime(2026, 12, 16),
      endDate: DateTime(2026, 12, 31),
    );
    expect(rangeReport.totalOpeningBalance, closeTo(4000, 1e-2));
    expect(rangeReport.totalFeedAmount, closeTo(8000, 1e-2));
    expect(rangeReport.totalPaymentsAmount, closeTo(4000, 1e-2));
    expect(rangeReport.totalPendingBalance, closeTo(8000, 1e-2));

    // Render ReportsScreen on 360x800
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appState,
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Scaffold(body: ReportsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Dairy Code badge visible
    expect(find.text('Code: DR-09'), findsOneWidget);
    // All Reports shows active cycle total: 6 bags (₹12,000), Paid ₹4,000, Remaining ₹8,000
    expect(find.text('6 Bags'), findsOneWidget);
    expect(find.text('₹12,000'), findsOneWidget);
    expect(find.text('₹4,000'), findsOneWidget);
    expect(find.text('₹8,000'), findsWidgets);

    // Switch to custom range Dec 16..31 -> Opening Carry Forward caption appears
    await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Date to Date'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('apply_date_range_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Opening Carry Forward: ₹4,000'), findsOneWidget);

    // Previous Settled Reports opens read-only preview with Dairy Code
    final prevTile = find.byKey(Key('previous_report_${rec.id}'));
    await tester.scrollUntilVisible(
      prevTile,
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(prevTile);
    await tester.pumpAndSettle();
    expect(find.text('Saved Settlement Report'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(Dialog),
        matching: find.textContaining('Code: DR-09'),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    // Switch to Member Report -> m1 shows 1/3 Settled partial badge + Opening Carry Forward
    await tester.scrollUntilVisible(
      find.text('Member Report'),
      -250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Member Report'));
    await tester.pumpAndSettle();
    expect(find.text('1/3 Settled'), findsOneWidget);
    expect(find.text('Opening Carry Forward: ₹4,000'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Switch to Marathi on compact 320x640 -> zero overflow
    tester.view.physicalSize = const Size(320, 640);
    await appState.toggleLanguage();
    await tester.pumpAndSettle();
    expect(find.text('कोड: DR-09'), findsOneWidget);
    expect(find.text('1/3 सेटल'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // All PDF exports succeed with Dairy Code
    final allPdf = await PdfReportService.buildGroupReportPdf(
      tenant: appState.activeTenant,
      report: rangeReport,
      language: AppLanguage.english,
      strings: appState.strings,
      layout: ReportPrintLayout.a4Portrait,
    );
    final memberPdf = await PdfReportService.buildMemberReportPdfBytes(
      tenant: appState.activeTenant,
      farmer: m1,
      periodLabel: rangeReport.periodLabel,
      entries: rangeReport.memberRows.firstWhere((r) => r.farmer.id == m1.id).issueEntries,
      totalPaid: 2000,
      remainingBalance: 8000,
    );
    final settlePdf = await PdfReportService.buildSettlementPdfBytes(
      tenant: appState.activeTenant,
      record: rec,
    );
    expect(allPdf, isNotEmpty);
    expect(memberPdf, isNotEmpty);
    expect(settlePdf, isNotEmpty);
  });
}

import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/manager_settings_screen.dart';
import 'package:dairy_feed_saas/screens/reports_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/pdf_report_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _Prefs implements PreferencesService {
  _Prefs(this._session);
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

  test('DairyTenant dairyCode serializes cleanly and stays backwards compatible', () {
    final today = DateTime(2026, 12, 30);
    final repo = InMemoryDairyRepository(clockProvider: () => today);
    final tenant = repo.createTenant(
      name: 'Test Dairy',
      marathiName: 'टेस्ट डेअरी',
      location: 'Sangamner',
      phone: '9876543210',
      initialManagerName: 'Rutik',
      initialManagerPhone: '9876543210',
    );
    expect(tenant.dairyCode, '');
    expect(tenant.toMap().containsKey('dairyCode'), isFalse);

    final legacyRestored = DairyTenant.fromMap(tenant.toMap());
    expect(legacyRestored.dairyCode, '');

    final withCode = tenant.copyWith(dairyCode: 'D-402');
    expect(withCode.toMap()['dairyCode'], 'D-402');
    expect(DairyTenant.fromMap(withCode.toMap()).dairyCode, 'D-402');
  });

  testWidgets('Settings saves Dairy Code and Reports + Share + PDFs show it',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final today = DateTime(2026, 12, 30);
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
      name: 'Ramesh',
      marathiName: 'रमेश',
      cattleGroupCode: 'M-1',
      phone: '9800000001',
    );
    final feed = repo.addFeedItem(
      tenantId: tenant.id,
      type: FeedType.pellets,
      nameEn: 'Gold Feed',
      nameMr: 'गोल्ड फीड',
      unit: FeedUnit.bag50Kg,
      unitPrice: 2000,
      initialStock: 50,
      lowStockThreshold: 10,
    );
    final cycle = repo.snapshot.musterCycles.firstWhere(
      (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
    );
    final entry = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: farmer.id,
      feedItemId: feed.id,
      quantity: 2,
      issuedDate: today,
    );

    final appState = AppState(
      repository: repo,
      preferences: _Prefs(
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

    // 1. Open Reports before code is set -> badge hidden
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
    expect(find.byKey(const Key('reports_dairy_code_badge')), findsNothing);

    // 2. Open Settings -> enter Dairy Code -> Save Settings
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appState,
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const ManagerSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final codeField = find.byKey(const Key('settings_dairy_code_field'));
    await tester.ensureVisible(codeField);
    await tester.pumpAndSettle();
    await tester.enterText(codeField, '  D-402  ');
    await tester.pumpAndSettle();
    final saveBtn = find.text('Save Settings');
    await tester.dragUntilVisible(
      saveBtn,
      find.byType(ListView).first,
      const Offset(0, -300),
    );
    await tester.pumpAndSettle();
    await tester.tap(saveBtn);
    await tester.pumpAndSettle();
    expect(appState.activeTenant?.dairyCode, 'D-402');

    // 3. Reports shows Code: D-402 (EN) and कोड: D-402 (MR) with zero overflow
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
    expect(find.byKey(const Key('reports_dairy_code_badge')), findsOneWidget);
    expect(find.text('Code: D-402'), findsOneWidget);

    await appState.toggleLanguage();
    await tester.pumpAndSettle();
    expect(find.text('कोड: D-402'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // 4. Share text & all 4 PDFs build cleanly with Dairy Code
    await appState.toggleLanguage();
    final report = appState.buildPeriodReport(
      periodType: ReportPeriodType.muster,
      cycleId: cycle.id,
    );
    final receiptText = ShareService.buildFeedSaleReceiptText(
      tenant: appState.activeTenant,
      member: farmer,
      entry: entry,
      updatedPendingBalance: entry.totalCost,
      language: AppLanguage.english,
      strings: appState.strings,
    );
    final groupText = ShareService.buildPeriodReportText(
      tenant: appState.activeTenant,
      report: report,
      language: AppLanguage.english,
      strings: appState.strings,
    );
    expect(receiptText, contains('Code: D-402'));
    expect(groupText, contains('Code: D-402'));

    final a4Bytes = await PdfReportService.buildGroupReportPdf(
      tenant: appState.activeTenant,
      report: report,
      language: AppLanguage.english,
      strings: appState.strings,
      layout: ReportPrintLayout.a4Portrait,
    );
    final thermalBytes = await PdfReportService.buildGroupReportPdf(
      tenant: appState.activeTenant,
      report: report,
      language: AppLanguage.english,
      strings: appState.strings,
      layout: ReportPrintLayout.thermal80mm,
    );
    final memberBytes = await PdfReportService.buildMemberReportPdfBytes(
      tenant: appState.activeTenant,
      farmer: farmer,
      periodLabel: report.periodLabel,
      entries: [entry],
      totalPaid: 0,
      remainingBalance: entry.totalCost,
    );
    final settleRec = repo.recordMusterSettlement(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      periodLabel: report.periodLabel,
      startDate: cycle.startDate,
      endDate: cycle.endDate,
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: const [],
    );
    final settleBytes = await PdfReportService.buildSettlementPdfBytes(
      tenant: appState.activeTenant,
      record: settleRec,
    );
    expect(a4Bytes, isNotEmpty);
    expect(thermalBytes, isNotEmpty);
    expect(memberBytes, isNotEmpty);
    expect(settleBytes, isNotEmpty);
  });
}

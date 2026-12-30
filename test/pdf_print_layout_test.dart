import 'dart:convert';

import 'package:dairy_feed_saas/localization/app_strings.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/reports_screen.dart';
import 'package:dairy_feed_saas/services/pdf_report_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';

class _MemPrefs implements PreferencesService {
  UserSession _session = const UserSession(
    role: UserRole.manager,
    activeTenantId: '',
  );
  @override
  Future<String> loadAdminName() async => '';
  @override
  Future<AppLanguage> loadLanguage() async => AppLanguage.english;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<ThemeMode> loadThemeMode() async => ThemeMode.light;
  @override
  Future<AppThemePreset> loadThemePreset() async => AppThemePreset.skyBlue;
  @override
  Future<void> saveAdminName(String name) async {}
  @override
  Future<void> saveLanguage(AppLanguage language) async {}
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async {}
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async {}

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

  test('PdfReportService switches automatically between 80mm Thermal, A4 Portrait, and A4 Landscape', () async {
    final repo = InMemoryDairyRepository(
      clockProvider: () => DateTime(2026, 12, 25),
    );
    final tenant = repo.createTenant(
      name: 'Ambamata Sahakari Dudh',
      marathiName: 'अंबामाता सहकारी दूध',
      location: 'Mirzapur, Sangamner',
      phone: '9800000000',
      initialManagerName: 'Ajay',
      initialManagerPhone: '9800000001',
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
      nameEn: 'Gold Feed',
      nameMr: 'गोल्ड फीड',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 2250,
      initialStock: 20,
      lowStockThreshold: 5,
    );
    final cycle =
        repo.snapshot.musterCycles.firstWhere((c) => c.tenantId == tenant.id);
    final issue = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: farmer.id,
      feedItemId: feed.id,
      quantity: 5,
      issuedDate: DateTime(2026, 12, 25),
    );

    final report = PeriodReportData(
      periodType: ReportPeriodType.muster,
      periodLabel: '16-31 Dec 2026',
      totalOpeningBalance: 0,
      totalFeedAmount: 11250,
      totalPaymentsAmount: 0,
      totalPendingBalance: 11250,
      memberRows: [
        MemberReportRow(
          farmer: farmer,
          openingBalance: 0,
          feedAmount: 11250,
          paymentsAmount: 0,
          pendingBalance: 11250,
          issueEntries: [issue],
          paymentRecords: const [],
        ),
      ],
    );

    final strings = StringsProvider.of(AppLanguage.english);
    final thermalFormat = PdfPageFormat(
      72.1 * PdfPageFormat.mm,
      297 * PdfPageFormat.mm,
    );

    expect(
      PdfReportService.shouldUseThermalLayout(
        layout: ReportPrintLayout.auto,
        pageFormat: thermalFormat,
      ),
      isTrue,
    );
    expect(
      PdfReportService.shouldUseThermalLayout(
        layout: ReportPrintLayout.auto,
        pageFormat: PdfPageFormat.a4.landscape,
      ),
      isFalse,
    );

    // Thermal 80mm PDF auto-detected from RETSOL RTP82 72.1mm width
    final thermalBytes = await PdfReportService.buildGroupReportPdf(
      tenant: tenant,
      report: report,
      language: AppLanguage.english,
      strings: strings,
      pageFormat: thermalFormat,
      layout: ReportPrintLayout.auto,
    );
    expect(thermalBytes.length, greaterThan(500));
    final thermalHeader = ascii.decode(thermalBytes.take(5).toList());
    expect(thermalHeader, '%PDF-');

    // Explicit A4 Portrait & Landscape
    final portraitBytes = await PdfReportService.buildGroupReportPdf(
      tenant: tenant,
      report: report,
      language: AppLanguage.english,
      strings: strings,
      layout: ReportPrintLayout.a4Portrait,
    );
    expect(portraitBytes.length, greaterThan(500));

    final landscapeBytes = await PdfReportService.buildGroupReportPdf(
      tenant: tenant,
      report: report,
      language: AppLanguage.english,
      strings: strings,
      layout: ReportPrintLayout.a4Landscape,
    );
    expect(landscapeBytes.length, greaterThan(500));
  });

  testWidgets('ReportsScreen shows clean A4 Print & Share PDF actions without overflow on 360x800', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = InMemoryDairyRepository(
      clockProvider: () => DateTime(2026, 12, 25),
    );
    final tenant = repo.createTenant(
      name: 'Ambamata Sahakari Dudh',
      marathiName: 'अंबामाता सहकारी दूध',
      location: 'Mirzapur, Sangamner',
      phone: '9800000000',
      initialManagerName: 'Ajay',
      initialManagerPhone: '9800000001',
    );
    final appState = AppState(
      repository: repo,
      preferences: _MemPrefs(),
      clockProvider: () => DateTime(2026, 12, 25),
    );
    await appState.loadPreferences();
    await appState.switchToManagerTenant(tenant.id);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: appState,
        child: const MaterialApp(
          home: Scaffold(body: ReportsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('reports_mode_switcher')), findsOneWidget);
    expect(find.byKey(const Key('reports_all_print_btn')), findsOneWidget);
    expect(find.byKey(const Key('reports_all_share_pdf_btn')), findsOneWidget);
    expect(find.text('Print A4'), findsOneWidget);
    expect(find.text('Share PDF'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

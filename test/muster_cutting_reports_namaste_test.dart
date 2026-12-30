import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/app_shell.dart';
import 'package:dairy_feed_saas/screens/muster_billing_screen.dart';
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
  UserSession _session;
  AppLanguage _lang = AppLanguage.english;
  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;

  @override
  Future<AppLanguage> loadLanguage() async => _lang;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<ThemeMode> loadThemeMode() async => _theme;
  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;
  @override
  Future<String> loadAdminName() async => '';
  @override
  Future<bool> loadAppLockEnabled() async => false;
  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;
  @override
  Future<void> saveAdminName(String name) async {}
  @override
  Future<void> saveAppLockEnabled(bool enabled) async {}
}

Future<
    ({
      InMemoryDairyRepository repo,
      AppState appState,
      _TestPrefs prefs,
      DairyTenant tenant,
      ManagerProfile mgr,
      MusterCycle cycle,
      FarmerAccount f1,
      FarmerAccount f2,
      FeedItem feed,
    })> _seed() async {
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
    initialManagerPassword: 'OldPassword@123',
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
    unitPrice: 1500,
    initialStock: 2,
    lowStockThreshold: 1,
  );
  // Add newer lot at 1800 -> FIFO: first 2 @ 1500, next 5 @ 1800
  repo.restockFeed(
    tenantId: tenant.id,
    feedItemId: feed.id,
    quantityToAdd: 5,
    newUnitPrice: 1800,
  );
  final f1 = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Ramesh',
    marathiName: 'रमेश',
    cattleGroupCode: 'M-1',
    phone: '9800000001',
  );
  final f2 = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Suresh',
    marathiName: 'सुरेश',
    cattleGroupCode: 'M-2',
    phone: '9800000002',
  );

  // f1 takes 2 bags @ 1500 (3000) then 1 bag @ 1800 (1800) => 3 bags, ₹4,800
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: f1.id,
    feedItemId: feed.id,
    quantity: 2,
    issuedDate: DateTime(2026, 12, 16),
  );
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: f1.id,
    feedItemId: feed.id,
    quantity: 1,
    issuedDate: DateTime(2026, 12, 18),
  );
  // f2 takes 1 bag @ 1800
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: f2.id,
    feedItemId: feed.id,
    quantity: 1,
    issuedDate: DateTime(2026, 12, 19),
  );

  final prefs = _TestPrefs(
    UserSession(
      isAuthenticated: true,
      loginRole: UserRole.manager,
      role: UserRole.manager,
      activeTenantId: tenant.id,
      activeManagerId: mgr.id,
      sessionPasswordVersion: mgr.passwordVersion,
    ),
  );
  final appState = AppState(
    repository: repo,
    preferences: prefs,
    authService: InMemoryAuthService(),
    clockProvider: () => today,
  );
  await appState.loadPreferences();
  return (
    repo: repo,
    appState: appState,
    prefs: prefs,
    tenant: tenant,
    mgr: mgr,
    cycle: cycle,
    f1: f1,
    f2: f2,
    feed: feed,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  group('Muster Bag/Money Cutting, Reports (All/Member), A4 PDF & Namaste', () {
    test('session stays logged in until password changes, then invalidates cleanly', () async {
      final s = await _seed();
      expect(s.appState.isAuthenticated, isTrue);

      // Reload without changing password -> stays logged in!
      final reloaded = AppState(
        repository: s.repo,
        preferences: s.prefs,
        authService: InMemoryAuthService(),
      );
      await reloaded.loadPreferences();
      expect(reloaded.isAuthenticated, isTrue);

      // Change manager password -> passwordVersion bumps -> old session invalidated!
      s.repo.updateManager(
        managerId: s.mgr.id,
        fullName: s.mgr.fullName,
        phone: s.mgr.phone,
        email: s.mgr.email,
        password: 'NewPassword@456',
      );
      final afterPwdChange = AppState(
        repository: s.repo,
        preferences: s.prefs,
        authService: InMemoryAuthService(),
      );
      await afterPwdChange.loadPreferences();
      expect(afterPwdChange.isAuthenticated, isFalse);
    });

    test('repository rejects cutting more bags than available and generates valid A4 PDFs', () async {
      final s = await _seed();
      expect(
        () => s.repo.recordMusterSettlement(
          tenantId: s.tenant.id,
          musterCycleId: s.cycle.id,
          periodLabel: '16–31 Dec 2026',
          startDate: DateTime(2026, 12, 16),
          endDate: DateTime(2026, 12, 31),
          cuttingMode: MusterCuttingMode.bagWise,
          paymentMode: PaymentMode.adjustment,
          memberLines: [
            MusterSettlementMemberLine(
              farmerId: s.f1.id,
              farmerNameEn: s.f1.name,
              farmerNameMr: s.f1.marathiName,
              memberCode: s.f1.cattleGroupCode,
              totalBags: 3,
              totalAmount: 4800,
              cutBags: 5, // exceeds 3!
              cutAmount: 8000,
              pendingBags: 0,
              pendingAmount: 0,
            ),
          ],
        ),
        throwsArgumentError,
      );

      final saved = s.appState.recordMusterSettlement(
        periodLabel: '16–31 Dec 2026',
        startDate: DateTime(2026, 12, 16),
        endDate: DateTime(2026, 12, 31),
        cuttingMode: MusterCuttingMode.bagWise,
        paymentMode: PaymentMode.adjustment,
        memberLines: [
          MusterSettlementMemberLine(
            farmerId: s.f1.id,
            farmerNameEn: s.f1.name,
            farmerNameMr: s.f1.marathiName,
            memberCode: s.f1.cattleGroupCode,
            totalBags: 3,
            totalAmount: 4800,
            cutBags: 2,
            cutAmount: 3000,
            pendingBags: 1,
            pendingAmount: 1800,
          ),
        ],
      )!;
      expect(saved.totalCutAmount, 3000);
      expect(saved.totalPendingAmount, 1800);

      // Oldest 2-bag entry is fully settled, newer 1-bag entry remains Pending!
      final f1Issues = s.repo.snapshot.feedIssues
          .where((i) => i.farmerId == s.f1.id)
          .toList()
        ..sort((a, b) => a.issuedDate.compareTo(b.issuedDate));
      expect(f1Issues.first.isFullySettled, isTrue);
      expect(f1Issues.last.isFullySettled, isFalse);

      // Verify both new A4 PDFs render valid bytes
      final stlPdf = await PdfReportService.buildSettlementPdfBytes(
        tenant: s.appState.activeTenant,
        record: saved,
      );
      expect(stlPdf.length, greaterThan(500));
      expect(String.fromCharCodes(stlPdf.take(4)), '%PDF');

      final memPdf = await PdfReportService.buildMemberReportPdfBytes(
        tenant: s.appState.activeTenant,
        farmer: s.f1,
        periodLabel: '16–31 Dec 2026',
        entries: f1Issues,
        totalPaid: 3000,
        remainingBalance: 1800,
      );
      expect(memPdf.length, greaterThan(500));
      expect(String.fromCharCodes(memPdf.take(4)), '%PDF');
    });

    test('money-wise cutting settles oldest bags proportionally and preserves exact remaining balance', () async {
      final s = await _seed();
      final saved = s.appState.recordMusterSettlement(
        periodLabel: '16–31 Dec 2026',
        startDate: DateTime(2026, 12, 16),
        endDate: DateTime(2026, 12, 31),
        cuttingMode: MusterCuttingMode.moneyWise,
        paymentMode: PaymentMode.adjustment,
        memberLines: [
          MusterSettlementMemberLine(
            farmerId: s.f1.id,
            farmerNameEn: s.f1.name,
            farmerNameMr: s.f1.marathiName,
            memberCode: s.f1.cattleGroupCode,
            totalBags: 3,
            totalAmount: 4800,
            cutBags: 1.33,
            cutAmount: 2000,
            pendingBags: 1.67,
            pendingAmount: 2800,
          ),
        ],
      )!;
      expect(saved.cuttingMode, MusterCuttingMode.moneyWise);
      final f1Issues = s.repo.snapshot.feedIssues
          .where((i) => i.farmerId == s.f1.id)
          .toList()
        ..sort((a, b) => a.issuedDate.compareTo(b.issuedDate));
      expect(f1Issues.first.isPartiallySettled, isTrue);
      expect(f1Issues.first.remainingUnsettledAmount, closeTo(1000, 1e-2));
      expect(f1Issues.last.remainingUnsettledAmount, closeTo(1800, 1e-2));
    });

    testWidgets('Namaste splash renders and auto-transitions cleanly into AppShell', (tester) async {
      final s = await _seed();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: s.appState,
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const AppShell(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const Key('namaste_welcome_screen')), findsOneWidget);
      expect(find.text('Namaste'), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('namaste_welcome_screen')), findsNothing);
    });

    testWidgets('Muster bag-wise cutting clamps input, requires confirm tick, saves report, and shows in Reports (All & Member) on 360x800', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final s = await _seed();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: s.appState,
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const Scaffold(body: MusterBillingScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Mini-dashboard shows 4 Bags / ₹6,600 initially
      expect(find.byKey(const Key('muster_mini_dashboard')), findsOneWidget);
      expect(find.text('4 Bags'), findsWidgets);

      // Try entering 9 bags for f1 (only has 3!) -> strictly clamped to 3!
      await tester.enterText(
        find.byKey(Key('muster_cut_input_${s.f1.id}')),
        '9',
      );
      await tester.pumpAndSettle();
      final ctrl = tester.widget<TextField>(
        find.byKey(Key('muster_cut_input_${s.f1.id}')),
      ).controller!;
      expect(ctrl.text, '3');

      // Decrease f1 to 2 bags -> cut ₹3,000, pending 1 bag / ₹1,800
      await tester.tap(find.byKey(Key('muster_dec_${s.f1.id}')));
      await tester.pumpAndSettle();
      expect(ctrl.text, '2');

      // Tap Preview & Save -> Confirm button disabled until checkbox ticked!
      await tester.tap(find.byKey(const Key('muster_preview_save_btn')));
      await tester.pumpAndSettle();
      final saveBtnBefore = tester.widget<FilledButton>(
        find.byKey(const Key('settlement_save_confirm_btn')),
      );
      expect(saveBtnBefore.onPressed, isNull);

      await tester.tap(find.byKey(const Key('settlement_confirm_checkbox')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement_save_confirm_btn')));
      await tester.pumpAndSettle();

      // Saved state shows Print A4 & Share PDF!
      expect(find.byKey(const Key('settlement_print_a4_btn')), findsOneWidget);
      expect(find.byKey(const Key('settlement_share_pdf_btn')), findsOneWidget);
      expect(s.appState.tenantSettlementRecords, hasLength(1));

      // Close saved preview dialog cleanly
      await tester.tap(find.text('Done'));
      await tester.pumpAndSettle();

      // Verify Reports screen shows Previous Settled Reports & Member Settled/Pending status
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: s.appState,
          child: MaterialApp(
            key: const ValueKey('reports_test_app'),
            theme: AppTheme.lightTheme(),
            home: const Scaffold(body: ReportsScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Previous Settled Reports'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Previous Settled Reports'), findsOneWidget);

      // Switch to Member Report tab -> f1 shows Settled & Pending bag badges!
      await tester.scrollUntilVisible(
        find.byKey(const Key('reports_mode_switcher')),
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.byKey(const Key('reports_mode_switcher')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Member Report'));
      await tester.pumpAndSettle();
      expect(find.text('Settled'), findsWidgets);
      expect(find.text('Pending'), findsWidgets);
      expect(tester.takeException(), isNull);
    });
  });
}

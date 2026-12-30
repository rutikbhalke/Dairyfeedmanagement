import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/muster_billing_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _MemPrefs implements PreferencesService {
  UserSession _session = const UserSession(
    role: UserRole.manager,
    activeTenantId: '',
  );
  AppLanguage _lang = AppLanguage.english;
  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  String _adminName = '';
  bool _appLock = false;

  @override
  Future<AppLanguage> loadLanguage() async => _lang;
  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;
  @override
  Future<ThemeMode> loadThemeMode() async => _theme;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;
  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;
  @override
  Future<String> loadAdminName() async => _adminName;
  @override
  Future<void> saveAdminName(String name) async => _adminName = name;
  @override
  Future<bool> loadAppLockEnabled() async => _appLock;
  @override
  Future<void> saveAppLockEnabled(bool enabled) async => _appLock = enabled;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
}

({
  InMemoryDairyRepository repo,
  AppState appState,
  FarmerAccount ram,
  FeedIssueEntry bag5Dec,
  FeedIssueEntry bag10Dec,
}) _seedRamScenario() {
  final refDate = DateTime(2026, 12, 15, 18, 0);
  final repo = InMemoryDairyRepository(clockProvider: () => refDate);
  final tenant = repo.createTenant(
    name: 'Ambamata Dairy',
    marathiName: 'अंबामाता डेअरी',
    location: 'Sangamner',
    phone: '9800000001',
    initialManagerName: 'Ajay',
    initialManagerPhone: '9800000002',
    initialManagerEmail: 'ajay@dairy.test',
    initialManagerPassword: 'secret123',
  );
  final ram = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Ram',
    marathiName: 'राम',
    cattleGroupCode: 'M-1',
    phone: '9822000001',
  );
  final hira = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.pellets,
    nameEn: 'Hira',
    nameMr: 'हिरा',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 2300,
    initialStock: 1,
    lowStockThreshold: 0,
  );
  // Restock with a different rate (2500) so Bag 1 stays 2300 and Bag 2 is 2500!
  repo.restockFeed(
    tenantId: tenant.id,
    feedItemId: hira.id,
    quantityToAdd: 5,
    newUnitPrice: 2500,
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );

  // Ram takes Hira on 5-12-2026 (₹2,300) and again on 10-12-2026 (₹2,500)
  final bag5Dec = repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: ram.id,
    feedItemId: hira.id,
    quantity: 1,
    issuedDate: DateTime(2026, 12, 5, 9, 30),
  );
  final bag10Dec = repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: ram.id,
    feedItemId: hira.id,
    quantity: 1,
    issuedDate: DateTime(2026, 12, 10, 17, 15),
  );

  final appState = AppState(
    repository: repo,
    preferences: _MemPrefs(),
    authService: InMemoryAuthService(),
    clockProvider: () => refDate,
  );
  return (
    repo: repo,
    appState: appState,
    ram: ram,
    bag5Dec: bag5Dec,
    bag10Dec: bag10Dec,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN');
    await initializeDateFormatting('mr_IN');
  });

  group('Muster Details Popup & FIFO Original Rate Rules', () {
    test('Default FIFO cuts 5-12-2026 bag (₹2,300) and keeps 10-12-2026 bag (₹2,500) pending', () async {
      final s = _seedRamScenario();
      await s.appState.loadPreferences();
      await s.appState.login(
        role: UserRole.manager,
        email: 'ajay@dairy.test',
        password: 'secret123',
      );
      expect(s.bag5Dec.totalCost, 2300.0);
      expect(s.bag10Dec.totalCost, 2500.0);

      final cycle = s.appState.selectedCycle!;
      s.appState.recordMusterSettlement(
        periodLabel: '1–15 Dec 2026',
        startDate: cycle.startDate,
        endDate: cycle.endDate,
        cuttingMode: MusterCuttingMode.bagWise,
        paymentMode: PaymentMode.adjustment,
        memberLines: [
          MusterSettlementMemberLine(
            farmerId: s.ram.id,
            farmerNameEn: s.ram.name,
            farmerNameMr: s.ram.marathiName,
            memberCode: s.ram.cattleGroupCode,
            totalBags: 2,
            totalAmount: 4800,
            cutBags: 1,
            cutAmount: 2300,
            pendingBags: 1,
            pendingAmount: 2500,
          ),
        ],
      );

      final b5 = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == s.bag5Dec.id);
      final b10 = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == s.bag10Dec.id);
      expect(b5.isFullySettled, isTrue);
      expect(b5.totalCost, 2300.0);
      expect(b10.isFullySettled, isFalse);
      expect(b10.remainingUnsettledAmount, 2500.0);
    });

    testWidgets('Details popup shows date/time list oldest-first, preserves exact bag rates, allows custom bag selection & saves accurately on 360x800', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final s = _seedRamScenario();
      await s.appState.loadPreferences();
      await s.appState.login(
        role: UserRole.manager,
        email: 'ajay@dairy.test',
        password: 'secret123',
      );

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

      // Default card shows 2 Bags cut (₹4,800). Decrement once -> 1 Bag cut (FIFO = ₹2,300, pending ₹2,500)
      await tester.tap(find.byKey(Key('muster_dec_${s.ram.id}')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Cut: 1 Bags • ₹2,300'), findsWidgets);
      expect(find.textContaining('Pending: 1 Bags • ₹2,500'), findsOneWidget);

      // Tap Details button on Ram's card
      expect(find.byKey(Key('muster_details_${s.ram.id}')), findsOneWidget);
      await tester.tap(find.byKey(Key('muster_details_${s.ram.id}')));
      await tester.pumpAndSettle();

      // Both bags shown with exact date/time & original rates
      expect(find.text('Ram — Bag Details'), findsOneWidget);
      expect(find.text('05 Dec 2026 • 09:30 AM'), findsOneWidget);
      expect(find.text('10 Dec 2026 • 05:15 PM'), findsOneWidget);
      expect(find.text('Cut Now'), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(Dialog),
          matching: find.text('Pending'),
        ),
        findsOneWidget,
      );
      expect(find.text('₹2,300'), findsWidgets);
      expect(find.text('₹2,500'), findsWidgets);

      // User manually picks 10 Dec (₹2,500) instead of 05 Dec (₹2,300)
      await tester.tap(find.byKey(Key('bag_select_${s.bag5Dec.id}')));
      await tester.tap(find.byKey(Key('bag_select_${s.bag10Dec.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('bag_details_apply_btn')));
      await tester.pumpAndSettle();

      // Card reflects exact selected bag rate!
      expect(find.textContaining('Cut: 1 Bags • ₹2,500'), findsWidgets);
      expect(find.textContaining('Pending: 1 Bags • ₹2,300'), findsOneWidget);
      expect(find.textContaining('• Selected'), findsOneWidget);

      // Preview & Save -> confirm checkbox -> save
      await tester.tap(find.byKey(const Key('muster_preview_save_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement_confirm_checkbox')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement_save_confirm_btn')));
      await tester.pumpAndSettle();

      // Exact selected bag (10 Dec, ₹2,500) is settled; 5 Dec (₹2,300) stays pending!
      final b5 = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == s.bag5Dec.id);
      final b10 = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == s.bag10Dec.id);
      expect(b5.isFullySettled, isFalse);
      expect(b5.remainingUnsettledAmount, 2300.0);
      expect(b10.isFullySettled, isTrue);
      expect(b10.totalCost, 2500.0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Muster falls back to older pending bags when member has no bags in selected date range (Muster only, Reports unchanged)', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final s = _seedRamScenario();
      // Add Sham with an older bag on 05 Dec and NO bag in 20–25 Dec.
      final tenantId = s.repo.snapshot.tenants.first.id;
      final sham = s.repo.addFarmer(
        tenantId: tenantId,
        name: 'Sham',
        marathiName: 'शाम',
        cattleGroupCode: 'M-2',
        phone: '9822000002',
      );
      final hira = s.repo.snapshot.feedItems.first;
      final cycle = s.repo.snapshot.musterCycles.firstWhere(
        (c) => c.tenantId == tenantId && c.status == MusterStatus.active,
      );
      final shamOldBag = s.repo.issueFeed(
        tenantId: tenantId,
        musterCycleId: cycle.id,
        farmerId: sham.id,
        feedItemId: hira.id,
        quantity: 1,
        issuedDate: DateTime(2026, 12, 5, 10, 0),
      );
      // Add a bag for Ram inside 11–14 Dec (12 Dec) so Ram is in-range while Sham falls back!
      final ramNewBag = s.repo.issueFeed(
        tenantId: tenantId,
        musterCycleId: cycle.id,
        farmerId: s.ram.id,
        feedItemId: hira.id,
        quantity: 1,
        issuedDate: DateTime(2026, 12, 12, 11, 0),
      );

      await s.appState.loadPreferences();
      await s.appState.login(
        role: UserRole.manager,
        email: 'ajay@dairy.test',
        password: 'secret123',
      );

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

      // Pick custom date range 11 Dec – 14 Dec (via unified picker + calendar day taps)
      await tester.tap(find.byKey(const Key('muster_unified_period_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('picker_tab_custom_dates')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('from_date_picker_card')));
      await tester.pumpAndSettle();
      final picker1 = find.byType(DatePickerDialog);
      await tester.tap(find.descendant(of: picker1, matching: find.text('11')).first);
      await tester.tap(find.descendant(of: picker1, matching: find.text('OK')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('to_date_picker_card')));
      await tester.pumpAndSettle();
      final picker2 = find.byType(DatePickerDialog);
      await tester.tap(find.descendant(of: picker2, matching: find.text('14')).first);
      await tester.tap(find.descendant(of: picker2, matching: find.text('OK')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply_date_range_btn')));
      await tester.pumpAndSettle();

      // Ram shows ONLY his in-range 12 Dec bag (1 bag, NO Old Pending tag)
      expect(find.text('Ram'), findsOneWidget);
      expect(find.textContaining('M-1 • Total: 1 Bags'), findsOneWidget);
      expect(find.textContaining('M-1 • Total: 1 Bags (₹2,500) • Old Pending'), findsNothing);

      // Sham has NO bag in 11–14 Dec -> Muster falls back to his 05 Dec pending bag WITH Old Pending tag!
      expect(find.text('Sham'), findsOneWidget);
      expect(find.textContaining('M-2 • Total: 1 Bags (₹2,500) • Old Pending'), findsOneWidget);

      // Verify Reports stays strictly date-filtered (Sham's 05 Dec bag NOT included in 11–14 Dec report!)
      final report = s.appState.buildPeriodReport(
        periodType: ReportPeriodType.customRange,
        startDate: DateTime(2026, 12, 11),
        endDate: DateTime(2026, 12, 14),
      );
      final shamRow = report.memberRows.where((r) => r.farmer.id == sham.id).firstOrNull;
      expect(shamRow?.issueEntries ?? const [], isEmpty);

      // Preview & Save directly -> settles BOTH Ram's 22 Dec bag AND Sham's older 05 Dec fallback bag!
      await tester.tap(find.byKey(const Key('muster_preview_save_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement_confirm_checkbox')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settlement_save_confirm_btn')));
      await tester.pumpAndSettle();

      final ramNewAfter = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == ramNewBag.id);
      final shamOldAfter = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == shamOldBag.id);
      expect(ramNewAfter.isFullySettled, isTrue);
      expect(shamOldAfter.isFullySettled, isTrue);
      // Ram's earlier 05 Dec and 10 Dec bags stay untouched because he had an in-range bag!
      final ram5After = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == s.bag5Dec.id);
      final ram10After = s.repo.snapshot.feedIssues.firstWhere((e) => e.id == s.bag10Dec.id);
      expect(ram5After.isFullySettled, isFalse);
      expect(ram10After.isFullySettled, isFalse);
      expect(tester.takeException(), isNull);
    });
  });
}

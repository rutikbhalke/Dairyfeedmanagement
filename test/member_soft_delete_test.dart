import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/manager_dashboard_screen.dart';
import 'package:dairy_feed_saas/screens/members_screen.dart';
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

class _MemPrefs implements PreferencesService {
  _MemPrefs({this.lang = AppLanguage.english});
  UserSession _session = const UserSession(
    role: UserRole.manager,
    activeTenantId: '',
  );
  AppLanguage lang;
  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  String _adminName = '';
  bool _appLock = false;

  @override
  Future<AppLanguage> loadLanguage() async => lang;
  @override
  Future<void> saveLanguage(AppLanguage language) async => lang = language;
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

List<String> _findOverlaps(WidgetTester tester, String label) {
  final targets = <({Element el, Rect rect, String desc})>[];
  bool isInteractive(Widget w) =>
      w is ElevatedButton ||
      w is FilledButton ||
      w is OutlinedButton ||
      w is TextButton ||
      w is IconButton;
  final openAlert = find.byType(AlertDialog);
  final scope = openAlert.evaluate().isNotEmpty
      ? openAlert.last
      : find.byType(Scaffold).last;
  for (final el in find
      .descendant(of: scope, matching: find.byWidgetPredicate(isInteractive))
      .evaluate()) {
    final ro = el.renderObject;
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) continue;
    final rect = ro.localToGlobal(Offset.zero) & ro.size;
    if (rect.width <= 1 || rect.height <= 1) continue;
    targets.add((
      el: el,
      rect: rect,
      desc:
          '${el.widget.runtimeType}@${rect.left.round()},${rect.top.round()},${rect.width.round()}x${rect.height.round()}',
    ));
  }
  bool isAncestor(Element a, Element b) {
    var found = false;
    b.visitAncestorElements((anc) {
      if (identical(anc, a)) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  final issues = <String>[];
  for (var i = 0; i < targets.length; i++) {
    for (var j = i + 1; j < targets.length; j++) {
      final a = targets[i];
      final b = targets[j];
      if (isAncestor(a.el, b.el) || isAncestor(b.el, a.el)) continue;
      final inter = a.rect.intersect(b.rect);
      if (inter.width > 2 && inter.height > 2) {
        issues.add('[$label] Overlap ${a.desc} <-> ${b.desc}');
      }
    }
  }
  return issues;
}

({
  InMemoryDairyRepository repo,
  AppState appState,
  DairyTenant tenant,
  FarmerAccount member,
  FeedItem feed,
  MusterCycle cycle,
}) _seed({AppLanguage lang = AppLanguage.english}) {
  final clock = DateTime(2026, 12, 10, 10, 0);
  final repo = InMemoryDairyRepository(clockProvider: () => clock);
  final tenant = repo.createTenant(
    name: 'Sahyadri Dairy',
    marathiName: 'सह्याद्री डेअरी',
    location: 'Sangamner',
    phone: '9800000001',
    initialManagerName: 'Ajay',
    initialManagerPhone: '9800000002',
    initialManagerEmail: 'ajay@dairy.test',
    initialManagerPassword: 'secret123',
  );
  final member = repo.addFarmer(
    tenantId: tenant.id,
    name: 'Ram Shinde',
    marathiName: 'राम शिंदे',
    cattleGroupCode: 'M-10',
    phone: '9822000001',
  );
  final feed = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.pellets,
    nameEn: 'Hira Gold',
    nameMr: 'हिरा गोल्ड',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 1200,
    initialStock: 10,
    lowStockThreshold: 2,
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );
  final appState = AppState(
    repository: repo,
    preferences: _MemPrefs(lang: lang),
    authService: InMemoryAuthService(),
    clockProvider: () => clock,
  );
  return (
    repo: repo,
    appState: appState,
    tenant: tenant,
    member: member,
    feed: feed,
    cycle: cycle,
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  test('member delete blocks unpaid, partial, and deferred bags; allows paid/settled; soft-deletes & preserves reports/backup', () async {
    final s = _seed();
    await s.appState.loadPreferences();
    await s.appState.login(
      role: UserRole.manager,
      email: 'ajay@dairy.test',
      password: 'secret123',
    );

    // Issue 2 bags (1 deferred) = ₹2,400 total
    s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.member.id,
      feedItemId: s.feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 4),
    );
    s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.member.id,
      feedItemId: s.feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 6),
      deferToNextMuster: true,
    );

    // 1) Unpaid -> blocked
    var elig = s.appState.checkFarmerDeleteEligibility(s.member.id);
    expect(elig.canDelete, isFalse);
    expect(elig.pendingBalance, closeTo(2400, 0.01));
    expect(elig.unsettledBags, closeTo(2, 0.001));
    expect(s.appState.deleteFarmer(s.member.id), isNotNull);

    // 2) Partial paid (₹1,200) -> still blocked (₹1,200 deferred unpaid!)
    s.repo.recordPayment(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.member.id,
      amount: 1200,
      paymentDate: DateTime(2026, 12, 7),
      mode: PaymentMode.cash,
    );
    elig = s.appState.checkFarmerDeleteEligibility(s.member.id);
    expect(elig.canDelete, isFalse);
    expect(elig.pendingBalance, closeTo(1200, 0.01));
    expect(s.appState.deleteFarmer(s.member.id), isNotNull);

    // 3) Fully paid (remaining ₹1,200) -> allowed!
    s.repo.recordPayment(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.member.id,
      amount: 1200,
      paymentDate: DateTime(2026, 12, 8),
      mode: PaymentMode.upi,
    );
    elig = s.appState.checkFarmerDeleteEligibility(s.member.id);
    expect(elig.canDelete, isTrue);
    expect(elig.pendingBalance, closeTo(0, 0.01));
    expect(s.appState.deleteFarmer(s.member.id), isNull);

    // Soft-deleted: hidden from active tenantFarmers, kept in snapshot & findFarmerById!
    expect(s.appState.tenantFarmers, isEmpty);
    final archived = s.repo.snapshot.farmers.firstWhere((f) => f.id == s.member.id);
    expect(archived.isDeleted, isTrue);
    expect(archived.deletedAt, isNotNull);
    expect(s.appState.findFarmerById(s.member.id)?.name, 'Ram Shinde');

    // All historical feed issues & payments preserved intact
    expect(s.repo.snapshot.feedIssues.where((i) => i.farmerId == s.member.id).length, 2);
    expect(s.repo.snapshot.payments.where((p) => p.farmerId == s.member.id).length, 2);

    // Muster, Month, Custom Date Range reports KEEP historical sales & paid totals!
    for (final pt in [
      ReportPeriodType.muster,
      ReportPeriodType.month,
      ReportPeriodType.customRange,
    ]) {
      final report = s.appState.buildPeriodReport(
        periodType: pt,
        cycleId: s.cycle.id,
        month: DateTime(2026, 12),
        startDate: DateTime(2026, 12, 1),
        endDate: DateTime(2026, 12, 31),
      );
      expect(report.totalFeedAmount, closeTo(2400, 0.01));
      expect(report.totalPaymentsAmount, closeTo(2400, 0.01));
      expect(report.totalPendingBalance, closeTo(0, 0.01));
      expect(report.memberRows.any((r) => r.farmer.id == s.member.id), isTrue);
    }

    final pdfBytes = await PdfReportService.buildGroupReportPdf(
      tenant: s.tenant,
      report: s.appState.buildPeriodReport(
        periodType: ReportPeriodType.muster,
        cycleId: s.cycle.id,
      ),
      language: AppLanguage.english,
      strings: s.appState.strings,
    );
    expect(pdfBytes.length, greaterThan(500));

    // Member ID M-10 can be reused cleanly by a new member without affecting archived history
    final added = s.appState.addFarmer(
      name: 'New Member',
      marathiName: 'नवीन सभासद',
      cattleGroupCode: 'M-10',
      phone: '9822000099',
    );
    expect(added, isTrue);
    final newRam = s.appState.tenantFarmers.single;
    expect(newRam.id, isNot(s.member.id));
    expect(s.appState.tenantFarmers.length, 1);

    // Backup export + restore preserves soft-deleted farmer record & history
    final backup = s.repo.exportFullTenantBackupData(s.tenant.id);
    final restored = s.repo.restoreTenantBackupData(
      tenantId: s.tenant.id,
      backupMap: backup,
    );
    expect(restored, isTrue);
    expect(
      s.repo.snapshot.farmers.firstWhere((f) => f.id == s.member.id).isDeleted,
      isTrue,
    );
    expect(
      s.repo.snapshot.feedIssues.where((i) => i.farmerId == s.member.id).length,
      2,
    );
  });

  testWidgets('Members UI blocks unpaid member delete, enforces password for settled member, soft-deletes cleanly on 320x640 MR', (tester) async {
    final s = _seed(lang: AppLanguage.marathi);
    await s.appState.loadPreferences();
    await s.appState.login(
      role: UserRole.manager,
      email: 'ajay@dairy.test',
      password: 'secret123',
    );
    final issue = s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.member.id,
      feedItemId: s.feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 5),
    );

    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: s.appState,
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Scaffold(body: MembersScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final issues = <String>[];

    // 1) Unpaid bag -> blocked dialog shown in Marathi
    await tester.tap(find.byKey(Key('delete_member_${s.member.id}')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delete_member_blocked_dialog')), findsOneWidget);
    expect(find.textContaining('1,200'), findsWidgets);
    issues.addAll(_findOverlaps(tester, 'MR-320-Blocked'));
    await tester.tap(find.byKey(const Key('delete_member_blocked_ok_btn')));
    await tester.pumpAndSettle();
    expect(s.appState.tenantFarmers.length, 1);

    // 2) Settle the bag via Muster Settlement -> now delete allowed with password!
    s.repo.recordMusterSettlement(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      periodLabel: '01-15 Dec',
      startDate: s.cycle.startDate,
      endDate: s.cycle.endDate,
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: [
        MusterSettlementMemberLine(
          farmerId: s.member.id,
          farmerNameEn: s.member.name,
          farmerNameMr: s.member.marathiName,
          memberCode: s.member.cattleGroupCode,
          totalBags: 1,
          totalAmount: 1200,
          cutBags: 1,
          cutAmount: 1200,
          pendingBags: 0,
          pendingAmount: 0,
          selectedIssueCuts: {issue.id: 1},
        ),
      ],
    );

    await tester.tap(find.byKey(Key('delete_member_${s.member.id}')));
    await tester.pumpAndSettle();
    issues.addAll(_findOverlaps(tester, 'MR-320-Step1'));
    await tester.tap(find.byKey(const Key('delete_member_step1_continue')));
    await tester.pumpAndSettle();
    issues.addAll(_findOverlaps(tester, 'MR-320-Step2'));

    // Confirm disabled until checkbox checked
    final confirmBtn = find.byKey(const Key('delete_member_step2_confirm'));
    expect(tester.widget<FilledButton>(confirmBtn).onPressed, isNull);
    await tester.tap(find.byKey(const Key('delete_member_step2_checkbox')));
    await tester.pumpAndSettle();

    // Empty & wrong password rejected
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delete_member_password_error')), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('delete_member_password_field')),
      'wrongpass',
    );
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delete_member_password_error')), findsOneWidget);
    expect(s.appState.tenantFarmers.length, 1);

    // Correct password soft-deletes cleanly while keeping history
    await tester.enterText(
      find.byKey(const Key('delete_member_password_field')),
      'secret123',
    );
    await tester.tap(confirmBtn);
    await tester.pumpAndSettle();

    expect(s.appState.tenantFarmers, isEmpty);
    final archived = s.repo.snapshot.farmers.firstWhere((f) => f.id == s.member.id);
    expect(archived.isDeleted, isTrue);
    expect(s.repo.snapshot.feedIssues.length, 1);
    expect(s.repo.snapshot.payments.length, 1);
    expect(s.repo.snapshot.settlementRecords.length, 1);
    expect(tester.takeException(), isNull);
    expect(issues, isEmpty, reason: issues.join('\n'));
  });

  testWidgets('cash-paid soft-deleted member does not inflate Dashboard Pending Bags and shows (Archived) in Reports', (tester) async {
    final s = _seed();
    await s.appState.loadPreferences();
    await s.appState.login(
      role: UserRole.manager,
      email: 'ajay@dairy.test',
      password: 'secret123',
    );
    s.repo.issueFeed(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.member.id,
      feedItemId: s.feed.id,
      quantity: 2,
      issuedDate: DateTime(2026, 12, 5),
    );
    s.repo.recordPayment(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      farmerId: s.member.id,
      amount: 2400,
      paymentDate: DateTime(2026, 12, 6),
      mode: PaymentMode.cash,
    );
    expect(s.appState.deleteFarmer(s.member.id), isNull);

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    // 1) Home Dashboard: ₹2,400 total feed payment preserved, Pending = ₹0 & 0 Bags!
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: s.appState,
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
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_payments_card')),
        matching: find.text('₹2,400'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_pending_card')),
        matching: find.text('₹0'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_pending_card')),
        matching: find.text('0 Bags'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // 2) Reports All Reports: archived member history visible with (Archived) badge!
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: s.appState,
        child: MaterialApp(
          theme: AppTheme.lightTheme(),
          home: const Scaffold(body: ReportsScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Ram Shinde (Archived)'), findsOneWidget);
    expect(find.text('₹2,400'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}

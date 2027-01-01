import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/app_shell.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/native_messaging_service.dart';
import 'package:dairy_feed_saas/services/pdf_report_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _MemPrefs implements PreferencesService {
  _MemPrefs(this._session, {this.lang = AppLanguage.english});
  UserSession _session;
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

List<String> _findOverlappingButtons(WidgetTester tester, String label) {
  final targets = <({Element el, Rect rect, String desc})>[];
  bool isInteractive(Widget w) =>
      w is ElevatedButton ||
      w is FilledButton ||
      w is OutlinedButton ||
      w is TextButton ||
      w is IconButton ||
      w is ActionChip ||
      w is FilterChip ||
      w is ChoiceChip;

  final openDialog = find.byType(Dialog);
  final openAlert = find.byType(AlertDialog);
  Finder scope;
  if (openDialog.evaluate().isNotEmpty) {
    scope = openDialog.last;
  } else if (openAlert.evaluate().isNotEmpty) {
    scope = openAlert.last;
  } else {
    scope = find.byType(Scaffold).last;
  }

  final finder = find.descendant(
    of: scope,
    matching: find.byWidgetPredicate(isInteractive),
  );

  for (final el in finder.evaluate()) {
    final ro = el.renderObject;
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) continue;
    final size = ro.size;
    if (size.width <= 1 || size.height <= 1) continue;
    final topLeft = ro.localToGlobal(Offset.zero);
    final rect = topLeft & size;
    if (rect.bottom < 0 || rect.top > 2000 || rect.right < 0 || rect.left > 600) {
      continue;
    }
    targets.add((
      el: el,
      rect: rect,
      desc:
          '${el.widget.runtimeType}@${rect.left.round()},${rect.top.round()},${rect.width.round()}x${rect.height.round()}',
    ));
  }

  final issues = <String>[];
  bool isAncestor(Element a, Element b) {
    var found = false;
    b.visitAncestorElements((ancestor) {
      if (identical(ancestor, a)) {
        found = true;
        return false;
      }
      return true;
    });
    return found;
  }

  for (var i = 0; i < targets.length; i++) {
    for (var j = i + 1; j < targets.length; j++) {
      final a = targets[i];
      final b = targets[j];
      if (isAncestor(a.el, b.el) || isAncestor(b.el, a.el)) continue;
      final inter = a.rect.intersect(b.rect);
      if (inter.width > 2 && inter.height > 2) {
        issues.add(
          '[$label] Overlap (${inter.width.round()}x${inter.height.round()}): ${a.desc} <-> ${b.desc}',
        );
      }
    }
  }
  return issues;
}

Future<void> _collectUiIssues(
  WidgetTester tester,
  String label,
  List<String> issues,
) async {
  Object? err = tester.takeException();
  while (err != null) {
    issues.add('[$label] EXCEPTION: $err');
    err = tester.takeException();
  }
  issues.addAll(_findOverlappingButtons(tester, label));
}

Widget _wrapShell(AppState appState) {
  return ChangeNotifierProvider<AppState>.value(
    value: appState,
    child: Consumer<AppState>(
      builder: (_, state, _) => MaterialApp(
        theme: AppTheme.lightTheme(state.themePreset),
        home: const AppShell(),
      ),
    ),
  );
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  setUp(() {
    NativeMessagingService.debugIsAndroidOverride = false;
    ShareService.debugWhatsAppLauncher = null;
    ShareService.debugSmsLauncher = null;
    ShareService.debugWebhookSender = null;
    ShareService.debugSmsWebhookSender = null;
  });

  tearDown(() {
    NativeMessagingService.debugIsAndroidOverride = null;
    ShareService.debugWhatsAppLauncher = null;
    ShareService.debugSmsLauncher = null;
    ShareService.debugWebhookSender = null;
    ShareService.debugSmsWebhookSender = null;
  });

  test('fractional multi-lot FIFO deletion, deferred muster, tenant isolation & accounting invariants', () {
    var clock = DateTime(2026, 12, 2, 9, 0);
    final repo = InMemoryDairyRepository(clockProvider: () => clock);

    final dairyA = repo.createTenant(
      name: 'Dairy A',
      marathiName: 'डेअरी अ',
      location: 'Sangamner',
      phone: '9800000001',
      initialManagerName: 'M1',
      initialManagerPhone: '9800000002',
      initialManagerEmail: 'm1@a.test',
      initialManagerPassword: 'passA',
    );
    final dairyB = repo.createTenant(
      name: 'Dairy B',
      marathiName: 'डेअरी ब',
      location: 'Nashik',
      phone: '9800000003',
      initialManagerName: 'M2',
      initialManagerPhone: '9800000004',
      initialManagerEmail: 'm2@b.test',
      initialManagerPassword: 'passB',
    );

    final fA1 = repo.addFarmer(
      tenantId: dairyA.id,
      name: 'Ram',
      marathiName: 'राम',
      cattleGroupCode: 'A-1',
      phone: '9822000001',
    );
    final fA2 = repo.addFarmer(
      tenantId: dairyA.id,
      name: 'Shyam',
      marathiName: 'श्याम',
      cattleGroupCode: 'A-2',
      phone: '9822000002',
    );
    final fB1 = repo.addFarmer(
      tenantId: dairyB.id,
      name: 'Raju',
      marathiName: 'राजू',
      cattleGroupCode: 'B-1',
      phone: '9822000003',
    );

    final feedA = repo.addFeedItem(
      tenantId: dairyA.id,
      type: FeedType.pellets,
      nameEn: 'Hira Gold',
      nameMr: 'हिरा गोल्ड',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 1200,
      initialStock: 1.5,
      lowStockThreshold: 2.0,
    );
    clock = DateTime(2026, 12, 3, 10, 0);
    repo.restockFeed(
      tenantId: dairyA.id,
      feedItemId: feedA.id,
      quantityToAdd: 3.0,
      newUnitPrice: 1500,
      note: 'Supplier B',
    );
    final feedB = repo.addFeedItem(
      tenantId: dairyB.id,
      type: FeedType.pellets,
      nameEn: 'Hira Gold',
      nameMr: 'हिरा गोल्ड',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 2000,
      initialStock: 10,
      lowStockThreshold: 2,
    );

    final cycleA = repo.snapshot.musterCycles
        .firstWhere((c) => c.tenantId == dairyA.id && c.status == MusterStatus.active);
    final cycleB = repo.snapshot.musterCycles
        .firstWhere((c) => c.tenantId == dairyB.id && c.status == MusterStatus.active);

    // Dairy A initial stock value = 1.5 * 1200 + 3.0 * 1500 = 1800 + 4500 = 6300
    var curA = repo.snapshot.feedItems.firstWhere((f) => f.id == feedA.id);
    expect(curA.stockQty, closeTo(4.5, 0.001));
    expect(curA.stockValue, closeTo(6300, 0.01));

    // Dairy B issues 2 bags (₹4000) — must be completely untouched by Dairy A deletions.
    repo.issueFeed(
      tenantId: dairyB.id,
      musterCycleId: cycleB.id,
      farmerId: fB1.id,
      feedItemId: feedB.id,
      quantity: 2,
      issuedDate: clock,
    );

    // Dairy A: Ram takes 1.0 @ 1200 = ₹1200; Shyam takes 1.5 (0.5 @ 1200 + 1.0 @ 1500 = ₹2100, deferred).
    clock = DateTime(2026, 12, 4, 11, 0);
    repo.issueFeed(
      tenantId: dairyA.id,
      musterCycleId: cycleA.id,
      farmerId: fA1.id,
      feedItemId: feedA.id,
      quantity: 1.0,
      issuedDate: clock,
    );
    clock = DateTime(2026, 12, 5, 11, 0);
    final shyamDeferred = repo.issueFeed(
      tenantId: dairyA.id,
      musterCycleId: cycleA.id,
      farmerId: fA2.id,
      feedItemId: feedA.id,
      quantity: 1.5,
      issuedDate: clock,
      deferToNextMuster: true,
    );
    expect(shyamDeferred.totalCost, closeTo(2100, 0.01));
    repo.recordPayment(
      tenantId: dairyA.id,
      musterCycleId: cycleA.id,
      farmerId: fA1.id,
      amount: 500,
      paymentDate: clock,
      mode: PaymentMode.cash,
    );

    curA = repo.snapshot.feedItems.firstWhere((f) => f.id == feedA.id);
    // Remaining stock: 2.0 bags @ 1500 = ₹3000 (low stock!)
    expect(curA.stockQty, closeTo(2.0, 0.001));
    expect(curA.activeUnitPrice, closeTo(1500, 0.01));
    expect(curA.stockValue, closeTo(3000, 0.01));
    expect(curA.isLowStock, isTrue);

    // Delete Shyam's deferred 1.5-bag multi-lot entry!
    repo.deleteFeedIssue(tenantId: dairyA.id, issueId: shyamDeferred.id);

    // Stock MUST be: 0.5 @ 1200 + 3.0 @ 1500 = 3.5 bags, value = 600 + 4500 = ₹5100, rate ₹1200, NOT low stock!
    curA = repo.snapshot.feedItems.firstWhere((f) => f.id == feedA.id);
    expect(curA.stockQty, closeTo(3.5, 0.001));
    expect(curA.activeUnitPrice, closeTo(1200, 0.01));
    expect(curA.stockValue, closeTo(5100, 0.01));
    expect(curA.isLowStock, isFalse);

    // Restock entries must NOT contain any fake deletion entry (only opening + Supplier B).
    final restocksA = repo.snapshot.restockEntries
        .where((r) => r.tenantId == dairyA.id)
        .toList();
    expect(restocksA.length, 2);

    // Accounting invariant on every member in Dairy A: opening + feed - paid == netPending
    final summariesA = repo.computeFarmerMusterSummaries(dairyA.id, cycleA.id);
    for (final s in summariesA) {
      expect(
        s.openingCarryForward + s.feedTakenAmount - s.paymentsReceived,
        closeTo(s.netPendingBalance, 0.01),
      );
    }
    final ramSum = summariesA.firstWhere((s) => s.farmer.id == fA1.id);
    final shyamSum = summariesA.firstWhere((s) => s.farmer.id == fA2.id);
    expect(ramSum.feedTakenAmount, closeTo(1200, 0.01));
    expect(ramSum.paymentsReceived, closeTo(500, 0.01));
    expect(ramSum.netPendingBalance, closeTo(700, 0.01));
    expect(shyamSum.feedTakenAmount, closeTo(0, 0.01));
    expect(shyamSum.netPendingBalance, closeTo(0, 0.01));

    // Dairy B MUST be completely untouched!
    final curB = repo.snapshot.feedItems.firstWhere((f) => f.id == feedB.id);
    expect(curB.stockQty, closeTo(8.0, 0.001));
    final sumB = repo.computeFarmerMusterSummaries(dairyB.id, cycleB.id).first;
    expect(sumB.netPendingBalance, closeTo(4000, 0.01));

    // Roll over Dairy A muster cycle and verify exact carry-forward!
    final nextCycleA = repo.settleAndStartNextMusterCycle(
      tenantId: dairyA.id,
      currentCycleId: cycleA.id,
    );
    final nextSummaries = repo.computeFarmerMusterSummaries(dairyA.id, nextCycleA.id);
    expect(
      nextSummaries.firstWhere((s) => s.farmer.id == fA1.id).openingCarryForward,
      closeTo(700, 0.01),
    );
    expect(
      nextSummaries.firstWhere((s) => s.farmer.id == fA2.id).openingCarryForward,
      closeTo(0, 0.01),
    );
  });

  testWidgets('Full UI & cross-screen update workflow after deleting a bag (Home, Feed Stock, Members, Muster, Reports, PDF, Notifications)', (tester) async {
    final clock = DateTime(2026, 12, 10, 10, 30);
    final repo = InMemoryDairyRepository(clockProvider: () => clock);
    final tenant = repo.createTenant(
      name: 'Siddheshwar Dairy',
      marathiName: 'सिद्धेश्वर डेअरी',
      location: 'Sangamner',
      phone: '9800000001',
      initialManagerName: 'Ajay Patil',
      initialManagerPhone: '9800000002',
      initialManagerEmail: 'ajay@dairy.test',
      initialManagerPassword: 'Password@1',
    );
    repo.updateTenantSettings(
      tenantId: tenant.id,
      dairyCode: 'SD-12',
      ownerOrManagerName: 'Ajay Patil',
      contactNo: '9800000002',
      musterFrequency: MusterFrequency.days15,
      cuttingMode: MusterCuttingMode.bagWise,
    );
    final manager =
        repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
    final ram = repo.addFarmer(
      tenantId: tenant.id,
      name: 'Ram Shinde',
      marathiName: 'राम शिंदे',
      cattleGroupCode: 'M-1',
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
      initialStock: 5,
      lowStockThreshold: 3,
    );
    final cycle = repo.snapshot.musterCycles
        .firstWhere((c) => c.tenantId == tenant.id && c.status == MusterStatus.active);

    // Issue 2 bags (1st entry = 1 bag, 2nd entry = 2 bags -> total 3 bags, ₹3600, stock 2 -> low!)
    final entry1 = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: ram.id,
      feedItemId: feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 4, 9, 0),
    );
    final entry2 = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: ram.id,
      feedItemId: feed.id,
      quantity: 2,
      issuedDate: DateTime(2026, 12, 8, 14, 0),
    );
    repo.markFeedIssueMessageSent(
      tenantId: tenant.id,
      issueId: entry2.id,
      whatsappSent: true,
    );
    repo.recordPayment(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: ram.id,
      amount: 600,
      paymentDate: DateTime(2026, 12, 9, 12, 0),
      mode: PaymentMode.cash,
    );

    final waMessages = <String>[];
    ShareService.debugWhatsAppLauncher = ({required message, phoneNumber}) async {
      waMessages.add(message);
      return true;
    };

    final appState = AppState(
      repository: repo,
      preferences: _MemPrefs(
        UserSession(
          isAuthenticated: true,
          role: UserRole.manager,
          loginRole: UserRole.manager,
          activeTenantId: tenant.id,
          activeManagerId: manager.id,
          userEmail: manager.email,
          sessionPasswordVersion: manager.passwordVersion,
        ),
      ),
      authService: InMemoryAuthService(),
      clockProvider: () => clock,
    );
    await appState.loadPreferences();

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final uiIssues = <String>[];
    await tester.pumpWidget(_wrapShell(appState));
    await tester.pumpAndSettle();

    // 1. Check BEFORE state on Home Dashboard: 3 Bags, ₹3,600 total feed payment, ₹3,000 pending
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_total_issued_card')),
        matching: find.text('3 Bags'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_payments_card')),
        matching: find.text('₹3,600'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_pending_card')),
        matching: find.text('₹3,000'),
      ),
      findsOneWidget,
    );
    await _collectUiIssues(tester, 'Home-Before', uiIssues);

    // 2. Open Muster tab first so _inputControllers initializes with 3 bags
    await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
    await tester.pumpAndSettle();
    expect(find.text('3 Bags'), findsWidgets);
    await _collectUiIssues(tester, 'Muster-Before', uiIssues);

    // 3. Navigate to Members -> View Profile -> Delete entry2 (2 bags, ₹2,400, WhatsApp Sent)
    await tester.tap(find.byIcon(Icons.people_outline_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('View Profile').first);
    await tester.pumpAndSettle();
    await _collectUiIssues(tester, 'Profile-Before', uiIssues);

    final deleteBtn = find.byKey(Key('delete_feed_issue_btn_${entry2.id}'));
    await tester.scrollUntilVisible(deleteBtn, 200);
    await tester.ensureVisible(deleteBtn);
    await tester.pumpAndSettle();
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();
    await _collectUiIssues(tester, 'Delete-Step1', uiIssues);

    await tester.tap(find.byKey(const Key('delete_issue_step1_continue')));
    await tester.pumpAndSettle();
    await _collectUiIssues(tester, 'Delete-Step2', uiIssues);

    await tester.tap(find.byKey(const Key('delete_issue_step2_checkbox')));
    await tester.enterText(
      find.byKey(const Key('delete_issue_password_field')),
      'Password@1',
    );
    await tester.tap(find.byKey(const Key('delete_issue_step2_confirm')));
    await tester.pumpAndSettle();

    // Verify WhatsApp cancellation message sent with updated pending (₹600)
    expect(waMessages.length, 1);
    expect(waMessages.first, contains('Cancelled'));
    expect(waMessages.first, contains('SD-12'));
    expect(waMessages.first, contains('600'));
    // entry1 remains (₹1,200 feed - ₹600 paid = ₹600 pending)
    expect(find.text('₹1,200'), findsWidgets);
    expect(find.text('₹600'), findsWidgets);
    expect(find.byKey(Key('delete_feed_issue_btn_${entry1.id}')), findsOneWidget);
    expect(find.byKey(Key('delete_feed_issue_btn_${entry2.id}')), findsNothing);
    await _collectUiIssues(tester, 'Profile-After', uiIssues);

    // Pop back to Members tab -> verify pending shows ₹600 (not ₹3,000)
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('₹600'), findsWidgets);
    expect(find.text('₹3,000'), findsNothing);
    await _collectUiIssues(tester, 'Members-After', uiIssues);

    // 4. Go to Home tab -> verify ALL 4 cards & popups updated immediately!
    await tester.tap(find.byIcon(Icons.home_outlined).last);
    await tester.pumpAndSettle();
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_total_issued_card')),
        matching: find.text('1 Bags'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_payments_card')),
        matching: find.text('₹1,200'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byKey(const Key('dashboard_pending_card')),
        matching: find.text('₹600'),
      ),
      findsOneWidget,
    );
    expect(find.text('₹3,600'), findsNothing);
    expect(find.text('₹3,000'), findsNothing);
    await _collectUiIssues(tester, 'Home-After', uiIssues);

    // Open Total Feed Payment popup -> check All Bags & Received tabs!
    await tester.tap(find.byKey(const Key('dashboard_payments_card')));
    await tester.pumpAndSettle();
    expect(find.text('₹1,200'), findsWidgets);
    await _collectUiIssues(tester, 'Home-TotalPaymentPopup-AllBags', uiIssues);
    await tester.tap(find.textContaining('Received ('));
    await tester.pumpAndSettle();
    expect(find.text('₹600'), findsWidgets);
    await _collectUiIssues(tester, 'Home-TotalPaymentPopup-Received', uiIssues);
    await tester.tap(find.byIcon(Icons.close_rounded).last);
    await tester.pumpAndSettle();

    // 5. Go to Feed Stock tab -> stock restored from 2 -> 4 (NOT low stock anymore!)
    await tester.tap(find.byIcon(Icons.inventory_2_outlined).last);
    await tester.pumpAndSettle();
    final curFeed = appState.tenantFeeds.first;
    expect(curFeed.stockQty, closeTo(4, 0.001));
    expect(curFeed.isLowStock, isFalse);
    expect(curFeed.stockValue, closeTo(4800, 0.01));
    expect(find.text('₹4,800'), findsWidgets);
    await _collectUiIssues(tester, 'FeedStock-After', uiIssues);

    // 6. Go to Muster tab -> verify stale text field reconciled from '3' -> '1'!
    await tester.tap(find.byIcon(Icons.calendar_month_outlined).last);
    await tester.pumpAndSettle();
    final tf = tester.widget<TextField>(find.byKey(Key('muster_cut_input_${ram.id}')));
    expect(tf.controller?.text, '1');
    expect(find.text('₹1,200'), findsWidgets);
    expect(find.text('₹3,600'), findsNothing);
    await _collectUiIssues(tester, 'Muster-After', uiIssues);

    // 7. Go to Reports tab -> verify period totals, PDF bytes & share text exclude deleted entry
    await tester.tap(find.byIcon(Icons.assessment_outlined).last);
    await tester.pumpAndSettle();
    expect(find.text('₹1,200'), findsWidgets);
    expect(find.text('₹600'), findsWidgets);
    expect(find.text('₹3,600'), findsNothing);
    await _collectUiIssues(tester, 'Reports-After', uiIssues);

    final report = appState.buildPeriodReport(
      periodType: ReportPeriodType.muster,
      cycleId: cycle.id,
    );
    expect(report.totalFeedAmount, closeTo(1200, 0.01));
    expect(report.totalPaymentsAmount, closeTo(600, 0.01));
    expect(report.totalPendingBalance, closeTo(600, 0.01));
    final pdfBytes = await PdfReportService.buildGroupReportPdf(
      tenant: tenant,
      report: report,
      language: AppLanguage.english,
      strings: appState.strings,
    );
    expect(pdfBytes.length, greaterThan(500));

    final hishobText = ShareService.buildMemberHishobText(
      tenant: tenant,
      member: ram,
      activeCycle: cycle,
      activeSummary: appState.activeSummaryForMember(ram.id),
      allIssues: appState.feedIssuesForMember(ram.id),
      allPayments: appState.paymentsForMember(ram.id),
      language: AppLanguage.english,
      strings: appState.strings,
    );
    expect(hishobText, contains('1,200'));
    expect(hishobText, contains('600'));
    expect(hishobText, isNot(contains('3,600')));

    // 8. Verify Notifications & Logs cleared both deleted issue AND low-stock alert!
    expect(
      appState.tenantNotifications.where((n) => n.id == 'iss_${entry2.id}'),
      isEmpty,
    );
    expect(
      appState.tenantNotifications.where((n) => n.id == 'low_${feed.id}'),
      isEmpty,
    );
    expect(
      appState.tenantActivityLogs.where((n) => n.id == 'iss_${entry2.id}'),
      isEmpty,
    );

    expect(uiIssues, isEmpty, reason: uiIssues.join('\n'));
  });

  testWidgets('Marathi 320x640 narrow screen audit for Member Profile & Delete dialogs', (tester) async {
    final clock = DateTime(2026, 12, 10, 10, 30);
    final repo = InMemoryDairyRepository(clockProvider: () => clock);
    final tenant = repo.createTenant(
      name: 'Siddheshwar Dairy',
      marathiName: 'सिद्धेश्वर सहकारी दूध डेअरी',
      location: 'Sangamner',
      phone: '9800000001',
      initialManagerName: 'Ajay Patil',
      initialManagerPhone: '9800000002',
      initialManagerEmail: 'ajay@dairy.test',
      initialManagerPassword: 'Password@1',
    );
    final manager =
        repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
    final ram = repo.addFarmer(
      tenantId: tenant.id,
      name: 'Rameshwar Dnyaneshwar Patil',
      marathiName: 'रामेश्वर ज्ञानेश्वर पाटील',
      cattleGroupCode: 'M-101',
      phone: '9822000001',
    );
    final feed = repo.addFeedItem(
      tenantId: tenant.id,
      type: FeedType.pellets,
      nameEn: 'Hira Gold Premium',
      nameMr: 'हिरा गोल्ड प्रीमियम पशुखाद्य',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 2350,
      initialStock: 10,
      lowStockThreshold: 2,
    );
    final cycle = repo.snapshot.musterCycles.first;
    final e1 = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: ram.id,
      feedItemId: feed.id,
      quantity: 2,
      issuedDate: clock,
      notes: 'सकाळची नोंद विशेष दर',
    );
    repo.markFeedIssueMessageSent(
      tenantId: tenant.id,
      issueId: e1.id,
      whatsappSent: true,
      smsSent: true,
    );
    repo.recordMusterSettlement(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      periodLabel: '01-15 Dec',
      startDate: cycle.startDate,
      endDate: cycle.endDate,
      cuttingMode: MusterCuttingMode.bagWise,
      paymentMode: PaymentMode.adjustment,
      memberLines: [
        MusterSettlementMemberLine(
          farmerId: ram.id,
          farmerNameEn: ram.name,
          farmerNameMr: ram.marathiName,
          memberCode: ram.cattleGroupCode,
          totalBags: 2,
          totalAmount: 4700,
          cutBags: 1,
          cutAmount: 2350,
          pendingBags: 1,
          pendingAmount: 2350,
          selectedIssueCuts: {e1.id: 1},
        ),
      ],
    );

    final appState = AppState(
      repository: repo,
      preferences: _MemPrefs(
        UserSession(
          isAuthenticated: true,
          role: UserRole.manager,
          loginRole: UserRole.manager,
          activeTenantId: tenant.id,
          activeManagerId: manager.id,
          userEmail: manager.email,
          sessionPasswordVersion: manager.passwordVersion,
        ),
        lang: AppLanguage.marathi,
      ),
      authService: InMemoryAuthService(),
      clockProvider: () => clock,
    );
    await appState.loadPreferences();

    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final uiIssues = <String>[];
    await tester.pumpWidget(_wrapShell(appState));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.people_outline_rounded).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('प्रोफाइल पहा').first);
    await tester.pumpAndSettle();
    await _collectUiIssues(tester, 'MR-320-Profile', uiIssues);

    final deleteBtn = find.byKey(Key('delete_feed_issue_btn_${e1.id}'));
    await tester.scrollUntilVisible(deleteBtn, 200);
    await tester.ensureVisible(deleteBtn);
    await tester.pumpAndSettle();
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();
    await _collectUiIssues(tester, 'MR-320-DeleteStep1', uiIssues);

    await tester.tap(find.byKey(const Key('delete_issue_step1_continue')));
    await tester.pumpAndSettle();
    await _collectUiIssues(tester, 'MR-320-DeleteStep2', uiIssues);

    expect(uiIssues, isEmpty, reason: uiIssues.join('\n'));
  });
}

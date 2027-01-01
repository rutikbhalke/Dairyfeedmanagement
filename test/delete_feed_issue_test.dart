import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/members_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/native_messaging_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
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
  DairyTenant tenant,
  FarmerAccount member,
  FeedItem feed,
  MusterCycle cycle,
}) _seed({DateTime? nowOverride}) {
  final clock = nowOverride ?? DateTime(2026, 12, 10, 10, 0);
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
  repo.updateTenantSettings(
    tenantId: tenant.id,
    dairyCode: 'DR-47',
    ownerOrManagerName: 'Ajay',
    contactNo: '9800000002',
    musterFrequency: MusterFrequency.days10,
  );
  final member = repo.addFarmer(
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
    initialStock: 2,
    lowStockThreshold: 1,
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );
  final appState = AppState(
    repository: repo,
    preferences: _MemPrefs(),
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

Widget _wrapProfile(AppState appState, String farmerId) {
  return ChangeNotifierProvider<AppState>.value(
    value: appState,
    child: Consumer<AppState>(
      builder: (_, state, _) => MaterialApp(
        theme: AppTheme.lightTheme(state.themePreset),
        home: MemberProfileScreen(farmerId: farmerId),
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

  test('deleteFeedIssue restores depleted old FIFO lot ahead of newer lot & clears low-stock alert', () {
    var clock = DateTime(2026, 12, 1, 9, 0);
    final repo = InMemoryDairyRepository(clockProvider: () => clock);
    final tenant = repo.createTenant(
      name: 'Kaveri Dairy',
      marathiName: 'कावेरी डेअरी',
      location: 'Satara',
      phone: '9800000001',
      initialManagerName: 'Ajay',
      initialManagerPhone: '9800000002',
      initialManagerEmail: 'ajay@kaveri.test',
      initialManagerPassword: 'pass123',
    );
    final member = repo.addFarmer(
      tenantId: tenant.id,
      name: 'Suresh',
      marathiName: 'सुरेश',
      cattleGroupCode: 'K-1',
      phone: '9822111111',
    );
    final feed = repo.addFeedItem(
      tenantId: tenant.id,
      type: FeedType.pellets,
      nameEn: 'Gold Pellets',
      nameMr: 'गोल्ड पेंड',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 1200,
      initialStock: 2,
      lowStockThreshold: 3,
    );
    clock = DateTime(2026, 12, 5, 10, 0);
    repo.restockFeed(
      tenantId: tenant.id,
      feedItemId: feed.id,
      quantityToAdd: 3,
      newUnitPrice: 1400,
      note: 'Lot 2',
    );
    final cycle = repo.snapshot.musterCycles.first;

    // Issue 3 bags: drains all 2 @ ₹1200 + 1 @ ₹1400 = ₹3800; leaves 2 @ ₹1400 (low stock!)
    clock = DateTime(2026, 12, 6, 11, 0);
    final entry = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: member.id,
      feedItemId: feed.id,
      quantity: 3,
      issuedDate: clock,
    );
    expect(entry.totalCost, closeTo(3800, 0.01));
    var curFeed = repo.snapshot.feedItems.firstWhere((f) => f.id == feed.id);
    expect(curFeed.stockQty, closeTo(2, 0.001));
    expect(curFeed.activeUnitPrice, closeTo(1400, 0.01));
    expect(curFeed.isLowStock, isTrue);

    // Delete entry: must restore 2 @ ₹1200 (FIRST in FIFO!) + 1 @ ₹1400 = 5 bags total, value ₹6600.
    clock = DateTime(2026, 12, 7, 12, 0);
    repo.deleteFeedIssue(tenantId: tenant.id, issueId: entry.id);

    curFeed = repo.snapshot.feedItems.firstWhere((f) => f.id == feed.id);
    expect(curFeed.stockQty, closeTo(5, 0.001));
    expect(curFeed.activeUnitPrice, closeTo(1200, 0.01));
    expect(curFeed.stockValue, closeTo(2 * 1200 + 3 * 1400, 0.01));
    expect(curFeed.isLowStock, isFalse);
    expect(repo.snapshot.feedIssues, isEmpty);

    // Issuing 1 bag next MUST consume the restored ₹1200 old lot first.
    final nextEntry = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: member.id,
      feedItemId: feed.id,
      quantity: 1,
      issuedDate: clock,
    );
    expect(nextEntry.unitPrice, closeTo(1200, 0.01));
    expect(nextEntry.totalCost, closeTo(1200, 0.01));
  });

  test('FeedIssueEntry whatsappSent and smsSent serialize backward-compatibly', () {
    final now = DateTime(2026, 12, 10);
    final e = FeedIssueEntry(
      id: 'i1',
      tenantId: 't1',
      musterCycleId: 'c1',
      farmerId: 'f1',
      feedItemId: 'fd1',
      feedType: FeedType.pellets,
      feedNameEn: 'Hira',
      feedNameMr: 'हिरा',
      unit: FeedUnit.bag50Kg,
      quantity: 1,
      unitPrice: 1200,
      totalCost: 1200,
      issuedDate: now,
      whatsappSent: true,
      smsSent: true,
    );
    final restored = FeedIssueEntry.fromMap(e.toMap());
    expect(restored.whatsappSent, isTrue);
    expect(restored.smsSent, isTrue);
    expect(restored.anyMessageSent, isTrue);

    final legacyMap = Map<String, dynamic>.from(e.toMap())
      ..remove('whatsappSent')
      ..remove('smsSent');
    final legacy = FeedIssueEntry.fromMap(legacyMap);
    expect(legacy.whatsappSent, isFalse);
    expect(legacy.smsSent, isFalse);
    expect(legacy.anyMessageSent, isFalse);
  });

  test('deleting feed issue updates Dashboard, Muster totals, Reports, and Notifications', () async {
    final s = _seed();
    await s.appState.loadPreferences();
    await s.appState.login(
      role: UserRole.manager,
      email: 'ajay@dairy.test',
      password: 'secret123',
    );
    final r1 = s.appState.issueFeedWithReceipt(
      farmerId: s.member.id,
      feedItemId: s.feed.id,
      quantity: 1,
    );
    expect(r1.error, isNull);
    final entry = r1.entry!;

    expect(s.appState.activeSummaryForMember(s.member.id)!.netPendingBalance, closeTo(1200, 0.01));
    expect(s.appState.selectedCycleTotals!.totalFeedIssuedAmount, closeTo(1200, 0.01));
    expect(
      s.appState
          .buildPeriodReport(
            periodType: ReportPeriodType.muster,
            cycleId: s.cycle.id,
          )
          .totalFeedAmount,
      closeTo(1200, 0.01),
    );
    expect(
      s.appState.tenantNotifications.where((n) => n.id == 'iss_${entry.id}').length,
      1,
    );

    s.appState.deleteFeedIssue(entry.id);

    expect(s.appState.activeSummaryForMember(s.member.id)!.netPendingBalance, closeTo(0, 0.01));
    expect(s.appState.selectedCycleTotals!.totalFeedIssuedAmount, closeTo(0, 0.01));
    expect(
      s.appState
          .buildPeriodReport(
            periodType: ReportPeriodType.muster,
            cycleId: s.cycle.id,
          )
          .totalFeedAmount,
      closeTo(0, 0.01),
    );
    expect(
      s.appState.tenantNotifications.where((n) => n.id == 'iss_${entry.id}'),
      isEmpty,
    );
    expect(s.appState.tenantFeeds.first.stockQty, closeTo(2, 0.001));
  });

  testWidgets('View Profile dual-confirmation + password blocks wrong password and sends zero msg if none was sent', (tester) async {
    final s = _seed();
    await s.appState.loadPreferences();
    await s.appState.login(
      role: UserRole.manager,
      email: 'ajay@dairy.test',
      password: 'secret123',
    );
    final entry = s.appState
        .issueFeedWithReceipt(
          farmerId: s.member.id,
          feedItemId: s.feed.id,
          quantity: 1,
        )
        .entry!;

    var waCalls = 0;
    var smsCalls = 0;
    ShareService.debugWhatsAppLauncher = ({required message, phoneNumber}) async {
      waCalls++;
      return true;
    };
    ShareService.debugSmsLauncher = ({required message, required phoneNumber}) async {
      smsCalls++;
      return true;
    };

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapProfile(s.appState, s.member.id));
    await tester.pumpAndSettle();

    final deleteBtn = find.byKey(Key('delete_feed_issue_btn_${entry.id}'));
    await tester.scrollUntilVisible(deleteBtn, 200);
    await tester.ensureVisible(deleteBtn);
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    // Step 1 dialog
    expect(find.text('Delete Feed Entry?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete_issue_step1_continue')));
    await tester.pumpAndSettle();

    // Step 2: confirm button disabled until checkbox checked
    final confirmBtnFinder = find.byKey(const Key('delete_issue_step2_confirm'));
    expect(tester.widget<FilledButton>(confirmBtnFinder).onPressed, isNull);

    await tester.tap(find.byKey(const Key('delete_issue_step2_checkbox')));
    await tester.pumpAndSettle();

    // Empty password fails
    await tester.tap(confirmBtnFinder);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delete_issue_password_error')), findsOneWidget);
    expect(s.appState.feedIssuesForMember(s.member.id).length, 1);

    // Wrong password fails
    await tester.enterText(
      find.byKey(const Key('delete_issue_password_field')),
      'wrongpass',
    );
    await tester.tap(confirmBtnFinder);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('delete_issue_password_error')), findsOneWidget);
    expect(s.appState.feedIssuesForMember(s.member.id).length, 1);

    // Valid password deletes entry & restores stock without sending any msg
    await tester.enterText(
      find.byKey(const Key('delete_issue_password_field')),
      'secret123',
    );
    await tester.tap(confirmBtnFinder);
    await tester.pumpAndSettle();

    expect(s.appState.feedIssuesForMember(s.member.id), isEmpty);
    expect(s.appState.tenantFeeds.first.stockQty, closeTo(2, 0.001));
    expect(s.appState.activeSummaryForMember(s.member.id)!.netPendingBalance, closeTo(0, 0.01));
    expect(waCalls, 0);
    expect(smsCalls, 0);
  });

  testWidgets('deleting entry with WhatsApp & SMS sent triggers cancellation messages & handles Super Admin password', (tester) async {
    final s = _seed();
    await s.appState.loadPreferences();
    await s.appState.login(
      role: UserRole.superAdmin,
      email: 'rutikbhalke20@gmail.com',
      password: 'Rutik@47',
    );
    await s.appState.switchToManagerTenant(s.tenant.id);
    final entry = s.appState
        .issueFeedWithReceipt(
          farmerId: s.member.id,
          feedItemId: s.feed.id,
          quantity: 1,
        )
        .entry!;
    s.appState.markFeedIssueMessageSent(
      issueId: entry.id,
      whatsappSent: true,
      smsSent: true,
    );

    final waMessages = <String>[];
    final smsMessages = <String>[];
    ShareService.debugWhatsAppLauncher = ({required message, phoneNumber}) async {
      waMessages.add(message);
      return true;
    };
    ShareService.debugSmsLauncher = ({required message, required phoneNumber}) async {
      smsMessages.add(message);
      return true;
    };

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapProfile(s.appState, s.member.id));
    await tester.pumpAndSettle();

    final deleteBtn = find.byKey(Key('delete_feed_issue_btn_${entry.id}'));
    await tester.scrollUntilVisible(deleteBtn, 200);
    await tester.ensureVisible(deleteBtn);
    await tester.pumpAndSettle();

    expect(find.text('WA Sent'), findsOneWidget);
    expect(find.text('SMS Sent'), findsOneWidget);

    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    expect(find.textContaining('WhatsApp & SMS'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete_issue_step1_continue')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('delete_issue_step2_checkbox')));
    await tester.enterText(
      find.byKey(const Key('delete_issue_password_field')),
      'Rutik@47',
    );
    await tester.tap(find.byKey(const Key('delete_issue_step2_confirm')));
    await tester.pumpAndSettle();

    // Dual-channel prompt dialog appears so both SMS & WhatsApp can be sent
    expect(find.byKey(const Key('delete_cancel_send_sms_btn')), findsOneWidget);
    expect(find.byKey(const Key('delete_cancel_send_wa_btn')), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete_cancel_send_sms_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_cancel_send_wa_btn')));
    await tester.pumpAndSettle();

    expect(smsMessages.length, 1);
    expect(smsMessages.first.contains('*'), isFalse);
    expect(smsMessages.first, contains('Cancelled'));
    expect(smsMessages.first, contains('DR-47'));
    expect(waMessages.length, 1);
    expect(waMessages.first, contains('Cancelled'));
    expect(waMessages.first, contains('M-1'));
    expect(s.appState.tenantFeeds.first.stockQty, closeTo(2, 0.001));
  });

  testWidgets('deleting WhatsApp-only entry in Marathi sends WhatsApp cancellation with zero overflow & settled warning works', (tester) async {
    final s = _seed();
    await s.appState.loadPreferences();
    await s.appState.toggleLanguage(); // Marathi
    await s.appState.login(
      role: UserRole.manager,
      email: 'ajay@dairy.test',
      password: 'secret123',
    );
    final entry = s.appState
        .issueFeedWithReceipt(
          farmerId: s.member.id,
          feedItemId: s.feed.id,
          quantity: 2,
        )
        .entry!;
    s.appState.markFeedIssueMessageSent(
      issueId: entry.id,
      whatsappSent: true,
    );
    // Settle 1 of the 2 bags so warning shows in Marathi
    s.repo.recordMusterSettlement(
      tenantId: s.tenant.id,
      musterCycleId: s.cycle.id,
      periodLabel: '01-10 Dec',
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
          totalBags: 2,
          totalAmount: 2400,
          cutBags: 1,
          cutAmount: 1200,
          pendingBags: 1,
          pendingAmount: 1200,
          selectedIssueCuts: {entry.id: 1},
        ),
      ],
    );

    final waMessages = <String>[];
    var smsCalls = 0;
    ShareService.debugWhatsAppLauncher = ({required message, phoneNumber}) async {
      waMessages.add(message);
      return true;
    };
    ShareService.debugSmsLauncher = ({required message, required phoneNumber}) async {
      smsCalls++;
      return true;
    };

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(_wrapProfile(s.appState, s.member.id));
    await tester.pumpAndSettle();

    final deleteBtn = find.byKey(Key('delete_feed_issue_btn_${entry.id}'));
    await tester.scrollUntilVisible(deleteBtn, 200);
    await tester.tap(deleteBtn);
    await tester.pumpAndSettle();

    // Settled warning + Marathi WhatsApp notice shown
    expect(find.textContaining('आधीच सेटल'), findsOneWidget);
    expect(find.textContaining('WhatsApp'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete_issue_step1_continue')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_issue_step2_checkbox')));
    await tester.enterText(
      find.byKey(const Key('delete_issue_password_field')),
      'secret123',
    );
    await tester.tap(find.byKey(const Key('delete_issue_step2_confirm')));
    await tester.pumpAndSettle();

    expect(waMessages.length, 1);
    expect(waMessages.first, contains('खाद्य नोंद रद्द / डिलीट'));
    expect(smsCalls, 0);
    expect(s.appState.tenantFeeds.first.stockQty, closeTo(2, 0.001));
    expect(s.appState.feedIssuesForMember(s.member.id), isEmpty);
  });
}

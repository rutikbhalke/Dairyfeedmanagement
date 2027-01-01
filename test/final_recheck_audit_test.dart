import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/report_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/dairy_tenant_detail_screen.dart';
import 'package:dairy_feed_saas/screens/manager_dashboard_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:dairy_feed_saas/widgets/festival_message_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _Prefs implements PreferencesService {
  _Prefs(this._session, {this.lang = AppLanguage.english});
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

List<String> _findOverlaps(WidgetTester tester, String label) {
  final targets = <({Element el, Rect rect, String desc})>[];
  bool isInteractive(Widget w) =>
      w is ElevatedButton ||
      w is FilledButton ||
      w is OutlinedButton ||
      w is TextButton ||
      w is IconButton ||
      w is ChoiceChip ||
      w is FilterChip;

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

  for (final el in find
      .descendant(of: scope, matching: find.byWidgetPredicate(isInteractive))
      .evaluate()) {
    final ro = el.renderObject;
    if (ro is! RenderBox || !ro.hasSize || !ro.attached) continue;
    final rect = ro.localToGlobal(Offset.zero) & ro.size;
    if (rect.width <= 1 || rect.height <= 1) continue;
    if (rect.bottom < 0 || rect.top > 1200 || rect.right < 0 || rect.left > 600) {
      continue;
    }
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
        issues.add('[$label] Overlap (${inter.width.round()}x${inter.height.round()}): ${a.desc} <-> ${b.desc}');
      }
    }
  }
  return issues;
}

void _collect(WidgetTester tester, String label, List<String> issues) {
  Object? err = tester.takeException();
  while (err != null) {
    issues.add('[$label] EXCEPTION: $err');
    err = tester.takeException();
  }
  issues.addAll(_findOverlaps(tester, label));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  for (final scenario in const <({
    String name,
    Size size,
    AppLanguage lang,
    ThemeMode theme,
    double textScale,
  })>[
    (
      name: '360x800 EN Light 1.0x',
      size: Size(360, 800),
      lang: AppLanguage.english,
      theme: ThemeMode.light,
      textScale: 1.0,
    ),
    (
      name: '320x640 MR Light 1.0x',
      size: Size(320, 640),
      lang: AppLanguage.marathi,
      theme: ThemeMode.light,
      textScale: 1.0,
    ),
    (
      name: '360x800 MR Dark 1.15x',
      size: Size(360, 800),
      lang: AppLanguage.marathi,
      theme: ThemeMode.dark,
      textScale: 1.15,
    ),
  ]) {
    testWidgets('Final UI recheck (${scenario.name}): Super Admin Detail, Total Payment 2-Tab Popup & Festival Dialog', (tester) async {
      final now = DateTime(2026, 12, 15, 11, 0);
      final repo = InMemoryDairyRepository(clockProvider: () => now);
      final tenant = repo.createTenant(
        name: 'Shree Ganesh Sahakari Dairy',
        marathiName: 'श्री गणेश सहकारी दूध डेअरी',
        location: 'Sangamner',
        phone: '9800000001',
        initialManagerName: 'Rutik Bhalke',
        initialManagerPhone: '9800000002',
        initialManagerEmail: 'rutik@dairy.test',
        initialManagerPassword: 'Password@1',
      );
      repo.updateTenantSettings(
        tenantId: tenant.id,
        dairyCode: 'SG-09',
        ownerOrManagerName: 'Rutik Bhalke',
        contactNo: '9800000002',
        musterFrequency: MusterFrequency.days15,
        whatsappSendMode: WhatsAppSendMode.direct,
        smsSendMode: SmsSendMode.direct,
      );
      final m1 = repo.addFarmer(
        tenantId: tenant.id,
        name: 'Rameshwar Patil',
        marathiName: 'रामेश्वर पाटील',
        cattleGroupCode: 'M-1',
        phone: '9822000001',
      );
      final m2 = repo.addFarmer(
        tenantId: tenant.id,
        name: 'Suresh Deshmukh',
        marathiName: 'सुरेश देशमुख',
        cattleGroupCode: 'M-2',
        phone: '9822000002',
      );
      final feed = repo.addFeedItem(
        tenantId: tenant.id,
        type: FeedType.pellets,
        nameEn: 'Hira Gold Feed',
        nameMr: 'हिरा गोल्ड पशुखाद्य',
        unit: FeedUnit.bag50Kg,
        unitWeightKg: 50,
        unitPrice: 1250,
        initialStock: 20,
        lowStockThreshold: 5,
      );
      final cycle = repo.snapshot.musterCycles.first;
      repo.issueFeed(
        tenantId: tenant.id,
        musterCycleId: cycle.id,
        farmerId: m1.id,
        feedItemId: feed.id,
        quantity: 2,
        issuedDate: DateTime(2026, 12, 5, 9, 0),
      );
      repo.issueFeed(
        tenantId: tenant.id,
        musterCycleId: cycle.id,
        farmerId: m2.id,
        feedItemId: feed.id,
        quantity: 1,
        issuedDate: DateTime(2026, 12, 10, 14, 0),
      );
      repo.recordPayment(
        tenantId: tenant.id,
        musterCycleId: cycle.id,
        farmerId: m1.id,
        amount: 1250,
        paymentDate: DateTime(2026, 12, 12, 12, 0),
        mode: PaymentMode.upi,
      );

      final appState = AppState(
        repository: repo,
        preferences: _Prefs(
          UserSession(
            isAuthenticated: true,
            role: UserRole.superAdmin,
            loginRole: UserRole.superAdmin,
            activeTenantId: tenant.id,
            userEmail: 'rutikbhalke20@gmail.com',
          ),
          lang: scenario.lang,
        ),
        authService: InMemoryAuthService(),
        clockProvider: () => now,
      );
      await appState.loadPreferences();
      final isMr = scenario.lang == AppLanguage.marathi;

      tester.view.physicalSize = scenario.size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      Widget host(Widget child) => ChangeNotifierProvider.value(
            value: appState,
            child: MaterialApp(
              themeMode: scenario.theme,
              theme: AppTheme.lightTheme(),
              darkTheme: AppTheme.darkTheme(),
              home: MediaQuery(
                data: MediaQueryData(
                  size: scenario.size,
                  disableAnimations: true,
                  textScaler: TextScaler.linear(scenario.textScale),
                ),
                child: child,
              ),
            ),
          );

      final issues = <String>[];

      // 1. Super Admin DairyTenantDetailScreen (Festival ON/OFF + delay chips + Clear All Data)
      await tester.pumpWidget(
        host(
          DairyTenantDetailScreen(
            tenantId: tenant.id,
            onOpenedTenantAsManager: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / AdminDetail-Top', issues);

      final festToggle = find.byKey(Key('admin_toggle_wa_festival_${tenant.id}'));
      await tester.scrollUntilVisible(
        festToggle,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(festToggle);
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / AdminDetail-Festival', issues);

      final clearBtn = find.byKey(const Key('admin_clear_all_data_btn'));
      await tester.scrollUntilVisible(
        clearBtn,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(clearBtn);
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / AdminDetail-ClearBtn', issues);

      // 2. Manager Dashboard + Recent Feed Ledger + Total Feed Payment 2-tab dialog
      await appState.switchToManagerTenant(tenant.id);
      await tester.pumpWidget(
        host(
          Scaffold(
            body: ManagerDashboardScreen(
              onOpenFeedTab: () {},
              onOpenMusterTab: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / Dashboard-Top', issues);

      await tester.drag(find.byType(Scrollable).first, const Offset(0, -400));
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / Dashboard-RecentLedger', issues);

      await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('dashboard_payments_card')));
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / TotalPayment-AllBags', issues);

      await tester.tap(find.textContaining(isMr ? 'जमा (' : 'Received ('));
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / TotalPayment-Received', issues);

      await tester.tap(find.byIcon(Icons.close_rounded).last);
      await tester.pumpAndSettle();

      // 3. FestivalMessageDialog with 20 horizontal scrollable presets
      await tester.pumpWidget(
        host(
          Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  key: const Key('open_fest_btn'),
                  onPressed: () => showFestivalMessageDialog(
                    ctx,
                    channel: FestivalChannel.whatsapp,
                  ),
                  child: const Text('Open'),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('open_fest_btn')));
      await tester.pumpAndSettle();
      _collect(tester, '${scenario.name} / FestivalDialog', issues);

      // Verify exact calculation integrity across reports & active summary
      final report = appState.buildPeriodReport(
        periodType: ReportPeriodType.muster,
        cycleId: cycle.id,
      );
      expect(report.totalFeedAmount, closeTo(3750, 0.01));
      expect(report.totalPaymentsAmount, closeTo(1250, 0.01));
      expect(report.totalPendingBalance, closeTo(2500, 0.01));
      expect(
        appState.tenantFeeds.single.stockValue,
        closeTo(17 * 1250, 0.01),
      );

      expect(issues, isEmpty, reason: issues.join('\n'));
    });
  }
}

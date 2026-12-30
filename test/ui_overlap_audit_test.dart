import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/app_shell.dart';
import 'package:dairy_feed_saas/screens/manager_settings_screen.dart';
import 'package:dairy_feed_saas/screens/notifications_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';

class _AuditPrefs implements PreferencesService {
  _AuditPrefs(this._session, {this.language = AppLanguage.english});
  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  AppLanguage language;
  String _adminName = '';
  bool _appLock = false;
  UserSession _session;

  @override
  Future<AppLanguage> loadLanguage() async => language;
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
  Future<void> saveLanguage(AppLanguage lang) async => language = lang;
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

({
  InMemoryDairyRepository repo,
  DairyTenant tenant,
  ManagerProfile manager,
  FeedItem feed1,
  FeedItem feed2,
}) _seedStressRepo(DateTime today) {
  final repo = InMemoryDairyRepository(clockProvider: () => today);
  final tenant = repo.createTenant(
    name: 'Shree Siddheshwar Sahakari Dairy',
    marathiName: 'श्री सिद्धेश्वर सहकारी दूध डेअरी',
    location: 'Sangamner, Ahmednagar',
    phone: '9876543210',
    initialManagerName: 'Rutik Bhalke',
    initialManagerPhone: '9876543210',
    initialManagerEmail: 'rutik@test.com',
    initialManagerPassword: 'Password@123',
  );
  final manager =
      repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);

  final farmers = [
    repo.addFarmer(
      tenantId: tenant.id,
      name: 'Rameshwar Dnyaneshwar Patil',
      marathiName: 'रामेश्वर ज्ञानेश्वर पाटील',
      cattleGroupCode: 'M-101',
      phone: '9800000001',
    ),
    repo.addFarmer(
      tenantId: tenant.id,
      name: 'Suresh Baburao Deshmukh',
      marathiName: 'सुरेश बाबुराव देशमुख',
      cattleGroupCode: 'M-102',
      phone: '9800000002',
    ),
    repo.addFarmer(
      tenantId: tenant.id,
      name: 'Ganesh Kulkarni',
      marathiName: 'गणेश कुलकर्णी',
      cattleGroupCode: 'M-103',
      phone: '9800000003',
    ),
  ];

  final feed1 = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.pellets,
    nameEn: 'Hira Gold Premium Cattle Feed',
    nameMr: 'हिरा गोल्ड प्रीमियम पशुखाद्य गोणी',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 2350,
    initialStock: 100,
    lowStockThreshold: 20,
  );
  final feed2 = repo.addFeedItem(
    tenantId: tenant.id,
    type: FeedType.cottonseedCake,
    nameEn: 'Cottonseed Oil Cake',
    nameMr: 'सरकी ढेप विशेष',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 50,
    unitPrice: 1850,
    initialStock: 10,
    lowStockThreshold: 15, // Low stock!
  );
  repo.restockFeed(
    tenantId: tenant.id,
    feedItemId: feed1.id,
    quantityToAdd: 50,
    newUnitPrice: 2450,
    note: 'Shree Traders Bill #2026-9918',
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmers[0].id,
    feedItemId: feed1.id,
    quantity: 4,
    issuedDate: DateTime(2026, 12, 18, 9, 15),
  );
  repo.issueFeed(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmers[1].id,
    feedItemId: feed2.id,
    quantity: 3,
    issuedDate: DateTime(2026, 12, 30, 8, 45),
  );
  repo.recordPayment(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    farmerId: farmers[0].id,
    amount: 4000,
    paymentDate: DateTime(2026, 12, 20, 11, 0),
    mode: PaymentMode.upi,
  );
  repo.recordMusterSettlement(
    tenantId: tenant.id,
    musterCycleId: cycle.id,
    periodLabel: '1–15 Dec 2026',
    startDate: DateTime(2026, 12, 1),
    endDate: DateTime(2026, 12, 15),
    cuttingMode: MusterCuttingMode.bagWise,
    paymentMode: PaymentMode.adjustment,
    memberLines: const [],
  );

  return (
    repo: repo,
    tenant: tenant,
    manager: manager,
    feed1: feed1,
    feed2: feed2,
  );
}

List<String> _findOverlappingButtons(WidgetTester tester, String label) {
  final targets = <({Element el, Rect rect, String desc})>[];
  bool isInteractive(Widget w) =>
      w is FilledButton ||
      w is OutlinedButton ||
      w is TextButton ||
      w is IconButton ||
      w is ActionChip ||
      w is FilterChip ||
      w is ChoiceChip;

  // Scope checks to the topmost open modal/dialog route if one is showing,
  // ignoring obscured background pages sitting behind the modal barrier.
  final openDialog = find.byType(Dialog);
  final openAlert = find.byType(AlertDialog);
  final modalPicker = find.byKey(const Key('apply_date_range_btn'));
  Finder scope;
  if (openDialog.evaluate().isNotEmpty) {
    scope = openDialog.last;
  } else if (openAlert.evaluate().isNotEmpty) {
    scope = openAlert.last;
  } else if (modalPicker.evaluate().isNotEmpty) {
    // Period picker uses showGeneralDialog with a Material card (no Dialog).
    scope = find.ancestor(
      of: modalPicker.last,
      matching: find.byType(Material),
    ).first;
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
    targets.add((el: el, rect: rect, desc: '${el.widget.runtimeType}@${rect.left.round()},${rect.top.round()},${rect.width.round()}x${rect.height.round()}'));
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
        issues.add('[$label] Button overlap (${inter.width.round()}x${inter.height.round()}): ${a.desc} <-> ${b.desc}');
      }
    }
  }
  return issues;
}

Future<void> _collectOverflowErrors(
  WidgetTester tester,
  String screenLabel,
  List<String> issues,
) async {
  Object? err = tester.takeException();
  while (err != null) {
    issues.add('[$screenLabel] EXCEPTION: $err');
    err = tester.takeException();
  }
  issues.addAll(_findOverlappingButtons(tester, screenLabel));
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
  });

  for (final scenario in <({
    String name,
    Size size,
    AppLanguage lang,
    ThemeMode theme,
    double textScale,
  })>[
    (
      name: '360x800 EN Light 1.0x',
      size: const Size(360, 800),
      lang: AppLanguage.english,
      theme: ThemeMode.light,
      textScale: 1.0,
    ),
    (
      name: '360x800 MR Light 1.0x',
      size: const Size(360, 800),
      lang: AppLanguage.marathi,
      theme: ThemeMode.light,
      textScale: 1.0,
    ),
    (
      name: '320x640 MR Light 1.0x',
      size: const Size(320, 640),
      lang: AppLanguage.marathi,
      theme: ThemeMode.light,
      textScale: 1.0,
    ),
    (
      name: '360x800 MR Dark 1.15x',
      size: const Size(360, 800),
      lang: AppLanguage.marathi,
      theme: ThemeMode.dark,
      textScale: 1.15,
    ),
  ]) {
    testWidgets('UI audit: ${scenario.name}', (tester) async {
      tester.view.physicalSize = scenario.size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final today = DateTime(2026, 12, 30, 14, 0);
      final s = _seedStressRepo(today);
      final appState = AppState(
        repository: s.repo,
        preferences: _AuditPrefs(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.manager,
            role: UserRole.manager,
            activeTenantId: s.tenant.id,
            activeManagerId: s.manager.id,
          ),
          language: scenario.lang,
        ),
        authService: InMemoryAuthService(),
        clockProvider: () => today,
      );
      await appState.loadPreferences();
      final isMr = scenario.lang == AppLanguage.marathi;
      final issues = <String>[];

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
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
              child: const AppShell(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Home dashboard (active muster) + all 4 KPI detail popups
      await _collectOverflowErrors(tester, '${scenario.name} / Home', issues);
      for (final card in <({String key, String label})>[
        (key: 'dashboard_total_issued_card', label: 'FeedIssuedPopup'),
        (key: 'dashboard_payments_card', label: 'PaymentsPopup'),
        (key: 'dashboard_settled_card', label: 'SettledPopup'),
        (key: 'dashboard_pending_card', label: 'PendingPopup'),
      ]) {
        final f = find.byKey(Key(card.key));
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
        await _collectOverflowErrors(
          tester,
          '${scenario.name} / ${card.label}',
          issues,
        );
        await tester.tap(find.descendant(
          of: find.byType(Dialog).last,
          matching: find.text(isMr ? 'बंद करा' : 'Close'),
        ));
        await tester.pumpAndSettle();
      }

      // 1b. Home dashboard with Custom Date Range + Active Reset pill
      final periodBtn = find.byKey(const Key('dashboard_period_selector_btn'));
      await tester.scrollUntilVisible(
        periodBtn,
        -250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(periodBtn);
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / PeriodPicker-Muster',
        issues,
      );
      await tester.tap(find.text(isMr ? 'तारीख ते तारीख' : 'Date to Date'));
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / PeriodPicker-Dates',
        issues,
      );
      final applyBtn = find.byKey(const Key('apply_date_range_btn'));
      await tester.ensureVisible(applyBtn);
      await tester.pumpAndSettle();
      await tester.tap(applyBtn);
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / Home-DateRange',
        issues,
      );

      // 2. Feed Stock tab + Low Stock Alerts + All Stock History + per-feed History + Restock dialog
      await tester.tap(find.byIcon(Icons.inventory_2_outlined).first);
      await tester.pumpAndSettle();
      await _collectOverflowErrors(tester, '${scenario.name} / FeedStock', issues);

      await tester.tap(find.byKey(const Key('low_stock_alerts_card')));
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / LowStockAlertsPopup',
        issues,
      );
      await tester.tap(find.descendant(
        of: find.byType(AlertDialog).last,
        matching: find.text(isMr ? 'रद्द करा' : 'Cancel'),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('feed_all_stock_history_card')));
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / AllFeedStockHistoryPopup',
        issues,
      );
      await tester.tap(find.descendant(
        of: find.byType(Dialog).last,
        matching: find.text(isMr ? 'बंद करा' : 'Close'),
      ));
      await tester.pumpAndSettle();

      final historyBtn = find.byKey(Key('feed_history_btn_${s.feed1.id}'));
      await tester.ensureVisible(historyBtn);
      await tester.pumpAndSettle();
      await tester.tap(historyBtn);
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / FeedHistory-Log',
        issues,
      );
      await tester.tap(find.textContaining(isMr ? 'सक्रिय लॉट' : 'Active Lots'));
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / FeedHistory-Lots',
        issues,
      );
      await tester.tap(find.byKey(const Key('feed_history_restock_btn')));
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / RestockDialog',
        issues,
      );
      await tester.tap(find.text(isMr ? 'रद्द करा' : 'Cancel'));
      await tester.pumpAndSettle();

      // 3. Members tab
      await tester.tap(find.byIcon(Icons.people_outline_rounded).first);
      await tester.pumpAndSettle();
      await _collectOverflowErrors(tester, '${scenario.name} / Members', issues);

      // 4. Muster tab
      await tester.tap(find.byIcon(Icons.calendar_month_outlined).first);
      await tester.pumpAndSettle();
      await _collectOverflowErrors(tester, '${scenario.name} / Muster', issues);

      // 5. Reports tab (All + Member)
      await tester.tap(find.byIcon(Icons.assessment_outlined).first);
      await tester.pumpAndSettle();
      await _collectOverflowErrors(tester, '${scenario.name} / Reports-All', issues);
      await tester.tap(find.text(isMr ? 'सभासद अहवाल' : 'Member Report'));
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / Reports-Member',
        issues,
      );

      // 6. Notifications screen
      await tester.tap(find.byKey(const Key('appbar_notifications_btn')));
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / Notifications',
        issues,
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      // 7. Settings screen
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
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
              child: const ManagerSettingsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _collectOverflowErrors(tester, '${scenario.name} / Settings', issues);

      // Also NotificationsScreen standalone check
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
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
              child: const NotificationsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await _collectOverflowErrors(
        tester,
        '${scenario.name} / NotificationsStandalone',
        issues,
      );

      if (issues.isNotEmpty) {
        // Print every single issue clearly so we can fix all of them in one batch.
        debugPrint('===== UI ISSUES FOR ${scenario.name} (${issues.length}) =====');
        for (final issue in issues) {
          debugPrint(issue);
        }
      }
      expect(issues, isEmpty, reason: issues.join('\n'));
    });
  }
}

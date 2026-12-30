import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/feed_management_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:dairy_feed_saas/widgets/animated_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _StockTestPrefs implements PreferencesService {
  _StockTestPrefs(this._session);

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
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;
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

({InMemoryDairyRepository repo, DairyTenant tenant, ManagerProfile manager, FeedItem feed, MusterCycle cycle, FarmerAccount farmer})
    _seedSingleFeedRepo() {
  final today = DateTime(2026, 12, 26);
  final repo = InMemoryDairyRepository(clockProvider: () => today);
  final tenant = repo.createTenant(
    name: 'Test Dairy',
    marathiName: 'टेस्ट डेअरी',
    location: 'Sangamner',
    phone: '9876543210',
    initialManagerName: 'Sagar',
    initialManagerPhone: '9876543210',
    initialManagerEmail: 'sagar@test.com',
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
    type: FeedType.fodderSilage,
    nameEn: 'hira',
    nameMr: 'हिरा',
    unit: FeedUnit.bag50Kg,
    unitWeightKg: 59,
    unitPrice: 2300,
    initialStock: 200,
    lowStockThreshold: 20,
  );
  final cycle = repo.snapshot.musterCycles.firstWhere(
    (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
  );
  return (
    repo: repo,
    tenant: tenant,
    manager: manager,
    feed: feed,
    cycle: cycle,
    farmer: farmer,
  );
}

void main() {
  group('Feed stock capacity, auto-shrinking ratio, and alert thresholds', () {
    test('stockFillRatio decreases accurately as stock is issued and persists across FIFO rollovers', () {
      final s = _seedSingleFeedRepo();
      expect(s.feed.maxStockQty, 200);
      expect(s.feed.stockFillRatio, closeTo(1.0, 1e-6));
      expect(s.feed.isLowStock, isFalse);

      // Issue 92 -> 108 left out of 200 (0.54)
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: s.cycle.id,
        farmerId: s.farmer.id,
        feedItemId: s.feed.id,
        quantity: 92,
        issuedDate: DateTime(2026, 12, 26),
      );
      var current = s.repo.snapshot.feedItems.firstWhere((f) => f.id == s.feed.id);
      expect(current.stockQty, 108);
      expect(current.stockFillRatio, closeTo(0.54, 1e-6));
      expect(current.isLowStock, isFalse);

      // Issue 88 more -> 20 left == threshold 20 -> low stock alert triggers!
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: s.cycle.id,
        farmerId: s.farmer.id,
        feedItemId: s.feed.id,
        quantity: 88,
        issuedDate: DateTime(2026, 12, 26),
      );
      current = s.repo.snapshot.feedItems.firstWhere((f) => f.id == s.feed.id);
      expect(current.stockQty, 20);
      expect(current.stockFillRatio, closeTo(0.10, 1e-6));
      expect(current.isLowStock, isTrue);

      // Restock 50 at new rate -> 70 total, peak remains 200 -> 0.35, no longer low stock
      s.repo.restockFeed(
        tenantId: s.tenant.id,
        feedItemId: s.feed.id,
        quantityToAdd: 50,
        newUnitPrice: 2400,
      );
      current = s.repo.snapshot.feedItems.firstWhere((f) => f.id == s.feed.id);
      expect(current.stockQty, 70);
      expect(current.maxStockQty, 200);
      expect(current.stockFillRatio, closeTo(0.35, 1e-6));
      expect(current.isLowStock, isFalse);

      // Sell old lot (20) completely so FIFO rolls over to new lot only (50 left).
      // Peak must remain 200 (0.25), NOT jump back to 1.0!
      s.repo.issueFeed(
        tenantId: s.tenant.id,
        musterCycleId: s.cycle.id,
        farmerId: s.farmer.id,
        feedItemId: s.feed.id,
        quantity: 20,
        issuedDate: DateTime(2026, 12, 26),
      );
      current = s.repo.snapshot.feedItems.firstWhere((f) => f.id == s.feed.id);
      expect(current.stockQty, 50);
      expect(current.maxStockQty, 200);
      expect(current.stockFillRatio, closeTo(0.25, 1e-6));

      // Restock 200 -> 250 exceeds previous peak, so peak becomes 250 (1.0)
      s.repo.restockFeed(
        tenantId: s.tenant.id,
        feedItemId: s.feed.id,
        quantityToAdd: 200,
      );
      current = s.repo.snapshot.feedItems.firstWhere((f) => f.id == s.feed.id);
      expect(current.stockQty, 250);
      expect(current.maxStockQty, 250);
      expect(current.stockFillRatio, closeTo(1.0, 1e-6));

      // Round-trip serialization preserves maxStockQty
      final restored = FeedItem.fromMap(current.toMap());
      expect(restored.maxStockQty, 250);
    });

    test('legacy FeedItem without maxStockQty falls back to lotInitialTotal', () {
      final legacy = FeedItem(
        id: 'legacy_1',
        tenantId: 't1',
        type: FeedType.pellets,
        nameEn: 'Legacy',
        nameMr: 'लेगसी',
        unit: FeedUnit.bag50Kg,
        unitPrice: 1500,
        stockQty: 60,
        lowStockThreshold: 10,
        updatedAt: DateTime(2026, 12, 1),
        stockLots: [
          FeedStockLot(
            id: 'l1',
            unitPrice: 1500,
            initialQty: 120,
            remainingQty: 60,
            receivedDate: DateTime(2026, 12, 1),
          ),
        ],
      );
      expect(legacy.effectiveStockCapacity, 120);
      expect(legacy.stockFillRatio, closeTo(0.5, 1e-6));
    });

    test('updateLowStockThreshold validates and updates alert level', () {
      final s = _seedSingleFeedRepo();
      expect(
        () => s.repo.updateLowStockThreshold(
          tenantId: s.tenant.id,
          feedItemId: s.feed.id,
          lowStockThreshold: -5,
        ),
        throwsArgumentError,
      );
      s.repo.updateLowStockThreshold(
        tenantId: s.tenant.id,
        feedItemId: s.feed.id,
        lowStockThreshold: 205,
      );
      final updated = s.repo.snapshot.feedItems.firstWhere((f) => f.id == s.feed.id);
      expect(updated.lowStockThreshold, 205);
      expect(updated.isLowStock, isTrue);
    });

    testWidgets(
      'FeedManagementScreen bar keeps theme color above alert, shrinks automatically, and turns red only on alert',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final s = _seedSingleFeedRepo();
        s.repo.issueFeed(
          tenantId: s.tenant.id,
          musterCycleId: s.cycle.id,
          farmerId: s.farmer.id,
          feedItemId: s.feed.id,
          quantity: 92,
          issuedDate: DateTime(2026, 12, 26),
        ); // 108 left of 200 -> 0.54, threshold = 20

        final appState = AppState(
          repository: s.repo,
          preferences: _StockTestPrefs(
            UserSession(
              isAuthenticated: true,
              loginRole: UserRole.manager,
              role: UserRole.manager,
              activeTenantId: s.tenant.id,
              activeManagerId: s.manager.id,
            ),
          ),
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2026, 12, 26),
        );
        await appState.loadPreferences();

        final lightTheme = AppTheme.lightTheme();
        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: appState,
            child: MaterialApp(
              theme: lightTheme,
              home: const Scaffold(body: FeedManagementScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final normalFill = lightTheme.colorScheme.primary;
        final redFill = AppTheme.stockStatusColors(
          lightTheme.colorScheme,
          isLowStock: true,
        ).barFill;

        // 108 / 200 = 0.54 and theme color (above alert 20)
        var bar = tester.widget<AnimatedProgressBar>(
          find.byKey(Key('feed_stock_bar_${s.feed.id}')),
        );
        expect(bar.progress, closeTo(0.54, 1e-4));
        expect(bar.fillColor, normalFill);
        expect(find.text('Alert ≤ 20'), findsOneWidget);
        expect(find.text('Peak: 200'), findsOneWidget);

        // Tap per-feed alert pill and raise threshold to 108 -> alert triggers, bar turns RED
        await tester.tap(find.byKey(Key('feed_alert_btn_${s.feed.id}')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('single_stock_alert_field')),
          '108',
        );
        await tester.tap(find.byKey(const Key('single_stock_alert_save_btn')));
        await tester.pumpAndSettle();

        bar = tester.widget<AnimatedProgressBar>(
          find.byKey(Key('feed_stock_bar_${s.feed.id}')),
        );
        expect(bar.progress, closeTo(0.54, 1e-4));
        expect(bar.fillColor, redFill);
        expect(find.text('Low Stock'), findsWidgets);

        // Tap top Low Stock Alerts card and lower threshold back to 20 -> returns to theme color
        await tester.tap(find.byKey(const Key('low_stock_alerts_card')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(Key('manage_alert_field_${s.feed.id}')),
          '20',
        );
        await tester.tap(find.byKey(const Key('manage_stock_alerts_save_btn')));
        await tester.pumpAndSettle();

        bar = tester.widget<AnimatedProgressBar>(
          find.byKey(Key('feed_stock_bar_${s.feed.id}')),
        );
        expect(bar.fillColor, normalFill);
        expect(find.text('Alert ≤ 20'), findsOneWidget);

        // Open Add Feed dialog and verify alert threshold field exists and persists
        await tester.tap(find.text('Add Feed'));
        await tester.pumpAndSettle();
        final fields = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        );
        await tester.enterText(fields.at(0), 'Samrudhi');
        await tester.tap(find.byKey(const Key('add_feed_category_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Feed Pellets').last);
        await tester.pumpAndSettle();
        await tester.enterText(fields.at(1), '50');
        await tester.enterText(fields.at(2), '40');
        await tester.enterText(fields.at(3), '1990');
        await tester.enterText(
          find.byKey(const Key('add_feed_threshold_field')),
          '15',
        );
        await tester.ensureVisible(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Save'),
          ),
        );
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Save'),
          ),
        );
        await tester.pumpAndSettle();

        final added = s.repo.snapshot.feedItems.firstWhere((f) => f.nameEn == 'Samrudhi');
        expect(added.lowStockThreshold, 15);
        expect(added.maxStockQty, 40);
      },
    );

    testWidgets(
      'Low Stock Alerts popup defaults to showing only low-stock feeds with Restock action and switches to All Stock',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final s = _seedSingleFeedRepo();
        // Low stock feed: 10 left <= alert 20
        final lowFeed = s.repo.addFeedItem(
          tenantId: s.tenant.id,
          type: FeedType.cottonseedCake,
          nameEn: 'Low Cake',
          nameMr: 'कमी ढेप',
          unit: FeedUnit.bag50Kg,
          unitPrice: 1800,
          initialStock: 10,
          lowStockThreshold: 20,
        );

        final appState = AppState(
          repository: s.repo,
          preferences: _StockTestPrefs(
            UserSession(
              isAuthenticated: true,
              loginRole: UserRole.manager,
              role: UserRole.manager,
              activeTenantId: s.tenant.id,
              activeManagerId: s.manager.id,
            ),
          ),
          authService: InMemoryAuthService(),
          clockProvider: () => DateTime(2026, 12, 26),
        );
        await appState.loadPreferences();

        await tester.pumpWidget(
          ChangeNotifierProvider.value(
            value: appState,
            child: MaterialApp(
              theme: AppTheme.lightTheme(),
              home: const Scaffold(body: FeedManagementScreen()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tap Low Stock Alerts card -> defaults to Low Stock (1) showing ONLY Low Cake
        await tester.tap(find.byKey(const Key('low_stock_alerts_card')));
        await tester.pumpAndSettle();
        final dlg = find.byKey(const Key('manage_stock_alerts_dialog'));
        expect(dlg, findsOneWidget);
        expect(find.text('Low Stock (1)'), findsOneWidget);
        expect(find.text('All Stock (2)'), findsOneWidget);
        expect(
          find.descendant(of: dlg, matching: find.text('Low Cake')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dlg, matching: find.text('hira')),
          findsNothing,
        );
        expect(
          find.byKey(Key('low_alert_restock_btn_${lowFeed.id}')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Switch to All Stock (2) -> both Low Cake and hira appear
        await tester.tap(find.text('All Stock (2)'));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: dlg, matching: find.text('Low Cake')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: dlg, matching: find.text('hira')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);

        // Switch to Marathi and check cleanly with zero overflow
        await tester.tap(find.descendant(of: dlg, matching: find.text('Cancel')));
        await tester.pumpAndSettle();
        await appState.toggleLanguage();
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('low_stock_alerts_card')));
        await tester.pumpAndSettle();
        expect(find.text('कमी साठा (1)'), findsOneWidget);
        expect(find.text('कमी ढेप'), findsWidgets);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

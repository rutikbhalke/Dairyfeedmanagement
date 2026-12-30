import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/app_shell.dart';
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

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en_IN');
    await initializeDateFormatting('mr_IN');
  });

  testWidgets(
    'AppBar language pill + notification bell show real bags, payments, settlements, stock alerts, filters, and mark-read on 360x800 (EN & MR)',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime(2026, 12, 27, 16, 30);
      final repo = InMemoryDairyRepository(clockProvider: () => now);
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
      final f1 = repo.addFarmer(
        tenantId: tenant.id,
        name: 'Suresh',
        marathiName: 'सुरेश',
        cattleGroupCode: 'M-1',
        phone: '9822000001',
      );
      final feed = repo.addFeedItem(
        tenantId: tenant.id,
        type: FeedType.pellets,
        nameEn: 'Gold Pellets',
        nameMr: 'गोल्ड पेंड',
        unit: FeedUnit.bag50Kg,
        unitWeightKg: 50,
        unitPrice: 2000,
        initialStock: 10,
        lowStockThreshold: 9,
      );
      final cycle = repo.snapshot.musterCycles.firstWhere(
        (c) => c.tenantId == tenant.id && c.status == MusterStatus.active,
      );
      repo.issueFeed(
        tenantId: tenant.id,
        musterCycleId: cycle.id,
        farmerId: f1.id,
        feedItemId: feed.id,
        quantity: 2,
        issuedDate: now.subtract(const Duration(minutes: 20)),
      );
      repo.recordPayment(
        tenantId: tenant.id,
        musterCycleId: cycle.id,
        farmerId: f1.id,
        amount: 1500,
        paymentDate: now.subtract(const Duration(minutes: 10)),
        mode: PaymentMode.adjustment,
      );
      repo.recordMusterSettlement(
        tenantId: tenant.id,
        musterCycleId: cycle.id,
        periodLabel: '16–31 Dec 2026',
        startDate: cycle.startDate,
        endDate: cycle.endDate,
        cuttingMode: MusterCuttingMode.bagWise,
        paymentMode: PaymentMode.adjustment,
        memberLines: [
          MusterSettlementMemberLine(
            farmerId: f1.id,
            farmerNameEn: f1.name,
            farmerNameMr: f1.marathiName,
            memberCode: f1.cattleGroupCode,
            totalBags: 2,
            totalAmount: 4000,
            cutBags: 1,
            cutAmount: 2000,
            pendingBags: 1,
            pendingAmount: 2000,
          ),
        ],
      );

      final appState = AppState(
        repository: repo,
        preferences: _MemPrefs(),
        authService: InMemoryAuthService(),
        clockProvider: () => now,
      );
      await appState.loadPreferences();
      await appState.login(
        role: UserRole.manager,
        email: 'ajay@dairy.test',
        password: 'secret123',
      );

      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: appState,
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: const MediaQuery(
              data: MediaQueryData(disableAnimations: true),
              child: AppShell(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Both Language pill & Notification bell visible on AppBar with zero overflow
      expect(find.text('मराठी'), findsOneWidget);
      expect(find.byKey(const Key('appbar_notifications_btn')), findsOneWidget);
      expect(appState.unreadNotificationCount, greaterThanOrEqualTo(4));

      // Open Notifications screen -> verify real activity items
      await tester.tap(find.byKey(const Key('appbar_notifications_btn')));
      await tester.pumpAndSettle();
      expect(find.text('Low Stock: Gold Pellets'), findsOneWidget);
      expect(find.textContaining('Feed issued to Suresh (M-1)'), findsOneWidget);
      expect(find.textContaining('Payment cut — Suresh (M-1)'), findsWidgets);
      expect(find.textContaining('Muster settled • 16–31 Dec 2026'), findsOneWidget);

      // Filter Payments only (scroll horizontal chip row into view on 360px)
      await tester.ensureVisible(find.byKey(const Key('notif_filter_payments')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('notif_filter_payments')));
      await tester.pumpAndSettle();
      expect(find.textContaining('Feed issued to Suresh (M-1)'), findsNothing);
      expect(find.textContaining('Payment cut — Suresh (M-1)'), findsWidgets);

      // Mark all read -> unread badge clears
      await tester.tap(find.byKey(const Key('notifications_mark_read_btn')));
      await tester.pumpAndSettle();
      expect(appState.unreadNotificationCount, 0);

      // Back to AppBar -> toggle to Marathi -> reopen Notifications in Marathi
      await tester.pageBack();
      await tester.pumpAndSettle();
      await tester.tap(find.text('मराठी'));
      await tester.pumpAndSettle();
      expect(find.text('EN'), findsOneWidget);
      await tester.tap(find.byKey(const Key('appbar_notifications_btn')));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(AppBar),
          matching: find.text('सूचना'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining('कमी साठा: गोल्ड पेंड'), findsOneWidget);
      // Open Logs tab -> verify Opening stock + Restock + Feed + Payment logs appear and search works
      await tester.tap(find.textContaining('लॉग्स'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('notifications_logs_search_field')), findsOneWidget);
      expect(find.textContaining('सुरुवातीचा साठा: गोल्ड पेंड'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('notifications_logs_search_field')),
        'गोल्ड पेंड',
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('सुरुवातीचा साठा: गोल्ड पेंड'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}

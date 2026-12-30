import 'package:dairy_feed_saas/localization/app_strings.dart';
import 'package:dairy_feed_saas/main.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/native_messaging_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _MemPrefs implements PreferencesService {
  _MemPrefs(this._session);

  ThemeMode _theme = ThemeMode.light;
  AppLanguage _lang = AppLanguage.english;
  String _adminName = '';
  UserSession _session;

  @override
  Future<AppLanguage> loadLanguage() async => _lang;

  @override
  Future<UserSession> loadSession() async => _session;

  @override
  Future<ThemeMode> loadThemeMode() async => _theme;

  @override
  Future<String> loadAdminName() async => _adminName;

  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;

  @override
  Future<void> saveSession(UserSession session) async => _session = session;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;

  AppThemePreset _preset = AppThemePreset.skyBlue;

  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;

  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;

  @override
  Future<void> saveAdminName(String name) async => _adminName = name;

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

  setUp(() {
    NativeMessagingService.debugIsAndroidOverride = false;
  });

  tearDown(() {
    NativeMessagingService.debugIsAndroidOverride = null;
  });

  tearDown(() {
    ShareService.debugWhatsAppLauncher = null;
    ShareService.debugWebhookSender = null;
    ShareService.debugLocalScriptAutoSendChecker = null;
  });

  test('WhatsAppSendMode serializes cleanly and defaults to off', () {
    final repo = InMemoryDairyRepository(
      clockProvider: () => DateTime(2026, 12, 25),
    );
    final tenant = repo.createTenant(
      name: 'Test Dairy',
      marathiName: 'टेस्ट डेअरी',
      location: 'Pune',
      phone: '9800000000',
      initialManagerName: 'Ajay',
      initialManagerPhone: '9800000001',
    );
    expect(tenant.whatsappSendMode, WhatsAppSendMode.off);

    // Legacy Firestore map without field defaults cleanly to off
    final legacyMap = Map<String, dynamic>.from(tenant.toMap())
      ..remove('whatsappSendMode');
    expect(DairyTenant.fromMap(legacyMap).whatsappSendMode, WhatsAppSendMode.off);

    final directTenant = tenant.copyWith(
      whatsappSendMode: WhatsAppSendMode.direct,
    );
    expect(
      DairyTenant.fromMap(directTenant.toMap()).whatsappSendMode,
      WhatsAppSendMode.direct,
    );

    final manualTenant = tenant.copyWith(
      whatsappSendMode: WhatsAppSendMode.manual,
    );
    expect(
      DairyTenant.fromMap(manualTenant.toMap()).whatsappSendMode,
      WhatsAppSendMode.manual,
    );
  });

  test('buildFeedSaleReceiptText formats English and Marathi receipts cleanly', () {
    final repo = InMemoryDairyRepository(
      clockProvider: () => DateTime(2026, 12, 25),
    );
    final tenant = repo.createTenant(
      name: 'Sahyadri Dairy',
      marathiName: 'सह्याद्री डेअरी',
      location: 'Baramati',
      phone: '9822000100',
      initialManagerName: 'Rajesh',
      initialManagerPhone: '9822000101',
    );
    final farmer = repo.addFarmer(
      tenantId: tenant.id,
      name: 'Ramesh Kale',
      marathiName: 'रमेश काळे',
      cattleGroupCode: 'M-12',
      phone: '9823011223',
    );
    final feed = repo.addFeedItem(
      tenantId: tenant.id,
      type: FeedType.pellets,
      nameEn: 'Gold Feed',
      nameMr: 'गोल्ड फीड',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 1700,
      initialStock: 20,
      lowStockThreshold: 5,
    );
    final cycle = repo.snapshot.musterCycles
        .firstWhere((c) => c.tenantId == tenant.id);
    final entry = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: farmer.id,
      feedItemId: feed.id,
      quantity: 2,
      issuedDate: DateTime(2026, 12, 25),
      deferToNextMuster: true,
    );

    final enText = ShareService.buildFeedSaleReceiptText(
      tenant: tenant,
      member: farmer,
      entry: entry,
      updatedPendingBalance: 3400,
      language: AppLanguage.english,
      strings: StringsProvider.of(AppLanguage.english),
    );
    expect(enText, contains('Sahyadri Dairy'));
    expect(enText, contains('Ramesh Kale (M-12)'));
    expect(enText, contains('Gold Feed'));
    expect(enText, contains('₹3,400'));
    expect(enText, contains('Deferred to Next Muster'));

    final mrText = ShareService.buildFeedSaleReceiptText(
      tenant: tenant,
      member: farmer,
      entry: entry,
      updatedPendingBalance: 3400,
      language: AppLanguage.marathi,
      strings: StringsProvider.of(AppLanguage.marathi),
    );
    expect(mrText, contains('सह्याद्री डेअरी'));
    expect(mrText, contains('रमेश काळे (M-12)'));
    expect(mrText, contains('पशुखाद्य खरेदी पावती'));
  });

  testWidgets(
    'Settings WhatsApp mode (Off / Manual Send / Direct Send) controls bag purchase workflow end-to-end',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final launches = <({String? phone, String message})>[];
      ShareService.debugWhatsAppLauncher = ({
        required String message,
        String? phoneNumber,
      }) async {
        launches.add((phone: phoneNumber, message: message));
        return true;
      };

      final repo = InMemoryDairyRepository(
        clockProvider: () => DateTime(2026, 12, 25),
      );
      final tenant = repo.createTenant(
        name: 'Krishna Dairy',
        marathiName: 'कृष्णा डेअरी',
        location: 'Satara',
        phone: '9800000010',
        initialManagerName: 'Suresh',
        initialManagerPhone: '9800000011',
      );
      final manager =
          repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);
      repo.addFarmer(
        tenantId: tenant.id,
        name: 'Ramesh Kale',
        marathiName: 'रमेश काळे',
        cattleGroupCode: 'M-12',
        phone: '9823011223',
      );
      repo.addFeedItem(
        tenantId: tenant.id,
        type: FeedType.pellets,
        nameEn: 'Hira Feed',
        nameMr: 'हिरा फीड',
        unit: FeedUnit.bag50Kg,
        unitWeightKg: 50,
        unitPrice: 1500,
        initialStock: 50,
        lowStockThreshold: 5,
      );

      final prefs = _MemPrefs(
        UserSession(
          isAuthenticated: true,
          loginRole: UserRole.manager,
          role: UserRole.manager,
          activeTenantId: tenant.id,
          activeManagerId: manager.id,
        ),
      );
      final appState = AppState(
        repository: repo,
        preferences: prefs,
        authService: InMemoryAuthService(),
        clockProvider: () => DateTime(2026, 12, 25),
      );
      await appState.loadPreferences();

      await tester.pumpWidget(DairyFeedApp(appState: appState));
      await tester.pumpAndSettle();

      Future<void> sellOneBag() async {
        await tester.ensureVisible(find.text('Issue Feed').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Issue Feed').first);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('issue_farmer_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ramesh Kale (M-12)').last);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('issue_feed_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.textContaining('Hira Feed').last);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.byType(TextField),
          ).first,
          '1',
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byType(AlertDialog),
            matching: find.text('Save'),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('issue_step2_checkbox')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('issue_step2_confirm')));
        await tester.pumpAndSettle();
      }

      // 1. Default mode = Off -> no WhatsApp launch, no prompt dialog
      expect(appState.whatsappSendMode, WhatsAppSendMode.off);
      await sellOneBag();
      expect(launches, isEmpty);
      expect(find.byKey(const Key('manual_send_whatsapp_btn')), findsNothing);
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 2. Settings -> select Manual Send -> Save Settings
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('whatsapp_mode_manual')));
      await tester.pumpAndSettle();
      expect(find.text('WhatsApp Feed Receipt'), findsOneWidget);
      await tester.tap(find.byKey(const Key('whatsapp_mode_manual')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Save Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(appState.whatsappSendMode, WhatsAppSendMode.manual);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Sell bag in Manual Send -> prompt dialog opens, NO auto-launch yet
      await sellOneBag();
      expect(launches, isEmpty);
      expect(find.byKey(const Key('manual_send_whatsapp_btn')), findsOneWidget);
      expect(find.text('Feed Purchase Receipt'), findsOneWidget);
      await tester.tap(find.byKey(const Key('manual_send_whatsapp_btn')));
      await tester.pumpAndSettle();
      expect(launches, hasLength(1));
      expect(launches.last.phone, '9823011223');
      expect(launches.last.message, contains('Hira Feed'));
      expect(launches.last.message, contains('₹1,500'));
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 3. Settings -> select Direct Send -> verify NO webhook URL box/red error -> Save Settings
      ShareService.debugLocalScriptAutoSendChecker = ({
        required FestivalChannel channel,
      }) async =>
          false;
      ShareService.debugWebhookSender = ({
        required String webhookUrl,
        required Map<String, dynamic> payload,
      }) async =>
          false;
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('whatsapp_mode_direct')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('whatsapp_mode_direct')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('whatsapp_webhook_url_field')), findsNothing);
      expect(find.byKey(const Key('whatsapp_permission_row')), findsOneWidget);
      await tester.ensureVisible(find.text('Save Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(appState.whatsappSendMode, WhatsAppSendMode.direct);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Sell bag in Direct Send (local script offline) -> falls back to opening WhatsApp chat automatically
      await sellOneBag();
      expect(launches, hasLength(2));
      expect(launches.last.phone, '9823011223');
      expect(launches.last.message, contains('₹4,500')); // 3 * 1500 total muster pending
      expect(
        find.text('WhatsApp opened with receipt ready to send.'),
        findsOneWidget,
      );
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 4. Built-in free local script online -> Direct Send posts to 127.0.0.1:3456 & stays RIGHT in app!
      final webhookCalls = <({String url, Map<String, dynamic> payload})>[];
      ShareService.debugWebhookSender = ({
        required String webhookUrl,
        required Map<String, dynamic> payload,
      }) async {
        webhookCalls.add((url: webhookUrl, payload: payload));
        return true;
      };

      await sellOneBag();
      expect(webhookCalls, hasLength(1));
      expect(webhookCalls.last.url, ShareService.defaultWhatsAppScriptUrl);
      expect(webhookCalls.last.payload['to'], '919823011223');
      expect(webhookCalls.last.payload['totalAmount'], 1500);
      expect(launches, hasLength(2)); // Did NOT leave app!
      expect(
        find.text('WhatsApp receipt sent directly!'),
        findsOneWidget,
      );
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 5. Partial payment workflow: pending ₹6,000, pay ₹2,500 -> ₹3,500 remains pending on account!
      await tester.ensureVisible(find.text('Record Payment').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Record Payment').first);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('payment_remaining_preview')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('payment_amount_field')),
        '2500',
      );
      await tester.pumpAndSettle();
      expect(find.text('Remaining on Account'), findsOneWidget);
      expect(find.text('₹3,500'), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Save'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('Payment saved! Remaining pending: ₹3,500'),
        findsOneWidget,
      );
      expect(
        appState.farmerMusterSummaries.first.netPendingBalance,
        3500,
      );
    },
  );
}

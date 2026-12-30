import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/manager_settings_screen.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/native_messaging_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:dairy_feed_saas/widgets/action_dialogs.dart';
import 'package:dairy_feed_saas/widgets/festival_message_dialog.dart';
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

  tearDown(() {
    NativeMessagingService.debugIsAndroidOverride = null;
    NativeMessagingService.debugIsSmsPermissionGranted = null;
    NativeMessagingService.debugRequestSmsPermission = null;
    NativeMessagingService.debugSendSmsDirect = null;
    NativeMessagingService.debugIsWhatsAppAutoSendEnabled = null;
    NativeMessagingService.debugOpenAccessibilitySettings = null;
    NativeMessagingService.debugSendWhatsAppAuto = null;
  });

  testWidgets('Settings removes script fallback box and prompts real Android SMS & WhatsApp Accessibility permissions on Direct Send', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var smsRequested = false;
    var openedAccessibility = false;
    NativeMessagingService.debugIsAndroidOverride = true;
    NativeMessagingService.debugIsSmsPermissionGranted = () async => false;
    NativeMessagingService.debugRequestSmsPermission = () async {
      smsRequested = true;
      return true;
    };
    NativeMessagingService.debugIsWhatsAppAutoSendEnabled = () async => false;
    NativeMessagingService.debugOpenAccessibilitySettings = () async {
      openedAccessibility = true;
      return true;
    };

    final repo = InMemoryDairyRepository();
    repo.createTenant(
      name: 'Ambamata Dairy',
      marathiName: 'अंबामाता डेअरी',
      location: 'Sangamner',
      phone: '9800000001',
      initialManagerName: 'Ajay',
      initialManagerPhone: '9800000002',
      initialManagerEmail: 'ajay@dairy.test',
      initialManagerPassword: 'secret123',
    );
    final appState = AppState(
      repository: repo,
      preferences: _MemPrefs(),
      authService: InMemoryAuthService(),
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
          home: const ManagerSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Tap WhatsApp Direct Send -> opens Accessibility permission prompt
    await tester.scrollUntilVisible(
      find.byKey(const Key('whatsapp_mode_direct')),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(const Key('whatsapp_mode_direct')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('whatsapp_mode_direct')));
    await tester.pumpAndSettle();

    expect(find.text('Enable WhatsApp Auto-Send'), findsOneWidget);
    await tester.tap(find.text('Open Settings'));
    await tester.pumpAndSettle();
    expect(openedAccessibility, isTrue);

    // Script fallback text is completely removed!
    expect(find.textContaining('start_free_relay.bat'), findsNothing);
    expect(find.textContaining('Fallback Mode'), findsNothing);
    expect(find.byKey(const Key('whatsapp_permission_row')), findsOneWidget);

    // Tap SMS Direct Send -> immediately requests Android SEND_SMS permission
    await tester.ensureVisible(find.byKey(const Key('sms_mode_direct')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('sms_mode_direct')));
    await tester.pumpAndSettle();
    expect(smsRequested, isTrue);
    expect(find.text('Background SMS Ready'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('ShareService uses native Android background SMS & WhatsApp auto-send first', () async {
    String? sentSms;
    String? sentWa;
    NativeMessagingService.debugIsAndroidOverride = true;
    NativeMessagingService.debugSendSmsDirect = (p, m) async {
      sentSms = '$p:$m';
      return true;
    };
    NativeMessagingService.debugSendWhatsAppAuto = (p, m) async {
      sentWa = '$p:$m';
      return true;
    };

    expect(
      await ShareService.sendFestivalViaWebhook(
        webhookUrl: ShareService.defaultSmsScriptUrl,
        phoneNumber: '9822000001',
        message: 'Happy Diwali',
        memberName: 'Ram',
        memberId: 'M-1',
        dairyName: 'DairyBook',
        channel: FestivalChannel.sms,
      ),
      isTrue,
    );
    expect(sentSms, '919822000001:Happy Diwali');

    expect(
      await ShareService.sendFestivalViaWebhook(
        webhookUrl: ShareService.defaultWhatsAppScriptUrl,
        phoneNumber: '9822000001',
        message: 'Namaskar',
        memberName: 'Ram',
        memberId: 'M-1',
        dairyName: 'DairyBook',
        channel: FestivalChannel.whatsapp,
      ),
      isTrue,
    );
    expect(sentWa, '919822000001:Namaskar');
  });

  testWidgets('Android Direct Send sends bag-sale receipt via both WhatsApp auto-send & silent SIM SMS', (tester) async {
    final waSent = <({String phone, String msg})>[];
    final smsSent = <({String phone, String msg})>[];
    NativeMessagingService.debugIsAndroidOverride = true;
    NativeMessagingService.debugIsWhatsAppAutoSendEnabled = () async => true;
    NativeMessagingService.debugIsSmsPermissionGranted = () async => true;
    NativeMessagingService.debugSendWhatsAppAuto = (p, m) async {
      waSent.add((phone: p, msg: m));
      return true;
    };
    NativeMessagingService.debugSendSmsDirect = (p, m) async {
      smsSent.add((phone: p, msg: m));
      return true;
    };

    final repo = InMemoryDairyRepository(clockProvider: () => DateTime(2026, 12, 27));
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
    repo.updateTenantSettings(
      tenantId: tenant.id,
      ownerOrManagerName: 'Ajay',
      contactNo: '9800000002',
      musterFrequency: MusterFrequency.days15,
      whatsappSendMode: WhatsAppSendMode.direct,
      smsSendMode: SmsSendMode.direct,
    );
    repo.addFarmer(
      tenantId: tenant.id,
      name: 'Ram',
      marathiName: 'राम',
      cattleGroupCode: 'M-1',
      phone: '9822000001',
    );
    repo.addFeedItem(
      tenantId: tenant.id,
      type: FeedType.pellets,
      nameEn: 'Hira',
      nameMr: 'हिरा',
      unit: FeedUnit.bag50Kg,
      unitWeightKg: 50,
      unitPrice: 2300,
      initialStock: 10,
      lowStockThreshold: 2,
    );

    final appState = AppState(
      repository: repo,
      preferences: _MemPrefs(),
      authService: InMemoryAuthService(),
      clockProvider: () => DateTime(2026, 12, 27),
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
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: FilledButton(
                  key: const Key('test_issue_btn'),
                  onPressed: () => showIssueFeedDialog(ctx),
                  child: const Text('Issue'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Issue 1 bag (qty defaults to '1') -> pick farmer & feed -> Save -> Step 2 confirm!
    await tester.tap(find.byKey(const Key('test_issue_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue_farmer_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ram (M-1)').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue_feed_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Hira').last);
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

    expect(waSent, hasLength(1));
    expect(waSent.first.phone, '919822000001');
    expect(waSent.first.msg, contains('Hira'));
    expect(waSent.first.msg, contains('₹2,300'));
    expect(smsSent, hasLength(1));
    expect(smsSent.first.phone, '919822000001');
    expect(smsSent.first.msg, contains('₹2,300'));
  });

  testWidgets('SMS Festival Msg detects Android SEND_SMS permission and auto-sends to unique valid members', (tester) async {
    final smsSent = <({String phone, String msg})>[];
    NativeMessagingService.debugIsAndroidOverride = true;
    NativeMessagingService.debugIsSmsPermissionGranted = () async => true;
    NativeMessagingService.debugSendSmsDirect = (p, m) async {
      smsSent.add((phone: p, msg: m));
      return true;
    };
    ShareService.debugFestivalDelayFn = (_) async {};

    final repo = InMemoryDairyRepository(clockProvider: () => DateTime(2026, 12, 27));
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
    repo.addFarmer(tenantId: tenant.id, name: 'Ram', marathiName: 'राम', cattleGroupCode: 'M-1', phone: '9822000001');
    repo.addFarmer(tenantId: tenant.id, name: 'Sham', marathiName: 'शाम', cattleGroupCode: 'M-2', phone: '9822000002');
    repo.addFarmer(tenantId: tenant.id, name: 'Dup', marathiName: 'डुप्लिकेट', cattleGroupCode: 'M-3', phone: '9822000001');
    repo.addFarmer(tenantId: tenant.id, name: 'Bad', marathiName: 'चुकीचा', cattleGroupCode: 'M-4', phone: '123');

    final appState = AppState(
      repository: repo,
      preferences: _MemPrefs(),
      authService: InMemoryAuthService(),
      clockProvider: () => DateTime(2026, 12, 27),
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
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: FilledButton(
                  key: const Key('open_sms_fest'),
                  onPressed: () => showFestivalMessageDialog(
                    ctx,
                    channel: FestivalChannel.sms,
                  ),
                  child: const Text('Festival SMS'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('open_sms_fest')));
    await tester.pumpAndSettle();

    // Auto-send button enabled automatically because SEND_SMS permission is granted!
    expect(find.byKey(const Key('festival_send_all_btn')), findsOneWidget);
    await tester.tap(find.byKey(const Key('festival_send_all_btn')));
    await tester.pumpAndSettle();

    expect(smsSent, hasLength(2));
    expect(smsSent.map((e) => e.phone).toList(), ['919822000001', '919822000002']);
    expect(smsSent.first.msg, contains('राम'));
    expect(smsSent.last.msg, contains('शाम'));
    ShareService.debugFestivalDelayFn = null;
  });

  testWidgets('WhatsApp Festival Msg prompts Accessibility permission inside dialog when off, and uses ban-safe delay + jitter when enabled', (tester) async {
    var openedSettings = false;
    final waSent = <String>[];
    final delays = <Duration>[];
    final waitingStates = <bool>[];
    NativeMessagingService.debugIsAndroidOverride = true;
    NativeMessagingService.debugIsWhatsAppAutoSendEnabled = () async => false;
    NativeMessagingService.debugOpenAccessibilitySettings = () async {
      openedSettings = true;
      return true;
    };
    NativeMessagingService.debugSendWhatsAppAuto = (p, m) async {
      waSent.add(p);
      return true;
    };

    final repo = InMemoryDairyRepository(clockProvider: () => DateTime(2026, 12, 27));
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
    repo.addFarmer(tenantId: tenant.id, name: 'Ram', marathiName: 'राम', cattleGroupCode: 'M-1', phone: '9822000001');
    repo.addFarmer(tenantId: tenant.id, name: 'Sham', marathiName: 'शाम', cattleGroupCode: 'M-2', phone: '9822000002');

    final appState = AppState(
      repository: repo,
      preferences: _MemPrefs(),
      authService: InMemoryAuthService(),
      clockProvider: () => DateTime(2026, 12, 27),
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
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: FilledButton(
                  key: const Key('open_wa_fest'),
                  onPressed: () => showFestivalMessageDialog(
                    ctx,
                    channel: FestivalChannel.whatsapp,
                  ),
                  child: const Text('Festival WA'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('open_wa_fest')));
    await tester.pumpAndSettle();

    // Permission card shown inside Festival dialog -> tapping Enable opens Accessibility Settings!
    expect(find.byKey(const Key('festival_permission_card')), findsOneWidget);
    await tester.tap(find.byKey(const Key('festival_request_permission_btn')));
    await tester.pumpAndSettle();
    expect(openedSettings, isTrue);

    // Enable Accessibility and simulate returning to app (resumed) -> card disappears & ban-safe 6s delay shown!
    NativeMessagingService.debugIsWhatsAppAutoSendEnabled = () async => true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('festival_permission_card')), findsNothing);
    expect(find.byKey(const Key('festival_delay_6s')), findsOneWidget);
    expect(find.byKey(const Key('festival_delay_12s')), findsOneWidget);

    // Verify sendFestivalBroadcast enforces ban-safe randomized jitter (6s -> 7.0s..9.5s) and emits waitingNext!
    await ShareService.sendFestivalBroadcast(
      channel: FestivalChannel.whatsapp,
      webhookUrl: ShareService.defaultWhatsAppScriptUrl,
      template: 'नमस्कार {name}',
      members: appState.tenantFarmers,
      tenant: appState.activeTenant,
      fallbackDairyName: 'DairyBook',
      baseDelay: const Duration(seconds: 6),
      addJitter: true,
      delayFn: (d) async => delays.add(d),
      onProgress: (p) => waitingStates.add(p.waitingNext),
    );
    expect(waSent, ['919822000001', '919822000002']);
    expect(delays, hasLength(1));
    expect(delays.first.inMilliseconds, inInclusiveRange(7000, 9500));
    expect(waitingStates, contains(true));
  });
}

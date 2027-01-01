import 'package:dairy_feed_saas/localization/app_strings.dart';
import 'package:dairy_feed_saas/main.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/screens/dairy_tenant_detail_screen.dart';
import 'package:dairy_feed_saas/screens/manager_settings_screen.dart';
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
  _MemPrefs(this._session);

  ThemeMode _theme = ThemeMode.light;
  AppLanguage _lang = AppLanguage.english;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  String _adminName = '';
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
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;

  @override
  Future<void> saveSession(UserSession session) async => _session = session;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;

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
    ShareService.debugWhatsAppLauncher = null;
    ShareService.debugWebhookSender = null;
    ShareService.debugSmsLauncher = null;
    ShareService.debugSmsWebhookSender = null;
    ShareService.debugFestivalDelayFn = null;
    ShareService.debugLocalScriptAutoSendChecker = null;
  });

  test('SMS and festival settings serialize cleanly and default safely for legacy docs', () {
    final repo = InMemoryDairyRepository(
      clockProvider: () => DateTime(2026, 12, 25),
    );
    final tenant = repo.createTenant(
      name: 'Shivneri Dairy',
      marathiName: 'शिवनेरी डेअरी',
      location: 'Junnar',
      phone: '9800000000',
      initialManagerName: 'Ajay',
      initialManagerPhone: '9800000001',
    );
    expect(tenant.smsSendMode, SmsSendMode.off);
    expect(tenant.smsWebhookUrl, '');
    expect(tenant.whatsappFestivalMessage, '');
    expect(tenant.smsFestivalMessage, '');

    final legacyMap = Map<String, dynamic>.from(tenant.toMap())
      ..remove('smsSendMode')
      ..remove('smsWebhookUrl')
      ..remove('whatsappFestivalMessage')
      ..remove('smsFestivalMessage');
    final parsedLegacy = DairyTenant.fromMap(legacyMap);
    expect(parsedLegacy.smsSendMode, SmsSendMode.off);
    expect(parsedLegacy.smsWebhookUrl, '');
    expect(parsedLegacy.whatsappFestivalMessage, '');
    expect(parsedLegacy.smsFestivalMessage, '');

    final updated = tenant.copyWith(
      whatsappSendMode: WhatsAppSendMode.direct,
      whatsappFestivalMessage: 'दिवाळीच्या हार्दिक शुभेच्छा {name}!',
      smsSendMode: SmsSendMode.direct,
      smsWebhookUrl: 'https://example.com/sms',
      smsFestivalMessage: 'सणाच्या शुभेच्छा {name} - {dairy}',
    );
    final roundTrip = DairyTenant.fromMap(updated.toMap());
    expect(roundTrip.whatsappFestivalMessage, 'दिवाळीच्या हार्दिक शुभेच्छा {name}!');
    expect(roundTrip.smsSendMode, SmsSendMode.direct);
    expect(roundTrip.smsWebhookUrl, 'https://example.com/sms');
    expect(roundTrip.smsFestivalMessage, 'सणाच्या शुभेच्छा {name} - {dairy}');
  });

  test('Security checks, phone validation, deduplication, and plain SMS receipt formatting', () {
    expect(ShareService.isSecureWebhookUrl(''), isTrue);
    expect(ShareService.isSecureWebhookUrl('https://hook.example.com/send'), isTrue);
    expect(ShareService.isSecureWebhookUrl('http://localhost:3000/send'), isTrue);
    expect(ShareService.isSecureWebhookUrl('http://127.0.0.1:8080/send'), isTrue);
    expect(ShareService.isSecureWebhookUrl('http://evil.example.com/send'), isFalse);
    expect(ShareService.isSecureWebhookUrl('ftp://example.com/send'), isFalse);

    expect(ShareService.isValidPhoneNumber('9823011223'), isTrue);
    expect(ShareService.isValidPhoneNumber('+91 98230 11223'), isTrue);
    expect(ShareService.isValidPhoneNumber('12345'), isFalse);
    expect(ShareService.isValidPhoneNumber(''), isFalse);

    final members = [
      const FarmerAccount(
        id: 'f1',
        tenantId: 't1',
        name: 'Ramesh',
        marathiName: 'रमेश',
        cattleGroupCode: 'M-1',
        phone: '9823011223',
      ),
      const FarmerAccount(
        id: 'f2',
        tenantId: 't1',
        name: 'Suresh',
        marathiName: 'सुरेश',
        cattleGroupCode: 'M-2',
        phone: '+91 98230 11223', // duplicate of f1
      ),
      const FarmerAccount(
        id: 'f3',
        tenantId: 't1',
        name: 'Invalid',
        marathiName: 'अवैध',
        cattleGroupCode: 'M-3',
        phone: '123',
      ),
      const FarmerAccount(
        id: 'f4',
        tenantId: 't1',
        name: 'Ganesh',
        marathiName: 'गणेश',
        cattleGroupCode: 'M-4',
        phone: '09876543210',
      ),
    ];

    final prepared = ShareService.prepareFestivalRecipients(members);
    expect(prepared.valid.map((v) => v.normalizedPhone).toList(), [
      '919823011223',
      '919876543210',
    ]);
    expect(prepared.skipped, hasLength(2));
    expect(prepared.skipped[0].reason, 'duplicate_phone');
    expect(prepared.skipped[1].reason, 'invalid_phone');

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
    final cycle =
        repo.snapshot.musterCycles.firstWhere((c) => c.tenantId == tenant.id);
    final entry = repo.issueFeed(
      tenantId: tenant.id,
      musterCycleId: cycle.id,
      farmerId: farmer.id,
      feedItemId: feed.id,
      quantity: 1,
      issuedDate: DateTime(2026, 12, 25),
    );

    final plain = ShareService.buildFeedSaleReceiptText(
      tenant: tenant,
      member: farmer,
      entry: entry,
      updatedPendingBalance: 1700,
      language: AppLanguage.english,
      strings: StringsProvider.of(AppLanguage.english),
      plainText: true,
    );
    expect(plain, isNot(contains('*')));
    expect(plain, isNot(contains('━━━')));
    expect(plain, contains('Sahyadri Dairy'));
    expect(plain, contains('₹1,700'));
  });

  test('sendFestivalBroadcast sends strictly one by one with pacing, handles failures and cancellation', () async {
    final calls = <Map<String, dynamic>>[];
    final delays = <Duration>[];
    var cancel = false;

    ShareService.debugWebhookSender = ({
      required String webhookUrl,
      required Map<String, dynamic> payload,
    }) async {
      calls.add(payload);
      // Fail 2nd recipient
      return calls.length != 2;
    };

    final tenant = DairyTenant(
      id: 't1',
      name: 'Test',
      marathiName: 'कृष्णा डेअरी',
      location: 'Satara',
      phone: '9800000000',
      license: DairyLicense(
        tenantId: 't1',
        licenseKey: 'DAIRY-2026-AAAAA',
        issueDate: _fixedDate,
        expiryDate: _fixedExpiry,
        status: LicenseStatus.active,
      ),
      createdAt: _fixedDate,
    );

    final members = [
      const FarmerAccount(
        id: '1',
        tenantId: 't1',
        name: 'A',
        marathiName: 'रमेश',
        cattleGroupCode: 'M-1',
        phone: '9800000001',
      ),
      const FarmerAccount(
        id: '2',
        tenantId: 't1',
        name: 'B',
        marathiName: 'सुरेश',
        cattleGroupCode: 'M-2',
        phone: '9800000002',
      ),
      const FarmerAccount(
        id: '3',
        tenantId: 't1',
        name: 'C',
        marathiName: 'गणेश',
        cattleGroupCode: 'M-3',
        phone: '9800000003',
      ),
      const FarmerAccount(
        id: '4',
        tenantId: 't1',
        name: 'Dup',
        marathiName: 'डुप्लिकेट',
        cattleGroupCode: 'M-4',
        phone: '+91 9800000001',
      ),
    ];

    final result = await ShareService.sendFestivalBroadcast(
      channel: FestivalChannel.whatsapp,
      webhookUrl: 'https://example.com/wa',
      template: 'नमस्कार {name}, शुभेच्छा! - {dairy}',
      members: members,
      tenant: tenant,
      fallbackDairyName: 'डेअरीबुक',
      baseDelay: const Duration(seconds: 4),
      addJitter: false,
      delayFn: (d) async => delays.add(d),
    );

    expect(result.done, isTrue);
    expect(result.cancelled, isFalse);
    expect(result.total, 3);
    expect(result.sent, 2);
    expect(result.failed, 1);
    expect(result.skipped, 1);
    expect(delays, hasLength(2));
    expect(delays, everyElement(const Duration(seconds: 4)));
    expect(calls[0]['type'], 'festival');
    expect(calls[0]['message'], 'नमस्कार रमेश, शुभेच्छा! - कृष्णा डेअरी');
    expect(calls[1]['message'], 'नमस्कार सुरेश, शुभेच्छा! - कृष्णा डेअरी');
    expect(calls[2]['message'], 'नमस्कार गणेश, शुभेच्छा! - कृष्णा डेअरी');

    // Cancellation stops before sending remaining members
    calls.clear();
    delays.clear();
    final cancelResult = await ShareService.sendFestivalBroadcast(
      channel: FestivalChannel.whatsapp,
      webhookUrl: 'https://example.com/wa',
      template: 'नमस्कार {name}',
      members: members,
      tenant: tenant,
      fallbackDairyName: 'डेअरीबुक',
      baseDelay: const Duration(seconds: 4),
      addJitter: false,
      isCancelled: () => cancel,
      delayFn: (d) async {
        delays.add(d);
        cancel = true;
      },
    );
    expect(cancelResult.cancelled, isTrue);
    expect(calls, hasLength(1));
  });

  testWidgets(
    'Festival Msg shows only on Direct Send, saves Marathi template, sends safely one-by-one, and SMS matches WhatsApp UX on 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final waLaunches = <({String? phone, String message})>[];
      final smsLaunches = <({String phone, String message})>[];
      final waWebhooks = <Map<String, dynamic>>[];
      final smsWebhooks = <Map<String, dynamic>>[];

      ShareService.debugWhatsAppLauncher = ({
        required String message,
        String? phoneNumber,
      }) async {
        waLaunches.add((phone: phoneNumber, message: message));
        return true;
      };
      ShareService.debugSmsLauncher = ({
        required String message,
        required String phoneNumber,
      }) async {
        smsLaunches.add((phone: phoneNumber, message: message));
        return true;
      };
      ShareService.debugWebhookSender = ({
        required String webhookUrl,
        required Map<String, dynamic> payload,
      }) async {
        waWebhooks.add(payload);
        return true;
      };
      ShareService.debugSmsWebhookSender = ({
        required String webhookUrl,
        required Map<String, dynamic> payload,
      }) async {
        smsWebhooks.add(payload);
        return true;
      };
      ShareService.debugFestivalDelayFn = (_) async {};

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
        cattleGroupCode: 'M-1',
        phone: '9823011223',
      );
      repo.addFarmer(
        tenantId: tenant.id,
        name: 'Suresh Patil',
        marathiName: 'सुरेश पाटील',
        cattleGroupCode: 'M-2',
        phone: '9823011224',
      );
      repo.addFarmer(
        tenantId: tenant.id,
        name: 'Dup Phone',
        marathiName: 'डुप्लिकेट नंबर',
        cattleGroupCode: 'M-3',
        phone: '+91 9823011223',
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

      // Open Settings
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -700));
      await tester.pumpAndSettle();

      // Festival buttons are HIDDEN on Off and Manual Send
      expect(find.byKey(const Key('whatsapp_festival_msg_btn')), findsNothing);
      expect(find.byKey(const Key('sms_festival_msg_btn')), findsNothing);

      await tester.ensureVisible(find.byKey(const Key('whatsapp_mode_manual')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('whatsapp_mode_manual')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('whatsapp_festival_msg_btn')), findsNothing);

      // Select WhatsApp Direct Send -> Festival Msg button APPEARS, NO URL text box / red HTTPS warning!
      ShareService.debugLocalScriptAutoSendChecker = ({
        required FestivalChannel channel,
      }) async =>
          false;
      await tester.tap(find.byKey(const Key('whatsapp_mode_direct')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('whatsapp_festival_msg_btn')), findsOneWidget);
      expect(find.byKey(const Key('whatsapp_webhook_url_field')), findsNothing);
      expect(find.byKey(const Key('whatsapp_permission_row')), findsOneWidget);
      expect(find.textContaining('Use an HTTPS URL'), findsNothing);

      // Script offline -> open Festival Msg popup -> manual safe queue mode!
      await tester.ensureVisible(find.byKey(const Key('whatsapp_festival_msg_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('whatsapp_festival_msg_btn')));
      await tester.pumpAndSettle();

      // Verify left-to-right horizontal festival templates bar including New Year + all 20 templates
      expect(find.byKey(const Key('festival_message_input')), findsOneWidget);
      final presetScroll = find.byKey(const Key('festival_presets_horizontal_scroll'));
      expect(presetScroll, findsOneWidget);
      expect(
        tester.widget<SingleChildScrollView>(presetScroll).scrollDirection,
        Axis.horizontal,
      );
      expect(ShareService.marathiFestivalPresets.length, 20);
      await tester.tap(find.byKey(const Key('festival_preset_new_year')));
      await tester.pumpAndSettle();
      expect(find.textContaining('नवीन वर्षाच्या आपणास व आपल्या परिवारास हार्दिक शुभेच्छा'), findsWidgets);

      // Scroll left-to-right all the way to Christmas preset
      final christmasPreset = find.byKey(const Key('festival_preset_christmas'));
      await tester.scrollUntilVisible(
        christmasPreset,
        250,
        scrollable: find.descendant(
          of: presetScroll,
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(christmasPreset);
      await tester.pumpAndSettle();
      expect(find.textContaining('नाताळच्या हार्दिक शुभेच्छा'), findsWidgets);

      // Scroll back left to Diwali preset, verify preview, save template
      final diwaliPreset = find.byKey(const Key('festival_preset_diwali'));
      await tester.scrollUntilVisible(
        diwaliPreset,
        -250,
        scrollable: find.descendant(
          of: presetScroll,
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(diwaliPreset);
      await tester.pumpAndSettle();
      expect(find.textContaining('दीपावलीच्या हार्दिक शुभेच्छा'), findsWidgets);
      await tester.tap(find.byKey(const Key('festival_save_template_btn')));
      await tester.pumpAndSettle();
      expect(
        appState.whatsappFestivalMessage,
        contains('दीपावलीच्या हार्दिक शुभेच्छा'),
      );

      // Start safe manual one-by-one queue (2 valid unique phones, 1 duplicate skipped)
      await tester.tap(find.byKey(const Key('festival_start_manual_queue_btn')));
      await tester.pumpAndSettle();
      expect(find.textContaining('1 / 2 • रमेश काळे'), findsOneWidget);
      await tester.tap(find.byKey(const Key('festival_manual_send_next_btn')));
      await tester.pumpAndSettle();
      expect(waLaunches, hasLength(1));
      expect(waLaunches.first.phone, '919823011223');
      expect(waLaunches.first.message, contains('नमस्कार रमेश काळे'));

      // Skip 2nd member -> finishes cleanly at summary
      await tester.tap(find.byKey(const Key('festival_skip_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('festival_done_btn')), findsOneWidget);
      await tester.tap(find.byKey(const Key('festival_done_btn')));
      await tester.pumpAndSettle();

      // Now simulate built-in FREE local script running -> Auto One-by-One sends all unique members!
      ShareService.debugLocalScriptAutoSendChecker = ({
        required FestivalChannel channel,
      }) async =>
          true;
      await tester.ensureVisible(find.byKey(const Key('whatsapp_festival_msg_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('whatsapp_festival_msg_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('festival_send_all_btn')));
      await tester.pumpAndSettle();

      expect(waWebhooks, hasLength(2));
      expect(waWebhooks[0]['type'], 'festival');
      expect(waWebhooks[0]['to'], '919823011223');
      expect(waWebhooks[1]['to'], '919823011224');
      await tester.tap(find.byKey(const Key('festival_done_btn')));
      await tester.pumpAndSettle();

      // SMS Card: verify matching clean UX (no URL box)
      await tester.ensureVisible(find.byKey(const Key('sms_mode_direct')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sms_festival_msg_btn')), findsNothing);
      await tester.tap(find.byKey(const Key('sms_mode_direct')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sms_festival_msg_btn')), findsOneWidget);
      expect(find.byKey(const Key('sms_webhook_url_field')), findsNothing);
      expect(find.byKey(const Key('sms_permission_row')), findsOneWidget);

      await tester.ensureVisible(find.text('Save Settings'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save Settings'));
      await tester.pumpAndSettle();
      expect(appState.smsSendMode, SmsSendMode.direct);
      await tester.pageBack();
      await tester.pumpAndSettle();

      // Sell a bag -> BOTH WhatsApp & SMS Direct Webhooks fire silently & stay right in app!
      waWebhooks.clear();
      smsWebhooks.clear();
      await tester.ensureVisible(find.text('Issue Feed').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Issue Feed').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('issue_farmer_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ramesh Kale (M-1)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('issue_feed_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Hira Feed').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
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

      expect(waWebhooks, hasLength(1));
      expect(smsWebhooks, hasLength(1));
      expect(smsWebhooks.first['message'], isNot(contains('*')));
      expect(
        find.text('Receipt sent via WhatsApp & SMS!'),
        findsOneWidget,
      );
      expect(waLaunches, hasLength(1)); // no new external launch during sale
      expect(smsLaunches, isEmpty);
    },
  );

  testWidgets(
    'Super Admin toggles WhatsApp & SMS Festival Msg ON/OFF per dairy and hides buttons in Manager Settings',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final today = DateTime(2026, 12, 30);
      final repo = InMemoryDairyRepository(clockProvider: () => today);
      final tenant = repo.createTenant(
        name: 'Festival Control Dairy',
        marathiName: 'सण नियंत्रण डेअरी',
        location: 'Sangamner',
        phone: '9876543210',
        initialManagerName: 'Rutik',
        initialManagerPhone: '9876543210',
        initialManagerEmail: 'rutik@test.com',
        initialManagerPassword: 'Password@123',
      );
      repo.updateTenantSettings(
        tenantId: tenant.id,
        ownerOrManagerName: 'Rutik',
        contactNo: '9876543210',
        musterFrequency: MusterFrequency.days15,
        whatsappSendMode: WhatsAppSendMode.direct,
        smsSendMode: SmsSendMode.direct,
      );

      final appState = AppState(
        repository: repo,
        preferences: _MemPrefs(
          UserSession(
            isAuthenticated: true,
            loginRole: UserRole.superAdmin,
            role: UserRole.superAdmin,
            activeTenantId: tenant.id,
          ),
        ),
        authService: InMemoryAuthService(),
        clockProvider: () => today,
      );
      await appState.loadPreferences();

      expect(appState.isWhatsAppFestivalEnabled, isTrue);
      expect(appState.isSmsFestivalEnabled, isTrue);
      expect(tenant.toMap().containsKey('whatsappFestivalEnabled'), isFalse);

      // 1. Open Super Admin DairyTenantDetailScreen and turn WhatsApp Festival OFF
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: appState,
          child: MaterialApp(
            theme: AppTheme.lightTheme(),
            home: DairyTenantDetailScreen(
              tenantId: tenant.id,
              onOpenedTenantAsManager: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final waDelay15 = find.byKey(const Key('admin_wa_delay_15s'));
      await tester.ensureVisible(waDelay15);
      await tester.pumpAndSettle();
      await tester.tap(waDelay15);
      await tester.pumpAndSettle();
      expect(appState.whatsappFestivalDelaySeconds, 15);

      final smsDelay8 = find.byKey(const Key('admin_sms_delay_8s'));
      await tester.scrollUntilVisible(
        smsDelay8,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(smsDelay8);
      await tester.pumpAndSettle();
      await tester.tap(smsDelay8);
      await tester.pumpAndSettle();
      expect(appState.smsFestivalDelaySeconds, 8);

      final waSwitch = find.byKey(Key('admin_toggle_wa_festival_${tenant.id}'));
      await tester.ensureVisible(waSwitch);
      await tester.pumpAndSettle();
      await tester.tap(waSwitch);
      await tester.pumpAndSettle();

      expect(appState.isWhatsAppFestivalEnabled, isFalse);
      expect(appState.isSmsFestivalEnabled, isTrue);
      final updated =
          repo.snapshot.tenants.firstWhere((t) => t.id == tenant.id);
      expect(
        DairyTenant.fromMap(updated.toMap()).whatsappFestivalEnabled,
        isFalse,
      );
      expect(
        DairyTenant.fromMap(updated.toMap()).whatsappFestivalDelaySeconds,
        15,
      );
      expect(
        DairyTenant.fromMap(updated.toMap()).smsFestivalEnabled,
        isTrue,
      );
      expect(
        DairyTenant.fromMap(updated.toMap()).smsFestivalDelaySeconds,
        8,
      );

      // 2. Manager Settings hides WhatsApp Festival button while keeping SMS visible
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
      await tester.scrollUntilVisible(
        find.byKey(const Key('sms_festival_msg_btn')),
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('whatsapp_festival_msg_btn')), findsNothing);
      expect(find.byKey(const Key('sms_festival_msg_btn')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 3. Turning SMS Festival OFF hides SMS button too
      appState.updateTenantFestivalAccess(
        tenantId: tenant.id,
        smsFestivalEnabled: false,
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('sms_festival_msg_btn')), findsNothing);
    },
  );
}

final DateTime _fixedDate = DateTime.utc(2026, 12, 25);
final DateTime _fixedExpiry = DateTime.utc(2027, 12, 25);

import 'package:dairy_feed_saas/main.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/feed_models.dart';
import 'package:dairy_feed_saas/models/muster_models.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/app_lock_service.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/services/share_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

class _MemPrefs implements PreferencesService {
  _MemPrefs(this._session);

  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
  AppLanguage _lang = AppLanguage.english;
  String _adminName = '';
  bool _appLock = false;
  UserSession _session;

  @override
  Future<String> loadAdminName() async => _adminName;
  @override
  Future<bool> loadAppLockEnabled() async => _appLock;
  @override
  Future<AppLanguage> loadLanguage() async => _lang;
  @override
  Future<UserSession> loadSession() async => _session;
  @override
  Future<ThemeMode> loadThemeMode() async => _theme;
  @override
  Future<AppThemePreset> loadThemePreset() async => _preset;
  @override
  Future<void> saveAdminName(String name) async => _adminName = name;
  @override
  Future<void> saveAppLockEnabled(bool enabled) async => _appLock = enabled;
  @override
  Future<void> saveLanguage(AppLanguage language) async => _lang = language;
  @override
  Future<void> saveSession(UserSession session) async => _session = session;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _theme = mode;
  @override
  Future<void> saveThemePreset(AppThemePreset preset) async => _preset = preset;
}

class _FakeAppLock implements AppLockService {
  AppLockCapability capability = const AppLockCapability(
    supported: true,
    hasFingerprint: true,
    hasFace: true,
  );
  AppLockResult nextResult = AppLockResult.authenticated;

  @override
  Future<AppLockCapability> getCapability() async => capability;

  @override
  Future<AppLockResult> authenticate({
    required String localizedReason,
    bool biometricOnly = false,
  }) async =>
      nextResult;
}

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('mr');
  });

  tearDown(() {
    ShareService.debugWhatsAppLauncher = null;
    ShareService.debugWebhookSender = null;
    ShareService.debugSmsLauncher = null;
    ShareService.debugSmsWebhookSender = null;
    ShareService.debugLocalScriptAutoSendChecker = null;
    ShareService.debugFestivalDelayFn = null;
  });

  testWidgets(
    'Full Marathi + Super Admin + Mix Theme + Virtual Cycle Issue + Partial Payment + Printer Dropdown + Festival + App Lock workflow on 360x800',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      ShareService.debugLocalScriptAutoSendChecker = ({
        required FestivalChannel channel,
      }) async =>
          false;
      ShareService.debugWebhookSender = ({
        required String webhookUrl,
        required Map<String, dynamic> payload,
      }) async =>
          false;
      ShareService.debugWhatsAppLauncher = ({
        required String message,
        String? phoneNumber,
      }) async =>
          true;
      ShareService.debugSmsLauncher = ({
        required String message,
        required String phoneNumber,
      }) async =>
          true;

      final repo = InMemoryDairyRepository(
        clockProvider: () => DateTime(2026, 12, 26),
      );
      final tenant = repo.createTenant(
        name: 'Ambamata Sahakari Dudh',
        marathiName: 'अंबामाता सहकारी दूध',
        location: 'Sangamner',
        phone: '9800000010',
        initialManagerName: 'Ajay Patil',
        initialManagerPhone: '9800000011',
      );
      repo.updateTenantSettings(
        tenantId: tenant.id,
        ownerOrManagerName: 'Ajay Patil',
        contactNo: '9800000011',
        musterFrequency: MusterFrequency.days10,
      );
      final farmer = repo.addFarmer(
        tenantId: tenant.id,
        name: 'Rutik',
        marathiName: 'ऋतिक',
        cattleGroupCode: 'M-1',
        phone: '9823011223',
      );
      repo.addFeedItem(
        tenantId: tenant.id,
        type: FeedType.pellets,
        nameEn: 'Hira Feed',
        nameMr: 'हिरा फीड',
        unit: FeedUnit.bag50Kg,
        unitWeightKg: 59,
        unitPrice: 2250,
        initialStock: 20,
        lowStockThreshold: 5,
      );

      final prefs = _MemPrefs(
        UserSession(
          isAuthenticated: true,
          loginRole: UserRole.superAdmin,
          role: UserRole.superAdmin,
          activeTenantId: tenant.id,
          userEmail: AppAuthCredentials.adminEmail,
        ),
      );
      final fakeLock = _FakeAppLock();
      final appState = AppState(
        repository: repo,
        preferences: prefs,
        authService: InMemoryAuthService(),
        appLockService: fakeLock,
        clockProvider: () => DateTime(2026, 12, 26),
      );
      await appState.loadPreferences();

      await tester.pumpWidget(DairyFeedApp(appState: appState));
      await tester.pumpAndSettle();

      // 1. Super Admin Settings: Theme picker (Mix theme) + App Lock + Marathi switch
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('settings_open_theme_picker_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_open_theme_picker_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_filter_mix')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_preview_mangoBerry')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply_theme_color_btn')));
      await tester.pumpAndSettle();
      expect(appState.themePreset, AppThemePreset.mangoBerry);

      await tester.ensureVisible(find.byKey(const Key('settings_app_lock_switch')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('settings_app_lock_switch')));
      await tester.pumpAndSettle();
      expect(appState.appLockEnabled, isTrue);

      await tester.pageBack();
      await tester.pumpAndSettle();

      // Switch to Marathi and open tenant as Manager
      await tester.tap(find.text('मराठी'));
      await tester.pumpAndSettle();
      expect(appState.language, AppLanguage.marathi);

      await appState.switchToManagerTenant(tenant.id);
      await tester.pumpAndSettle();

      // 2. Select virtual historical settled cycle, then Issue Feed on Home -> must succeed!
      final virtualCycle = appState.reportAvailableMusterCycles.firstWhere(
        (c) => c.id.startsWith('hist_'),
      );
      appState.selectMusterCycle(virtualCycle.id);
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('खाद्य द्या').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('खाद्य द्या').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('issue_farmer_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ऋतिक (M-1)').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('issue_feed_dropdown')));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('हिरा फीड').last);
      await tester.pumpAndSettle();
      await tester.enterText(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.byType(TextField),
            )
            .first,
        '2',
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('जतन करा'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('issue_step2_checkbox')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('issue_step2_confirm')));
      await tester.pumpAndSettle();

      expect(appState.activeSummaryForMember(farmer.id)?.feedTakenAmount, 4500);
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first))
          .clearSnackBars();
      await tester.pumpAndSettle();

      // 3. Record partial payment (Half chip = ₹2,250) in Marathi
      await tester.ensureVisible(find.text('जमा नोंदवा').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('जमा नोंदवा').first);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('payment_quick_half_chip')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('payment_remaining_preview')), findsOneWidget);
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('जतन करा'),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        appState.activeSummaryForMember(farmer.id)?.netPendingBalance,
        2250,
      );

      // 4. Reports -> Marathi 2-tab UI + unified Date-to-Date picker + A4 Print / Share PDF
      await tester.tap(find.text('अहवाल'));
      await tester.pumpAndSettle();
      expect(find.text('सर्व अहवाल'), findsOneWidget);
      expect(find.text('सभासद अहवाल'), findsOneWidget);
      await tester.tap(find.byKey(const Key('reports_unified_period_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('picker_tab_custom_dates')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply_date_range_btn')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('reports_all_print_btn')), findsOneWidget);
      expect(find.byKey(const Key('reports_all_share_pdf_btn')), findsOneWidget);

      // 5. Settings -> WhatsApp & SMS Direct Send -> Festival Msg Marathi popups (zero overflow)
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -800));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('whatsapp_mode_direct')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('whatsapp_mode_direct')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('whatsapp_festival_msg_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('whatsapp_festival_msg_btn')));
      await tester.pumpAndSettle();
      final gudhiPreset = find.byKey(const Key('festival_preset_gudhipadwa'));
      await tester.scrollUntilVisible(
        gudhiPreset,
        200,
        scrollable: find.descendant(
          of: find.byKey(const Key('festival_presets_horizontal_scroll')),
          matching: find.byType(Scrollable),
        ).first,
      );
      await tester.tap(gudhiPreset);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('festival_save_template_btn')));
      await tester.pumpAndSettle();
      expect(appState.whatsappFestivalMessage, contains('गुढीपाडवा'));
      await tester.tap(find.byKey(const Key('festival_close_btn')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('sms_mode_direct')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sms_mode_direct')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(
        find.byKey(const Key('sms_festival_msg_btn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('sms_festival_msg_btn')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('festival_close_btn')));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(BackButton).last);
      await tester.pumpAndSettle();

      // 6. Marathi AppLockScreen: stays unlocked while open in background; locks via Lock App Now / cold start
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      expect(appState.isAppLocked, isFalse);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('डेअरीबुक लॉक आहे'), findsNothing);

      fakeLock.nextResult = AppLockResult.cancelled;
      appState.lockAppNow();
      await tester.pumpAndSettle();
      expect(find.text('डेअरीबुक लॉक आहे'), findsOneWidget);

      fakeLock.nextResult = AppLockResult.authenticated;
      await tester.tap(find.byKey(const Key('app_lock_unlock_btn')));
      await tester.pumpAndSettle();
      expect(find.text('डेअरीबुक लॉक आहे'), findsNothing);
    },
  );
}

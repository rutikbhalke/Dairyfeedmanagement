import 'package:dairy_feed_saas/main.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:dairy_feed_saas/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _ThemeTestPrefs implements PreferencesService {
  _ThemeTestPrefs(this._session);

  ThemeMode _theme = ThemeMode.light;
  AppThemePreset _preset = AppThemePreset.skyBlue;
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
  test('Default theme is Sky Blue and all 12 Standard & Mix palettes build valid light/dark themes', () {
    expect(AppTheme.lightTheme().colorScheme.primary, const Color(0xFF0284C7));
    expect(AppThemePreset.values, hasLength(12));
    expect(AppThemePreset.values.where((p) => !p.isMix), hasLength(6));
    expect(AppThemePreset.values.where((p) => p.isMix), hasLength(6));
    for (final preset in AppThemePreset.values) {
      final light = AppTheme.lightTheme(preset);
      final dark = AppTheme.darkTheme(preset);
      expect(light.colorScheme.brightness, Brightness.light);
      expect(dark.colorScheme.brightness, Brightness.dark);
      expect(AppTheme.heroGradient(Brightness.light, preset).colors, hasLength(3));
      expect(AppTheme.heroGradient(Brightness.dark, preset).colors, hasLength(3));
    }
  });

  testWidgets(
    'Settings shows compact Theme row; clicking opens 12 Standard/Mix themes dialog, stages selection, applies globally, and persists',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = InMemoryDairyRepository(
        clockProvider: () => DateTime(2026, 12, 25),
      );
      final tenant = repo.createTenant(
        name: 'Sky Dairy',
        marathiName: 'स्काय डेअरी',
        location: 'Pune',
        phone: '9800000010',
        initialManagerName: 'Ajay',
        initialManagerPhone: '9800000011',
      );
      final manager =
          repo.snapshot.managers.firstWhere((m) => m.tenantId == tenant.id);

      final prefs = _ThemeTestPrefs(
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

      // Default theme is Sky Blue
      expect(appState.themePreset, AppThemePreset.skyBlue);
      expect(
        Theme.of(tester.element(find.byType(Scaffold).first)).colorScheme.primary,
        const Color(0xFF0284C7),
      );

      // Open Settings and scroll to Appearance & Theme row
      await tester.tap(find.byIcon(Icons.settings_rounded));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView).last, const Offset(0, -900));
      await tester.pumpAndSettle();
      expect(find.text('Appearance & Theme'), findsOneWidget);

      // Themes are NOT expanded inline until clicking the Theme row!
      expect(find.byKey(const Key('theme_preview_mangoBerry')), findsNothing);
      final openThemeBtn = find.byKey(const Key('settings_open_theme_picker_btn'));
      await tester.ensureVisible(openThemeBtn);
      await tester.pumpAndSettle();
      await tester.tap(openThemeBtn);
      await tester.pumpAndSettle();

      // Filter to Mix Colors (6)
      await tester.tap(find.byKey(const Key('theme_filter_mix')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('theme_preview_mangoBerry')), findsOneWidget);
      expect(find.byKey(const Key('theme_preview_midnightGold')), findsOneWidget);
      expect(find.byKey(const Key('theme_preview_skyBlue')), findsNothing);

      // Select Mango Berry -> staged ONLY (NOT yet applied!)
      await tester.tap(find.byKey(const Key('theme_preview_mangoBerry')));
      await tester.pumpAndSettle();
      expect(appState.themePreset, AppThemePreset.skyBlue);
      expect(find.text('Selected'), findsOneWidget);
      expect(find.text('Apply Theme (Mango Berry)'), findsOneWidget);

      // Apply Theme -> updates entire app, closes dialog, persists!
      await tester.tap(find.byKey(const Key('apply_theme_color_btn')));
      await tester.pumpAndSettle();
      expect(appState.themePreset, AppThemePreset.mangoBerry);
      expect(await prefs.loadThemePreset(), AppThemePreset.mangoBerry);
      expect(
        Theme.of(tester.element(find.byType(Scaffold).last)).colorScheme.primary,
        const Color(0xFFEA580C),
      );
      expect(find.text('App theme applied: Mango Berry'), findsOneWidget);

      // Re-open in Marathi + Dark mode -> Standard filter -> apply Sky Blue
      await appState.toggleLanguage();
      await appState.toggleTheme();
      await tester.pumpAndSettle();
      await tester.tap(openThemeBtn);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_filter_standard')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('theme_preview_skyBlue')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply_theme_color_btn')));
      await tester.pumpAndSettle();
      expect(appState.themePreset, AppThemePreset.skyBlue);
    },
  );
}

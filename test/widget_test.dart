import 'package:dairy_feed_saas/main.dart';
import 'package:dairy_feed_saas/models/app_preferences.dart';
import 'package:dairy_feed_saas/models/tenant_models.dart';
import 'package:dairy_feed_saas/repositories/in_memory_dairy_repository.dart';
import 'package:dairy_feed_saas/services/auth_service.dart';
import 'package:dairy_feed_saas/services/preferences_service.dart';
import 'package:dairy_feed_saas/state/app_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class _InMemoryPreferencesService implements PreferencesService {
  ThemeMode _theme = ThemeMode.light;
  AppLanguage _lang = AppLanguage.english;
  UserSession _session = const UserSession(
    isAuthenticated: false,
    role: UserRole.manager,
    activeTenantId: '',
  );

  @override
  Future<AppLanguage> loadLanguage() async => _lang;

  @override
  Future<UserSession> loadSession() async => _session;

  @override
  Future<ThemeMode> loadThemeMode() async => _theme;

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

  String _adminName = '';

  @override
  Future<String> loadAdminName() async => _adminName;

  @override
  Future<void> saveAdminName(String name) async => _adminName = name;

  bool _appLock = false;
  @override
  Future<bool> loadAppLockEnabled() async => _appLock;
  @override
  Future<void> saveAppLockEnabled(bool enabled) async => _appLock = enabled;
}

void main() {
  testWidgets(
      'Clean start without demo data, Super Admin setup, Multi-manager auth, Dashboard/Members/Reports, License Lock & Password change',
      (tester) async {
    final authService = InMemoryAuthService();
    final appState = AppState(
      repository: InMemoryDairyRepository(),
      preferences: _InMemoryPreferencesService(),
      authService: authService,
      clockProvider: () => DateTime(2026, 12, 4),
    );
    await appState.loadPreferences();

    await tester.pumpWidget(DairyFeedApp(appState: appState));
    await tester.pumpAndSettle();

    // Starts completely clean: no Demo Login Credentials, no Select Role, no Super Admin text
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Select Role'), findsNothing);
    expect(find.text('Dairy Manager'), findsWidgets);
    expect(find.text('Super Admin'), findsNothing);
    expect(find.text('Demo Login Credentials'), findsNothing);
    expect(find.text('Forgot Password?'), findsOneWidget);
    expect(find.text('A TechVision Product'), findsOneWidget);
    await tester.tap(find.byType(TextField).at(0));
    await tester.pump();
    expect(find.text('name@example.com'), findsNothing);

    // Double-tap the Dairy Manager pill to switch in-place to Super Admin
    final roleToggle = find.byKey(const Key('login_role_toggle'));
    await tester.ensureVisible(roleToggle);
    await tester.tap(roleToggle);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(roleToggle);
    await tester.pumpAndSettle();
    expect(find.text('Super Admin'), findsOneWidget);

    // Forgot Password sends reset link for Admin email
    await tester.tap(find.text('Forgot Password?'));
    await tester.pumpAndSettle();
    expect(find.text('Reset Password'), findsOneWidget);
    await tester.enterText(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      ),
      AppAuthCredentials.adminEmail,
    );
    await tester.tap(find.text('Send Reset Link'));
    await tester.pumpAndSettle();
    expect(authService.lastResetEmail, AppAuthCredentials.adminEmail);
    expect(
      find.text('Password reset link sent to ${AppAuthCredentials.adminEmail}'),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Super Admin logs in with Admin credentials
    await tester.enterText(
      find.byType(TextField).at(0),
      AppAuthCredentials.adminEmail,
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      AppAuthCredentials.adminPassword,
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Multi Tenant Dairy Control'), findsOneWidget);
    expect(find.text('Active Licenses'), findsOneWidget);
    expect(find.text('Expiring Soon'), findsOneWidget);
    expect(find.text('Expired'), findsOneWidget);
    expect(find.text('0'), findsNWidgets(4));
    expect(find.text('Total Stock (All)'), findsNothing);
    expect(find.text('Total Dues (All)'), findsNothing);
    expect(find.text('Manage Dairies'), findsNothing);
    expect(find.text('SaaS Admin'), findsNothing);

    // Save Admin Name (above Change Your Password) -> displays larger above Super Admin
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Admin Name'), findsOneWidget);
    expect(find.text('Change Your Password'), findsOneWidget);
    await tester.enterText(
      find.byKey(const Key('admin_name_field')),
      'TechVision Owner',
    );
    await tester.tap(find.byKey(const Key('admin_save_name_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Admin name updated successfully.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Change Super Admin password in Settings & verify old fails / new works
    await tester.enterText(
      find.byKey(const Key('admin_old_password_field')),
      AppAuthCredentials.adminPassword,
    );
    await tester.enterText(
      find.byKey(const Key('admin_new_password_field')),
      'NewAdmin@999',
    );
    await tester.ensureVisible(find.byKey(const Key('admin_save_password_btn')));
    await tester.tap(find.byKey(const Key('admin_save_password_btn')));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Password changed successfully. Use your new password on next login.',
      ),
      findsOneWidget,
    );
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Logout'));
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(roleToggle);
    await tester.tap(roleToggle);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(roleToggle);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).at(0),
      AppAuthCredentials.adminEmail,
    );
    await tester.enterText(
      find.byType(TextField).at(1),
      AppAuthCredentials.adminPassword,
    );
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Invalid Super Admin email or password.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(1), 'NewAdmin@999');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Multi Tenant Dairy Control'), findsOneWidget);
    expect(find.text('TechVision Owner'), findsOneWidget);
    expect(find.text('Super Admin'), findsOneWidget);
    expect(find.text('SaaS Admin'), findsNothing);
    final ownerText = tester.widget<Text>(find.text('TechVision Owner'));
    final superAdminText = tester.widget<Text>(find.text('Super Admin'));
    expect(
      ownerText.style!.fontSize!,
      greaterThan(superAdminText.style!.fontSize!),
    );

    // Create a clean dairy tenant with Manager 1 credentials
    await tester.tap(find.text('Add New Dairy'));
    await tester.pumpAndSettle();
    expect(find.text('Dairy Name'), findsOneWidget);
    expect(find.text('Dairy Name (English)'), findsNothing);
    expect(find.text('Dairy Name (Marathi)'), findsNothing);
    await tester.enterText(
      find.byKey(const Key('create_dairy_name_en')),
      'Krishna Dairy',
    );
    await tester.enterText(
      find.byKey(const Key('create_dairy_manager_name')),
      'Suresh Joshi',
    );
    await tester.enterText(
      find.byKey(const Key('create_dairy_manager_email')),
      'krishna1@dairy.com',
    );
    await tester.enterText(
      find.byKey(const Key('create_dairy_manager_password')),
      'Pass@111',
    );
    await tester.ensureVisible(find.byKey(const Key('create_dairy_save_btn')));
    await tester.tap(find.byKey(const Key('create_dairy_save_btn')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Open Dairies tab -> View All -> add Manager 2 -> disable Manager 2
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Dairies'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Krishna Dairy'), findsOneWidget);
    final activeChip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Active (1)'),
    );
    final expiringChip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Expiring Soon (0)'),
    );
    final expiredChip = tester.widget<ChoiceChip>(
      find.widgetWithText(ChoiceChip, 'Expired (0)'),
    );
    expect(activeChip.backgroundColor, const Color(0xFFE8F5E9));
    expect(expiringChip.backgroundColor, const Color(0xFFE1F5FE));
    expect(expiredChip.backgroundColor, const Color(0xFFFFEBEE));
    await tester.tap(find.text('View All').first);
    await tester.pumpAndSettle();
    expect(find.text('Stock Value'), findsNothing);
    expect(find.text('Pending / C/F'), findsNothing);
    expect(find.textContaining('Muster Schedule'), findsNothing);

    await tester.scrollUntilVisible(
      find.text('Open Manager View'),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    expect(find.text('Open Manager View'), findsOneWidget);
    await tester.ensureVisible(find.text('Add Manager'));
    await tester.tap(find.text('Add Manager'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('manager_form_name')),
      'Mahesh Kale',
    );
    await tester.enterText(
      find.byKey(const Key('manager_form_email')),
      'krishna2@dairy.com',
    );
    await tester.enterText(
      find.byKey(const Key('manager_form_password')),
      'Pass@222',
    );
    await tester.ensureVisible(find.byKey(const Key('manager_form_save_btn')));
    await tester.tap(find.byKey(const Key('manager_form_save_btn')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final krishnaMgr2 = appState.allManagers.firstWhere(
      (m) => m.email == 'krishna2@dairy.com',
    );
    final mgr2Switch = find.byKey(Key('toggle_manager_${krishnaMgr2.id}'));
    await tester.ensureVisible(mgr2Switch);
    await tester.tap(mgr2Switch);
    await tester.pumpAndSettle();

    // Logout from Super Admin
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -900));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Logout'));
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    // Disabled Manager 2 cannot log in
    await tester.enterText(find.byType(TextField).at(0), 'krishna2@dairy.com');
    await tester.enterText(find.byType(TextField).at(1), 'Pass@222');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(
      find.text('Your manager access has been disabled by Super Admin.'),
      findsOneWidget,
    );

    // Active Manager 1 logs into Krishna Dairy
    await tester.enterText(find.byType(TextField).at(0), 'krishna1@dairy.com');
    await tester.enterText(find.byType(TextField).at(1), 'Pass@111');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();
    expect(find.text('Krishna Dairy'), findsWidgets);
    expect(find.text('15-Day Muster'), findsOneWidget);

    // Toggle Marathi & back
    await tester.tap(find.text('मराठी'));
    await tester.pumpAndSettle();
    expect(find.text('१५-दिवस मस्टर'), findsOneWidget);
    await tester.tap(find.text('EN'));
    await tester.pumpAndSettle();

    // Update Settings (Single Dairy name, 10-day cycle & Dark mode)
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Dairy Name'), findsOneWidget);
    expect(find.text('Dairy Name (English)'), findsNothing);
    expect(find.text('Dairy Name (Marathi)'), findsNothing);
    await tester.enterText(find.byType(TextField).at(0), 'Krishna Agro Feed');
    await tester.enterText(find.byType(TextField).at(1), 'Baramati, Pune');
    await tester.enterText(find.byType(TextField).at(2), 'Suresh Joshi');
    await tester.enterText(find.byType(TextField).at(3), '9898989898');
    await tester.ensureVisible(find.text('15 Days (2 Musters / Month)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('15 Days (2 Musters / Month)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('10 Days (3 Musters / Month)').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save Settings'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save Settings'));
    await tester.pumpAndSettle();
    expect(appState.activeTenant?.name, 'Krishna Agro Feed');
    expect(appState.activeTenant?.marathiName, 'Krishna Agro Feed');
    await tester.ensureVisible(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SwitchListTile).first);
    await tester.pumpAndSettle();
    expect(appState.themeMode, ThemeMode.dark);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('10-Day Muster'), findsWidgets);

    // Add a Member with default M- prefix, single Name field, duplicate M-ID guard, Edit & Dual-confirm Delete
    await tester.tap(find.text('Members'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add Member'));
    await tester.pumpAndSettle();
    expect(find.text('M-'), findsOneWidget);
    expect(find.text('Member Name'), findsOneWidget);
    expect(find.text('Member Name (English)'), findsNothing);
    expect(find.text('Member Name (Marathi)'), findsNothing);
    final dialogFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dialogFields.at(0), '12');
    await tester.enterText(dialogFields.at(1), 'Ramesh Kale');
    await tester.enterText(dialogFields.at(2), '9812345678');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Ramesh Kale'), findsOneWidget);
    expect(find.textContaining('M-12'), findsOneWidget);

    // Duplicate M-12 check inside Add Member dialog
    await tester.tap(find.text('Add Member'));
    await tester.pumpAndSettle();
    final dupDialogFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(dupDialogFields.at(0), '12');
    await tester.pumpAndSettle();
    expect(
      find.text('Member ID already exists: M-12 (Ramesh Kale)'),
      findsOneWidget,
    );
    await tester.enterText(dupDialogFields.at(0), '99');
    await tester.enterText(dupDialogFields.at(1), 'Temp Member');
    await tester.enterText(dupDialogFields.at(2), '9000000099');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Temp Member'), findsOneWidget);
    expect(find.textContaining('M-99'), findsOneWidget);

    // Edit Temp Member -> Edited Member (single Name field, always M- prefix)
    final tempMember =
        appState.tenantFarmers.firstWhere((f) => f.cattleGroupCode == 'M-99');
    await tester.tap(find.byKey(Key('edit_member_${tempMember.id}')));
    await tester.pumpAndSettle();
    expect(find.text('M-'), findsOneWidget);
    expect(find.text('Member Name'), findsOneWidget);
    expect(find.text('Member Name (English)'), findsNothing);
    final editFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(editFields.at(1), 'Edited Member');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Edited Member'), findsOneWidget);

    // Delete Edited Member with dual confirmation
    await tester.tap(find.byKey(Key('delete_member_${tempMember.id}')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Member?'), findsOneWidget);
    await tester.tap(find.byKey(const Key('delete_member_step1_continue')));
    await tester.pumpAndSettle();
    expect(find.text('Final Confirmation'), findsOneWidget);
    final delMemberConfirm = tester.widget<FilledButton>(
      find.byKey(const Key('delete_member_step2_confirm')),
    );
    expect(delMemberConfirm.onPressed, isNull);
    await tester.tap(find.byKey(const Key('delete_member_step2_checkbox')));
    await tester.enterText(
      find.byKey(const Key('delete_member_password_field')),
      'Pass@111',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_member_step2_confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Edited Member'), findsNothing);

    await tester.tap(find.text('View Profile').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Muster'));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -250));
    await tester.pumpAndSettle();
    expect(find.text('Share Statement on WhatsApp'), findsOneWidget);
    expect(find.textContaining('Cattle'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Open Feed Stock: manage feed types (add/edit/delete) & verify Wrap chips
    await tester.tap(find.text('Feed Stock'));
    await tester.pumpAndSettle();
    expect(find.byType(Wrap), findsWidgets);
    await tester.tap(find.byKey(const Key('manage_feed_types_btn')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('new_feed_type_input')),
      'Makka Atta',
    );
    await tester.tap(find.byKey(const Key('add_feed_type_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Makka Atta'), findsWidgets);

    await tester.tap(find.byKey(const Key('edit_feed_type_pellets')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('edit_feed_type_input')),
      'Gold Pellets',
    );
    await tester.tap(find.byKey(const Key('save_edit_feed_type_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Gold Pellets'), findsWidgets);

    await tester.tap(find.byKey(const Key('delete_feed_type_cottonseedCake')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm_delete_feed_type_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(find.text('Makka Atta'), findsOneWidget);
    expect(find.text('Gold Pellets'), findsOneWidget);
    expect(find.text('Saraki / Cake'), findsNothing);

    await tester.tap(find.text('Add Feed'));
    await tester.pumpAndSettle();
    expect(find.text('Feed Name'), findsOneWidget);
    expect(find.text('Feed Name (English)'), findsNothing);
    expect(find.text('Feed Name (Marathi)'), findsNothing);
    final addFeedFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(addFeedFields.at(0), 'Hira Feed');
    await tester.tap(find.byKey(const Key('add_feed_category_dropdown')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Gold Pellets').last);
    await tester.pumpAndSettle();
    await tester.enterText(addFeedFields.at(1), '40');
    await tester.enterText(addFeedFields.at(2), '100');
    await tester.enterText(addFeedFields.at(3), '1700');
    await tester.ensureVisible(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Save'),
    ));
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Save'),
    ));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Sell 80 bags @ ₹1,700 (test blank defaults, required validation, searching member dropdown by M-12 & no Notes field) -> 20 remain
    await tester.tap(find.text('Issue Feed').first);
    await tester.pumpAndSettle();
    expect(find.text('Notes (optional)'), findsNothing);
    expect(find.text('Ramesh Kale (M-12)'), findsNothing);
    // Tapping Save before selecting required fields shows red validation error
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Save'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Please enter valid values.'), findsWidgets);
    await tester.tap(find.byKey(const Key('issue_farmer_dropdown')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('dropdown_search_field')),
      'M-12',
    );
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
      ).at(0),
      '80',
    );
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Save'),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue_step2_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue_step2_confirm')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Restock 50 bags at new rate ₹1,800 -> Stock Lots (Old -> New Rate) shows both lots
    await tester.ensureVisible(find.text('Restock').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Restock').first);
    await tester.pumpAndSettle();
    final restockFields = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    await tester.enterText(restockFields.at(0), '50');
    await tester.enterText(restockFields.at(1), '1800');
    await tester.pumpAndSettle();
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Save'),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('restock_step2_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('restock_step2_confirm')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(find.text('Remaining Stock: 70'), findsOneWidget);
    expect(find.text('Stock Lots (Old → New Rate)'), findsOneWidget);
    expect(find.text('Qty: 20 (40 kg Bag) @ ₹1,700'), findsOneWidget);
    expect(find.text('Qty: 50 (40 kg Bag) @ ₹1,800'), findsOneWidget);

    // Issue 30 bags -> live preview splits 20 * 1700 + 10 * 1800 = ₹52,000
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
      ).at(0),
      '30',
    );
    await tester.pumpAndSettle();
    expect(find.text('₹52,000'), findsOneWidget);
    expect(
      find.text('Qty: 20 (40 kg Bag) × ₹1,700 + Qty: 10 (40 kg Bag) × ₹1,800'),
      findsOneWidget,
    );
    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Save'),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue_step2_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('issue_step2_confirm')));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // After old lot exhausted, remaining 40 bags are now active at ₹1,800
    expect(find.textContaining('₹1,800 / 40 kg Bag'), findsOneWidget);

    // Open Reports tab, verify clean 2-tab UI, summary dashboard & A4 Print / Share PDF
    await tester.tap(find.text('Reports'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reports_mode_switcher')), findsOneWidget);
    expect(find.text('Total Bags'), findsOneWidget);
    expect(find.text('Total Paid'), findsOneWidget);
    expect(find.text('Feed Amount'), findsOneWidget);
    expect(find.text('Remaining'), findsWidgets);
    expect(find.byKey(const Key('reports_all_print_btn')), findsOneWidget);
    expect(find.byKey(const Key('reports_all_share_pdf_btn')), findsOneWidget);
    expect(appState.reportAvailableMusterCycles.length, greaterThanOrEqualTo(24));
    expect(appState.reportAvailableMonths.length, greaterThanOrEqualTo(13));
    expect(appState.reportAvailableYears.length, greaterThanOrEqualTo(2));
    await tester.tap(find.text('Member Report'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('reports_member_dropdown')), findsOneWidget);

    // Verify unified Muster/Date picker & mini-dashboard exist on Muster tab
    await tester.tap(find.byType(NavigationDestination).at(3));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('muster_unified_period_btn')), findsOneWidget);
    expect(find.byKey(const Key('muster_mini_dashboard')), findsOneWidget);

    // Simulate License Expiry -> shows Lock Screen WITHOUT demo chip -> activate manually
    final krishnaTenant = appState.tenants.first;
    appState.simulateLicenseExpiry(krishnaTenant.id, expired: true);
    await tester.pumpAndSettle();
    expect(find.text('1-Year Software License Expired'), findsOneWidget);
    expect(find.text('DAIRY-2027-PRO'), findsNothing);
    expect(
      find.text(
        'Please enter a license key or please contact your Admin: 7666084107, 9604231760',
      ),
      findsOneWidget,
    );

    await tester.enterText(find.byType(TextField).first, 'DAIRY-2027-PRO');
    await tester.ensureVisible(find.text('Activate License'));
    await tester.tap(find.text('Activate License'));
    await tester.pumpAndSettle();
    expect(find.text('1-Year Software License Expired'), findsNothing);
    expect(find.text('Krishna Agro Feed'), findsWidgets);

    // Log out & sign back in as Super Admin to test Delete Dairy dual confirmation
    ScaffoldMessenger.of(
      tester.element(find.byType(Scaffold).last),
    ).clearSnackBars();
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.settings_rounded));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.drag(find.byType(ListView).last, const Offset(0, -1000));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Logout'));
    await tester.tap(find.text('Logout'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(roleToggle);
    await tester.tap(roleToggle);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(roleToggle);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byType(TextField).at(0),
      AppAuthCredentials.adminEmail,
    );
    await tester.enterText(find.byType(TextField).at(1), 'NewAdmin@999');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.tap(find.widgetWithText(FilledButton, 'Sign In'));
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Dairies'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('View All').first);
    await tester.pumpAndSettle();
    expect(find.text('Stock Value'), findsNothing);
    expect(find.text('Pending / C/F'), findsNothing);
    expect(find.textContaining('Muster Schedule'), findsNothing);

    // Manual License Management: generate new key & toggle status
    final previousKey = krishnaTenant.license.licenseKey;
    await tester.tap(find.byKey(const Key('manage_license_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('generate_license_key_btn')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Expired'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manage_license_save_btn')));
    await tester.pumpAndSettle();
    expect(find.text('License updated successfully.'), findsOneWidget);
    expect(
      appState.tenants.first.license.licenseKey,
      isNot(previousKey),
    );
    expect(appState.tenants.first.license.status, LicenseStatus.expired);

    // Switch license back to Active
    await tester.tap(find.byKey(const Key('manage_license_btn')));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('Active'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('manage_license_save_btn')));
    await tester.pumpAndSettle();
    expect(appState.tenants.first.license.status, LicenseStatus.active);

    // Delete Manager with dual confirmation
    final managersBeforeDelete = appState.allManagers
        .where((m) => m.tenantId == krishnaTenant.id)
        .toList();
    expect(managersBeforeDelete, isNotEmpty);
    final managerToDelete = managersBeforeDelete.last;
    await tester.scrollUntilVisible(
      find.byKey(Key('delete_manager_${managerToDelete.id}')),
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(Key('delete_manager_${managerToDelete.id}')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_manager_step1_continue')));
    await tester.pumpAndSettle();
    final confirmManagerBtn = tester.widget<FilledButton>(
      find.byKey(const Key('delete_manager_step2_confirm')),
    );
    expect(confirmManagerBtn.onPressed, isNull);
    await tester.tap(find.byKey(const Key('delete_manager_step2_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_manager_step2_confirm')));
    await tester.pumpAndSettle();
    expect(find.text('Manager deleted successfully.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(
      appState.allManagers.where((m) => m.tenantId == krishnaTenant.id),
      hasLength(managersBeforeDelete.length - 1),
    );

    // Scroll to Delete Dairy -> cancel on Step 1 leaves dairy intact
    await tester.drag(find.byType(ListView).last, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(find.text('Open Manager View'), findsOneWidget);
    await tester.ensureVisible(find.byKey(const Key('delete_dairy_btn')));
    await tester.tap(find.byKey(const Key('delete_dairy_btn')));
    await tester.pumpAndSettle();
    expect(find.text('Delete Dairy?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(appState.tenants, hasLength(1));

    // Complete Step 1 -> Step 2 (checkbox required) -> permanent delete
    await tester.tap(find.byKey(const Key('delete_dairy_btn')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_dairy_step1_continue')));
    await tester.pumpAndSettle();
    expect(find.text('Final Confirmation'), findsOneWidget);

    final confirmBtn = tester.widget<FilledButton>(
      find.byKey(const Key('delete_dairy_step2_confirm')),
    );
    expect(confirmBtn.onPressed, isNull);

    await tester.tap(find.byKey(const Key('delete_dairy_step2_checkbox')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('delete_dairy_step2_confirm')));
    await tester.pumpAndSettle();

    expect(find.text('Dairy deleted successfully.'), findsOneWidget);
    expect(appState.tenants, isEmpty);
    expect(find.text('Manage Dairies'), findsOneWidget);
  });
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_preferences.dart';
import '../models/tenant_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_ui.dart';
import 'app_lock_screen.dart';
import 'feed_management_screen.dart';
import 'license_lock_screen.dart';
import 'login_screen.dart';
import 'manager_dashboard_screen.dart';
import 'manager_settings_screen.dart';
import 'members_screen.dart';
import 'muster_billing_screen.dart';
import 'namaste_welcome_screen.dart';
import 'notifications_screen.dart';
import 'reports_screen.dart';
import 'super_admin_screen.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> with WidgetsBindingObserver {
  int _managerTabIndex = 0;
  int _superAdminTabIndex = 0;
  AdminDairyFilter _superAdminDairyFilter = AdminDairyFilter.all;
  String? _autoBackupCheckedTenantId;
  bool _namasteShownForSession = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Do NOT lock while the app stays open in the background (also allows
    // WhatsApp Auto-Send to return straight back to DairyBook uninterrupted).
    // App Lock still triggers on cold start (loadPreferences) and "Lock App Now".
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    if (!appState.isAuthenticated) {
      _managerTabIndex = 0;
      _superAdminTabIndex = 0;
      _superAdminDairyFilter = AdminDairyFilter.all;
      _autoBackupCheckedTenantId = null;
      _namasteShownForSession = false;
      return const LoginScreen();
    }
    if (appState.isAppLocked) {
      return const AppLockScreen();
    }
    final activeTenant = appState.activeTenant;
    final disableAnims =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!_namasteShownForSession) {
      if (disableAnims) {
        _namasteShownForSession = true;
      } else {
        final welcomeDairy = activeTenant == null
            ? appState.strings.appTitle
            : (appState.language == AppLanguage.marathi
                ? activeTenant.marathiName
                : activeTenant.name);
        return NamasteWelcomeScreen(
          language: appState.language,
          dairyName: welcomeDairy,
          onFinished: () {
            if (mounted) {
              setState(() => _namasteShownForSession = true);
            }
          },
        );
      }
    }
    if (activeTenant != null &&
        _autoBackupCheckedTenantId != activeTenant.id &&
        appState.session.role == UserRole.manager) {
      _autoBackupCheckedTenantId = activeTenant.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<AppState>().runAutoBackupIfDue();
        }
      });
    }

    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final isSuperAdmin = appState.session.role == UserRole.superAdmin;
    final tenantName = activeTenant == null
        ? strings.appTitle
        : (appState.language == AppLanguage.marathi
            ? activeTenant.marathiName
            : activeTenant.name);

    return Scaffold(
      appBar: AppBar(
        leading: (appState.canSwitchToSuperAdmin && !isSuperAdmin)
            ? IconButton(
                onPressed: () => appState.switchToSuperAdmin(),
                tooltip: strings.roleSuperAdmin,
                icon: const Icon(Icons.arrow_back_rounded),
              )
            : null,
        titleSpacing: 12,
        title: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: scheme.outlineVariant.withValues(alpha: 0.9),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient(Theme.of(context).brightness),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  isSuperAdmin
                      ? Icons.admin_panel_settings_rounded
                      : Icons.storefront_rounded,
                  size: 16,
                  color: Colors.white,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (isSuperAdmin) ...[
                      Text(
                        appState.adminName.trim().isNotEmpty
                            ? appState.adminName.trim()
                            : strings.roleSuperAdmin,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (appState.adminName.trim().isNotEmpty)
                        Text(
                          strings.roleSuperAdmin,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: scheme.onSurfaceVariant,
                                  ),
                          maxLines: 1,
                        ),
                    ] else ...[
                      Text(
                        tenantName,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        strings.roleManager,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                        maxLines: 1,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 6),
            child: AnimatedLanguagePill(
              label: appState.language == AppLanguage.english ? 'मराठी' : 'EN',
              onTap: () => appState.toggleLanguage(),
            ),
          ),
          if (!isSuperAdmin && activeTenant != null) ...[
            Builder(
              builder: (_) {
                final unread = appState.unreadNotificationCount;
                return Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: AnimatedPressScale(
                    pressedScale: 0.92,
                    child: Material(
                      color:
                          scheme.surfaceContainerHighest.withValues(alpha: 0.85),
                      shape: const CircleBorder(),
                      child: InkWell(
                        key: const Key('appbar_notifications_btn'),
                        customBorder: const CircleBorder(),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const NotificationsScreen(),
                          ),
                        ),
                        child: Container(
                          width: 34,
                          height: 34,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: scheme.primary.withValues(alpha: 0.25),
                            ),
                          ),
                          child: Center(
                            child: Badge(
                              isLabelVisible: unread > 0,
                              label: Text(
                                unread > 99 ? '99+' : '$unread',
                                style: const TextStyle(fontSize: 9),
                              ),
                              child: Icon(
                                unread > 0
                                    ? Icons.notifications_active_rounded
                                    : Icons.notifications_outlined,
                                size: 18,
                                color: scheme.primary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ],
          IconButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => ManagerSettingsScreen(
                    showDairySettings: !isSuperAdmin,
                    showAdminPasswordSettings: isSuperAdmin,
                  ),
                ),
              );
            },
            tooltip: strings.navSettings,
            icon: const Icon(Icons.settings_rounded),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (appState.syncError != null)
              MaterialBanner(
                backgroundColor: scheme.errorContainer,
                content: Text(
                  appState.syncError!,
                  style: TextStyle(color: scheme.onErrorContainer),
                ),
                actions: [
                  TextButton(
                    onPressed: appState.clearSyncError,
                    child: Text(
                      strings.confirm,
                      style: TextStyle(color: scheme.onErrorContainer),
                    ),
                  ),
                ],
              ),
            Expanded(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 260),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeInCubic,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.025),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                child: KeyedSubtree(
                  key: ValueKey(
                    '${isSuperAdmin ? 'admin' : 'mgr'}_${isSuperAdmin ? _superAdminTabIndex : _managerTabIndex}_${appState.isLicenseLocked}_${appState.isManagerAccessDisabled}',
                  ),
                  child: _buildBody(appState, isSuperAdmin, activeTenant),
                ),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: isSuperAdmin
          ? NavigationBar(
              selectedIndex: _superAdminTabIndex,
              onDestinationSelected: (idx) =>
                  setState(() => _superAdminTabIndex = idx),
              destinations: [
                NavigationDestination(
                  icon: const Icon(Icons.dashboard_outlined),
                  selectedIcon: const Icon(Icons.dashboard_rounded),
                  label: strings.navDashboard,
                ),
                NavigationDestination(
                  icon: const Icon(Icons.storefront_outlined),
                  selectedIcon: const Icon(Icons.storefront_rounded),
                  label: strings.navDairies,
                ),
              ],
            )
          : (!appState.isLicenseLocked && !appState.isManagerAccessDisabled
              ? NavigationBar(
                  selectedIndex: _managerTabIndex,
                  onDestinationSelected: (idx) =>
                      setState(() => _managerTabIndex = idx),
                  destinations: [
                    NavigationDestination(
                      icon: const Icon(Icons.home_outlined),
                      selectedIcon: const Icon(Icons.home_rounded),
                      label: strings.navDashboard,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.inventory_2_outlined),
                      selectedIcon: const Icon(Icons.inventory_2_rounded),
                      label: strings.navFeed,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.people_outline_rounded),
                      selectedIcon: const Icon(Icons.people_rounded),
                      label: strings.navMembers,
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.calendar_month_outlined),
                      selectedIcon: const Icon(Icons.calendar_month_rounded),
                      label: strings
                          .navMusterFor(appState.activeMusterFrequency),
                    ),
                    NavigationDestination(
                      icon: const Icon(Icons.assessment_outlined),
                      selectedIcon: const Icon(Icons.assessment_rounded),
                      label: strings.navReports,
                    ),
                  ],
                )
              : null),
    );
  }

  Widget _buildBody(
    AppState appState,
    bool isSuperAdmin,
    DairyTenant? activeTenant,
  ) {
    if (isSuperAdmin) {
      return SuperAdminScreen(
        tabIndex: _superAdminTabIndex,
        selectedFilter: _superAdminDairyFilter,
        onSelectFilter: (filter) =>
            setState(() => _superAdminDairyFilter = filter),
        onOpenDairiesWithFilter: (filter) => setState(() {
          _superAdminDairyFilter = filter;
          _superAdminTabIndex = 1;
        }),
        onOpenedTenantAsManager: () => setState(() => _managerTabIndex = 0),
      );
    }
    if (appState.isManagerAccessDisabled) {
      return _ManagerAccessDisabledView(
        title: appState.strings.managerDisabledTitle,
        subtitle: appState.strings.managerDisabledSubtitle,
        logoutLabel: appState.strings.switchAccountSignOut,
        onLogout: appState.logout,
      );
    }
    if (appState.isLicenseLocked && activeTenant != null) {
      return LicenseLockScreen(tenant: activeTenant);
    }
    return switch (_managerTabIndex) {
      0 => ManagerDashboardScreen(
          onOpenFeedTab: () => setState(() => _managerTabIndex = 1),
          onOpenMusterTab: () => setState(() => _managerTabIndex = 3),
        ),
      1 => const FeedManagementScreen(),
      2 => const MembersScreen(),
      3 => const MusterBillingScreen(),
      _ => const ReportsScreen(),
    };
  }
}

class _ManagerAccessDisabledView extends StatelessWidget {
  const _ManagerAccessDisabledView({
    required this.title,
    required this.subtitle,
    required this.logoutLabel,
    required this.onLogout,
  });

  final String title;
  final String subtitle;
  final String logoutLabel;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.errorContainer,
              ),
              child: Icon(
                Icons.person_off_rounded,
                size: 40,
                color: scheme.error,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 10),
            Text(
              subtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              onPressed: onLogout,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: Text(logoutLabel),
            ),
          ],
        ),
      ),
    );
  }
}

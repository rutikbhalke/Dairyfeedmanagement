import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/app_preferences.dart';
import '../models/tenant_models.dart';
import '../state/app_state.dart';
import 'common_widgets.dart';

Future<void> showRoleTenantSwitcherSheet(
  BuildContext context, {
  VoidCallback? onSwitchedToManager,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _RoleTenantSwitcherContent(
      onSwitchedToManager: onSwitchedToManager,
    ),
  );
}

class _RoleTenantSwitcherContent extends StatelessWidget {
  const _RoleTenantSwitcherContent({this.onSwitchedToManager});

  final VoidCallback? onSwitchedToManager;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final isSuperAdmin = appState.session.role == UserRole.superAdmin;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: scheme.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            strings.selectRoleAndDairy,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 14),
          if (appState.canSwitchToSuperAdmin) ...[
            // Super Admin Card (only available when authenticated as Super Admin)
            InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () {
                appState.switchToSuperAdmin();
                Navigator.of(context).pop();
              },
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: isSuperAdmin
                      ? scheme.primaryContainer
                      : scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  border: Border.all(
                    color: isSuperAdmin ? scheme.primary : scheme.outline,
                    width: isSuperAdmin ? 1.5 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.admin_panel_settings_rounded,
                      color: scheme.primary,
                      size: 28,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            strings.roleSuperAdmin,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                          Text(
                            strings.crossDairyControlDesc,
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (isSuperAdmin)
                      Icon(Icons.check_circle, color: scheme.primary),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Divider(),
            const SizedBox(height: 12),
          ],
          Text(
            strings.roleManager,
            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 8),
          ...appState.tenants.map((tenant) {
            final isSelected = appState.session.role == UserRole.manager &&
                appState.session.activeTenantId == tenant.id;
            final managers = appState.allManagers
                .where((m) => m.tenantId == tenant.id && m.isActive)
                .toList();
            final primaryManager = managers.isNotEmpty ? managers.first : null;
            final displayName = appState.language == AppLanguage.marathi
                ? tenant.marathiName
                : tenant.name;
            final isExpired = tenant.license.isExpired;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  appState.switchToManagerTenant(
                    tenant.id,
                    managerId: primaryManager?.id,
                  );
                  onSwitchedToManager?.call();
                  Navigator.of(context).pop();
                },
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: isSelected ? scheme.primaryContainer : scheme.surface,
                    border: Border.all(
                      color: isSelected ? scheme.primary : scheme.outline,
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isExpired ? Icons.lock_rounded : Icons.storefront_rounded,
                        color: isExpired ? scheme.error : scheme.primary,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              displayName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                            Text(
                              primaryManager != null
                                  ? '${tenant.location} • ${primaryManager.fullName}'
                                  : tenant.location,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      StatusPill(
                        text: isExpired
                            ? strings.expiredLicenses
                            : strings.statusActive,
                        backgroundColor: isExpired
                            ? scheme.errorContainer
                            : scheme.primaryContainer,
                        foregroundColor: isExpired
                            ? scheme.onErrorContainer
                            : scheme.onPrimaryContainer,
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).pop();
                appState.logout();
              },
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: Text(strings.switchAccountSignOut),
            ),
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/tenant_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class DairyTenantDetailScreen extends StatelessWidget {
  const DairyTenantDetailScreen({
    super.key,
    required this.tenantId,
    required this.onOpenedTenantAsManager,
  });

  final String tenantId;
  final VoidCallback onOpenedTenantAsManager;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;

    final overview = appState.adminOverviews
        .where((o) => o.tenant.id == tenantId)
        .firstOrNull;
    if (overview == null) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.dairyDetailsTitle)),
        body: Center(child: Text(strings.noDairiesMatchFilter)),
      );
    }

    final tenant = overview.tenant;
    final displayName = appState.language == AppLanguage.marathi
        ? tenant.marathiName
        : tenant.name;
    final isExpired = tenant.license.isExpired;
    final isExpiringSoon = tenant.license.isExpiringSoon();
    final remainingDays = tenant.license.daysRemaining();
    final activeManagers =
        overview.managers.where((m) => m.isActive).toList();
    final primaryManager = activeManagers.isNotEmpty
        ? activeManagers.first
        : overview.managers.firstOrNull;

    final visualState = isExpired
        ? LicenseVisualState.expired
        : (isExpiringSoon
            ? LicenseVisualState.expiringSoon
            : LicenseVisualState.active);
    final statusColors = AppTheme.licenseStatusColors(
      Theme.of(context).brightness,
      visualState,
    );
    final statusLabel = isExpired
        ? strings.expiredLicenses
        : (isExpiringSoon ? strings.expiringSoonLicenses : strings.statusActive);
    final statusBg = statusColors.background;
    final statusFg = statusColors.foreground;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          displayName,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(
                  color: statusColors.border,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: statusBg,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.storefront_rounded,
                            color: statusFg,
                          ),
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
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${tenant.location} • ${tenant.phone}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                              if (tenant.ownerName.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  '${strings.ownerOrManagerNameLabel}: ${tenant.ownerName}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                          color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          text: statusLabel,
                          backgroundColor: statusBg,
                          foregroundColor: statusFg,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          isExpired
                              ? Icons.lock_rounded
                              : Icons.verified_rounded,
                          size: 18,
                          color: statusFg,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            strings.licenseManagement,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        if (!isExpired && remainingDays >= 0)
                          Text(
                            '$remainingDays ${strings.daysRemainingLabel}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: statusFg,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        Text(
                          '${strings.issueDateLabel}: ${AppFormatters.formatDate(tenant.license.issueDate, appState.language)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          '${strings.expiryDateLabel}: ${AppFormatters.formatDate(tenant.license.expiryDate, appState.language)}',
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: isExpired
                                    ? scheme.error
                                    : scheme.onSurface,
                              ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(
                          Icons.key_rounded,
                          size: 14,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${strings.licenseKeyLabel}: ${tenant.license.licenseKey}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                        TextButton.icon(
                          key: const Key('manage_license_btn'),
                          onPressed: () => _showManageLicenseDialog(
                            context,
                            appState: appState,
                            tenant: tenant,
                          ),
                          style: TextButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                          ),
                          icon: const Icon(Icons.tune_rounded, size: 16),
                          label: Text(strings.manageLicenseBtn),
                        ),
                      ],
                    ),
                    const Divider(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.licenseSimulatorLabel,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                strings.licenseStatusLabel(
                                  tenant.license.status,
                                ),
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(
                                      color: statusFg,
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        ),
                        Switch(
                          key: const Key('license_simulator_switch'),
                          value: !isExpired,
                          onChanged: (makeActive) =>
                              appState.simulateLicenseExpiry(
                            tenant.id,
                            expired: !makeActive,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              key: const Key('admin_festival_access_card'),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          Icons.celebration_rounded,
                          size: 18,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            appState.language == AppLanguage.marathi
                                ? 'सण मेसेज नियंत्रण (Festival Msg)'
                                : 'Festival Message Access',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 16),
                    SwitchListTile(
                      key: Key('admin_toggle_wa_festival_${tenant.id}'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      secondary: Icon(
                        Icons.chat_rounded,
                        color: tenant.whatsappFestivalEnabled
                            ? scheme.secondary
                            : scheme.outline,
                      ),
                      title: Text(
                        appState.language == AppLanguage.marathi
                            ? 'WhatsApp सण मेसेज'
                            : 'WhatsApp Festival Msg',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        tenant.whatsappFestivalEnabled
                            ? (appState.language == AppLanguage.marathi
                                ? 'या डेअरीसाठी सुरू आहे'
                                : 'Enabled for this dairy')
                            : (appState.language == AppLanguage.marathi
                                ? 'सुपर अ‍ॅडमिनने बंद केले आहे'
                                : 'Disabled by Super Admin'),
                      ),
                      value: tenant.whatsappFestivalEnabled,
                      onChanged: (val) => appState.updateTenantFestivalAccess(
                        tenantId: tenant.id,
                        whatsappFestivalEnabled: val,
                      ),
                    ),
                    if (tenant.whatsappFestivalEnabled) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 40, bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appState.language == AppLanguage.marathi
                                  ? 'WhatsApp मेसेज अंतर (सेकंद)'
                                  : 'WhatsApp delay between messages',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children:
                                  const [4, 6, 8, 12, 15, 20, 30].map((sec) {
                                return ChoiceChip(
                                  key: Key('admin_wa_delay_${sec}s'),
                                  visualDensity: VisualDensity.compact,
                                  label: Text('${sec}s'),
                                  selected:
                                      tenant.whatsappFestivalDelaySeconds ==
                                          sec,
                                  onSelected: (_) =>
                                      appState.updateTenantFestivalAccess(
                                    tenantId: tenant.id,
                                    whatsappFestivalDelaySeconds: sec,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                    SwitchListTile(
                      key: Key('admin_toggle_sms_festival_${tenant.id}'),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      secondary: Icon(
                        Icons.sms_rounded,
                        color: tenant.smsFestivalEnabled
                            ? scheme.primary
                            : scheme.outline,
                      ),
                      title: Text(
                        appState.language == AppLanguage.marathi
                            ? 'SMS सण मेसेज'
                            : 'SMS Festival Msg',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        tenant.smsFestivalEnabled
                            ? (appState.language == AppLanguage.marathi
                                ? 'या डेअरीसाठी सुरू आहे'
                                : 'Enabled for this dairy')
                            : (appState.language == AppLanguage.marathi
                                ? 'सुपर अ‍ॅडमिनने बंद केले आहे'
                                : 'Disabled by Super Admin'),
                      ),
                      value: tenant.smsFestivalEnabled,
                      onChanged: (val) => appState.updateTenantFestivalAccess(
                        tenantId: tenant.id,
                        smsFestivalEnabled: val,
                      ),
                    ),
                    if (tenant.smsFestivalEnabled) ...[
                      Padding(
                        padding: const EdgeInsets.only(left: 40, bottom: 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              appState.language == AppLanguage.marathi
                                  ? 'SMS मेसेज अंतर (सेकंद)'
                                  : 'SMS delay between messages',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children:
                                  const [2, 4, 6, 8, 12, 15, 20].map((sec) {
                                return ChoiceChip(
                                  key: Key('admin_sms_delay_${sec}s'),
                                  visualDensity: VisualDensity.compact,
                                  label: Text('${sec}s'),
                                  selected:
                                      tenant.smsFestivalDelaySeconds == sec,
                                  onSelected: (_) =>
                                      appState.updateTenantFestivalAccess(
                                    tenantId: tenant.id,
                                    smsFestivalDelaySeconds: sec,
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${strings.manageManagers} (${overview.managers.length})',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () =>
                              showAddManagerDialog(context, tenant.id),
                          icon: const Icon(Icons.person_add_rounded, size: 16),
                          label: Text(strings.addManager),
                        ),
                      ],
                    ),
                    ...overview.managers.map((manager) {
                      final emailText = manager.email.isNotEmpty
                          ? '${manager.email} • '
                          : '';
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  manager.fullName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '$emailText${manager.phone} • ${manager.isActive ? strings.activeStatus : strings.inactiveStatus}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            key: Key('edit_manager_${manager.id}'),
                            onPressed: () => showEditManagerDialog(
                              context,
                              manager: manager,
                            ),
                            tooltip: strings.editManagerTitle,
                            icon: const Icon(Icons.edit_outlined, size: 18),
                          ),
                          IconButton(
                            key: Key('delete_manager_${manager.id}'),
                            onPressed: () => _confirmAndDeleteManager(
                              context,
                              appState: appState,
                              manager: manager,
                            ),
                            tooltip: strings.deleteManagerAction,
                            icon: Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: scheme.error,
                            ),
                          ),
                          Switch(
                            key: Key('toggle_manager_${manager.id}'),
                            value: manager.isActive,
                            onChanged: (_) =>
                                appState.toggleManagerActive(manager.id),
                          ),
                        ],
                      );
                    }),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.tonalIcon(
              onPressed: () {
                appState.switchToManagerTenant(
                  tenant.id,
                  managerId: primaryManager?.id,
                );
                Navigator.of(context).pop();
                onOpenedTenantAsManager();
              },
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              icon: Icon(
                isExpired ? Icons.lock_rounded : Icons.open_in_new_rounded,
                size: 18,
              ),
              label: Text(
                isExpired
                    ? strings.previewLockScreen
                    : strings.openInManagerMode,
              ),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: scheme.error.withValues(alpha: 0.45),
                ),
              ),
              child: ListTile(
                key: const Key('admin_clear_all_data_btn'),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 4,
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.cleaning_services_rounded,
                    size: 20,
                    color: scheme.error,
                  ),
                ),
                title: Text(
                  appState.language == AppLanguage.marathi
                      ? 'सर्व डेटा साफ करा'
                      : 'Clear All Data',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: scheme.error,
                  ),
                ),
                subtitle: Text(
                  appState.language == AppLanguage.marathi
                      ? 'फक्त या डेअरीचे सभासद, साठा, बिले, पेमेंट्स व अहवाल डिलीट करा'
                      : 'Clear members, stock, bills, payments & reports for this dairy',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                trailing: Icon(
                  Icons.chevron_right_rounded,
                  color: scheme.error,
                ),
                onTap: () => _startClearAllDataFlow(
                  context,
                  appState: appState,
                  tenantId: tenant.id,
                  dairyName: displayName,
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('delete_dairy_btn'),
              onPressed: () => _confirmAndDeleteDairy(
                context,
                appState: appState,
                tenantId: tenant.id,
                dairyName: displayName,
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error.withValues(alpha: 0.7)),
                minimumSize: const Size.fromHeight(48),
              ),
              icon: const Icon(Icons.delete_outline_rounded, size: 18),
              label: Text(
                strings.deleteDairyBtn,
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmDualStepDelete(
    BuildContext context, {
    required AppState appState,
    required String subjectName,
    required String step1Title,
    required String step1Message,
    required String step2Title,
    required String step2Message,
    required String checkboxLabel,
    required Key step1ContinueKey,
    required Key step2CheckboxKey,
    required Key step2ConfirmKey,
  }) async {
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;

    final step1Confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: scheme.error),
              const SizedBox(width: 8),
              Expanded(child: Text(step1Title)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  subjectName,
                  style: Theme.of(dialogContext)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(step1Message),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              key: step1ContinueKey,
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: Text(strings.continueBtn),
            ),
          ],
        );
      },
    );

    if (step1Confirmed != true || !context.mounted) return false;

    var understood = false;
    final step2Confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Row(
                children: [
                  Icon(Icons.delete_forever_rounded, color: scheme.error),
                  const SizedBox(width: 8),
                  Expanded(child: Text(step2Title)),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      subjectName,
                      style: Theme.of(dialogContext)
                          .textTheme
                          .titleSmall
                          ?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    Text(step2Message),
                    const SizedBox(height: 12),
                    CheckboxListTile(
                      key: step2CheckboxKey,
                      value: understood,
                      contentPadding: EdgeInsets.zero,
                      controlAffinity: ListTileControlAffinity.leading,
                      onChanged: (val) =>
                          setDialogState(() => understood = val ?? false),
                      title: Text(
                        checkboxLabel,
                        style: Theme.of(dialogContext).textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: Text(strings.cancel),
                ),
                FilledButton(
                  key: step2ConfirmKey,
                  style: FilledButton.styleFrom(
                    backgroundColor: scheme.error,
                    foregroundColor: scheme.onError,
                  ),
                  onPressed: understood
                      ? () => Navigator.of(dialogContext).pop(true)
                      : null,
                  child: Text(strings.deletePermanentlyBtn),
                ),
              ],
            );
          },
        );
      },
    );

    return step2Confirmed == true;
  }

  Future<void> _confirmAndDeleteManager(
    BuildContext context, {
    required AppState appState,
    required ManagerProfile manager,
  }) async {
    final strings = appState.strings;
    final confirmed = await _confirmDualStepDelete(
      context,
      appState: appState,
      subjectName: '${manager.fullName} (${manager.email})',
      step1Title: strings.deleteManagerStep1Title,
      step1Message: strings.deleteManagerStep1Message,
      step2Title: strings.deleteManagerStep2Title,
      step2Message: strings.deleteManagerStep2Message,
      checkboxLabel: strings.deleteManagerConfirmCheckbox,
      step1ContinueKey: const Key('delete_manager_step1_continue'),
      step2CheckboxKey: const Key('delete_manager_step2_checkbox'),
      step2ConfirmKey: const Key('delete_manager_step2_confirm'),
    );
    if (!confirmed || !context.mounted) return;

    await appState.deleteManager(manager.id);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.managerDeletedToast)),
      );
  }

  Future<void> _confirmAndDeleteDairy(
    BuildContext context, {
    required AppState appState,
    required String tenantId,
    required String dairyName,
  }) async {
    final strings = appState.strings;
    final confirmed = await _confirmDualStepDelete(
      context,
      appState: appState,
      subjectName: dairyName,
      step1Title: strings.deleteDairyStep1Title,
      step1Message: strings.deleteDairyStep1Message,
      step2Title: strings.deleteDairyStep2Title,
      step2Message: strings.deleteDairyStep2Message,
      checkboxLabel: strings.deleteDairyConfirmCheckbox,
      step1ContinueKey: const Key('delete_dairy_step1_continue'),
      step2CheckboxKey: const Key('delete_dairy_step2_checkbox'),
      step2ConfirmKey: const Key('delete_dairy_step2_confirm'),
    );

    if (!confirmed || !context.mounted) return;

    await appState.deleteTenant(tenantId);
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.dairyDeletedToast)),
      );
  }

  Future<void> _showManageLicenseDialog(
    BuildContext context, {
    required AppState appState,
    required DairyTenant tenant,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _ManageLicenseDialog(
        appState: appState,
        tenant: tenant,
      ),
    );
  }
}

class _ManageLicenseDialog extends StatefulWidget {
  const _ManageLicenseDialog({
    required this.appState,
    required this.tenant,
  });

  final AppState appState;
  final DairyTenant tenant;

  @override
  State<_ManageLicenseDialog> createState() => _ManageLicenseDialogState();
}

class _ManageLicenseDialogState extends State<_ManageLicenseDialog> {
  late final TextEditingController _keyController;
  late DateTime _issueDate;
  late DateTime _expiryDate;
  late LicenseStatus _status;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final license = widget.tenant.license;
    _keyController = TextEditingController(text: license.licenseKey);
    _issueDate = license.issueDate;
    _expiryDate = license.expiryDate;
    _status = license.status;
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final strings = appState.strings;
    return AlertDialog(
      title: Text(strings.manageLicenseTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const Key('manage_license_key_field'),
              controller: _keyController,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(
                labelText: strings.licenseKeyLabel,
                suffixIcon: IconButton(
                  key: const Key('generate_license_key_btn'),
                  tooltip: strings.generateKeyTooltip,
                  icon: const Icon(Icons.autorenew_rounded),
                  onPressed: () {
                    setState(() {
                      _keyController.text = appState.generateUniqueLicenseKey();
                      _errorText = null;
                    });
                  },
                ),
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              key: const Key('manage_license_issue_date_btn'),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _issueDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null && mounted) {
                  setState(() {
                    _issueDate = picked;
                    _errorText = null;
                  });
                }
              },
              icon: const Icon(Icons.calendar_today_rounded, size: 16),
              label: Text(
                '${strings.issueDateLabel}: ${AppFormatters.formatDate(_issueDate, appState.language)}',
              ),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const Key('manage_license_expiry_date_btn'),
              onPressed: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: _expiryDate,
                  firstDate: DateTime(2020),
                  lastDate: DateTime(2100),
                );
                if (picked != null && mounted) {
                  setState(() {
                    _expiryDate = picked;
                    _errorText = null;
                  });
                }
              },
              icon: const Icon(Icons.event_rounded, size: 16),
              label: Text(
                '${strings.expiryDateLabel}: ${AppFormatters.formatDate(_expiryDate, appState.language)}',
              ),
            ),
            const SizedBox(height: 12),
            Text(
              strings.licenseStatusToggleLabel,
              style: Theme.of(context).textTheme.labelMedium,
            ),
            const SizedBox(height: 6),
            SegmentedButton<LicenseStatus>(
              segments: [
                ButtonSegment(
                  value: LicenseStatus.active,
                  label: Text(strings.statusActive),
                ),
                ButtonSegment(
                  value: LicenseStatus.expired,
                  label: Text(strings.expiredLicenses),
                ),
              ],
              selected: {_status},
              onSelectionChanged: (selected) {
                setState(() {
                  _status = selected.first;
                });
              },
            ),
            if (_errorText != null) ...[
              const SizedBox(height: 10),
              Text(
                _errorText!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.error,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const Key('manage_license_save_btn'),
          onPressed: () {
            final normalizedIssue = DateTime(
              _issueDate.year,
              _issueDate.month,
              _issueDate.day,
            );
            final normalizedExpiry = DateTime(
              _expiryDate.year,
              _expiryDate.month,
              _expiryDate.day,
            );
            if (normalizedExpiry.isBefore(normalizedIssue)) {
              setState(() {
                _errorText = strings.licenseExpiryBeforeIssueError;
              });
              return;
            }
            final ok = appState.updateTenantLicense(
              tenantId: widget.tenant.id,
              licenseKey: _keyController.text,
              issueDate: normalizedIssue,
              expiryDate: normalizedExpiry,
              status: _status,
            );
            if (!ok) {
              setState(() {
                _errorText = strings.licenseInvalidError;
              });
              return;
            }
            Navigator.of(context).pop();
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(content: Text(strings.licenseUpdatedToast)),
              );
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showAddManagerDialog(BuildContext context, String tenantId) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ManagerFormDialog(tenantId: tenantId),
  );
}

Future<void> showEditManagerDialog(
  BuildContext context, {
  required ManagerProfile manager,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _ManagerFormDialog(
      tenantId: manager.tenantId,
      existingManager: manager,
    ),
  );
}

class _ManagerFormDialog extends StatefulWidget {
  const _ManagerFormDialog({
    required this.tenantId,
    this.existingManager,
  });

  final String tenantId;
  final ManagerProfile? existingManager;

  @override
  State<_ManagerFormDialog> createState() => _ManagerFormDialogState();
}

class _ManagerFormDialogState extends State<_ManagerFormDialog> {
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late final TextEditingController _passwordController;
  bool _obscurePassword = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingManager;
    _nameController = TextEditingController(text: existing?.fullName ?? '');
    _phoneController = TextEditingController(text: existing?.phone ?? '');
    _emailController = TextEditingController(text: existing?.email ?? '');
    _passwordController =
        TextEditingController(text: existing?.password ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final isEditing = widget.existingManager != null;

    return AlertDialog(
      title: Text(isEditing ? strings.editManagerTitle : strings.addManager),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('manager_form_name'),
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.managerNameLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('manager_form_phone'),
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.phoneLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('manager_form_email'),
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.managerEmailLabel,
                prefixIcon: const Icon(Icons.email_outlined),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('manager_form_password'),
              controller: _passwordController,
              obscureText: _obscurePassword,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: strings.managerPasswordLabel,
                prefixIcon: const Icon(Icons.lock_outline_rounded),
                suffixIcon: IconButton(
                  onPressed: () =>
                      setState(() => _obscurePassword = !_obscurePassword),
                  icon: Icon(
                    _obscurePassword
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                  ),
                ),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const Key('manager_form_save_btn'),
          onPressed: () {
            final fullName = _nameController.text.trim();
            final email = _emailController.text.trim().toLowerCase();
            final password = _passwordController.text;
            if (fullName.isEmpty) {
              setState(() => _error = strings.invalidInputError);
              return;
            }
            if (email.isEmpty || !email.contains('@') || !email.contains('.')) {
              setState(() => _error = strings.loginInvalidEmailError);
              return;
            }
            if (appState.isManagerEmailInUse(
              email,
              excludeManagerId: widget.existingManager?.id,
            )) {
              setState(() => _error = strings.duplicateManagerEmailError);
              return;
            }
            if (password.length < 4) {
              setState(() => _error = strings.managerPasswordLengthError);
              return;
            }
            final ok = isEditing
                ? appState.updateManager(
                    managerId: widget.existingManager!.id,
                    fullName: fullName,
                    phone: _phoneController.text,
                    email: email,
                    password: password,
                  )
                : appState.addManager(
                    tenantId: widget.tenantId,
                    fullName: fullName,
                    phone: _phoneController.text,
                    email: email,
                    password: password,
                  );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.entrySavedSuccess)),
              );
            } else {
              setState(() => _error = strings.invalidInputError);
            }
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> _startClearAllDataFlow(
  BuildContext context, {
  required AppState appState,
  required String tenantId,
  required String dairyName,
}) async {
  final isMr = appState.language == AppLanguage.marathi;
  final passwordVerified = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _AdminClearDataPasswordDialog(
      appState: appState,
      isMr: isMr,
      dairyName: dairyName,
    ),
  );
  if (passwordVerified != true || !context.mounted) return;

  final confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) {
      final scheme = Theme.of(dialogCtx).colorScheme;
      return AlertDialog(
        icon: Icon(Icons.delete_forever_rounded, color: scheme.error, size: 32),
        iconPadding: const EdgeInsets.only(top: 14, bottom: 4),
        titlePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
        contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
        actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
        title: Text(
          isMr ? 'सर्व डेटा डिलीट करायचा का?' : 'Delete All Data?',
          textAlign: TextAlign.center,
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dairyName,
                style: Theme.of(dialogCtx)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                isMr
                    ? 'यामुळे या डेअरीमधील खालील सर्व डेटा कायमचा डिलीट होईल:'
                    : 'This will permanently delete all of the following data for this dairy:',
                style: Theme.of(dialogCtx).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 6),
              Text(
                isMr
                    ? '• सर्व सभासद व त्यांची खाती\n• सर्व पशुखाद्य साठा व रीस्टॉक नोंदी\n• सर्व खाद्य वाटप, पेमेंट्स आणि जमा\n• सर्व जुनी मस्टर्स व सेटल अहवाल'
                    : '• All members and their accounts\n• All feed stock and restock entries\n• All feed issues and payments\n• All old musters and settled reports',
                style: Theme.of(dialogCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isMr
                      ? 'डेअरी नाव, लायसन्स आणि मॅनेजर लॉगिन सुरक्षित राहतील. डिलीट करण्यापूर्वी बॅकअप घेण्याची शिफारस करतो. ही क्रिया परत फिरवता येणार नाही.'
                      : 'Dairy profile, license, and manager login accounts will remain intact. We recommend taking a backup first. This action cannot be undone.',
                  style: Theme.of(dialogCtx).textTheme.labelSmall?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            key: const Key('clear_data_cancel_confirm_btn'),
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(isMr ? 'रद्द करा' : 'Cancel'),
          ),
          FilledButton.icon(
            key: const Key('clear_data_confirm_delete_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            icon: const Icon(Icons.delete_forever_rounded, size: 18),
            label: Text(isMr ? 'होय, डिलीट करा' : 'Delete All Data'),
          ),
        ],
      );
    },
  );
  if (confirmed != true || !context.mounted) return;

  try {
    await appState.clearAllTenantData(tenantId);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            isMr
                ? '$dairyName मधील सर्व डेटा यशस्वीरित्या डिलीट केला.'
                : 'All data cleared for $dairyName.',
          ),
        ),
      );
  } catch (e) {
    if (!context.mounted) return;
    final msg = e.toString();
    final isPermDenied = msg.contains('permission-denied') ||
        msg.contains('Missing or insufficient permissions');
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: Theme.of(context).colorScheme.error,
          duration: const Duration(seconds: 6),
          content: Text(
            isPermDenied
                ? (isMr
                    ? 'Firebase नियम (firestore.rules) अपडेट नाहीत. कृपया Firebase Console मध्ये नवीन firestore.rules Publish करा.'
                    : 'Firestore permission denied. Please publish the updated firestore.rules in Firebase Console.')
                : (isMr
                    ? 'डेटा डिलीट करताना त्रुटी आली: $msg'
                    : 'Failed to clear data. Please try again.'),
          ),
        ),
      );
  }
}

class _AdminClearDataPasswordDialog extends StatefulWidget {
  const _AdminClearDataPasswordDialog({
    required this.appState,
    required this.isMr,
    required this.dairyName,
  });

  final AppState appState;
  final bool isMr;
  final String dairyName;

  @override
  State<_AdminClearDataPasswordDialog> createState() =>
      _AdminClearDataPasswordDialogState();
}

class _AdminClearDataPasswordDialogState
    extends State<_AdminClearDataPasswordDialog> {
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final pwd = _passwordController.text;
    if (pwd.isEmpty) {
      setState(() {
        _error = widget.isMr
            ? 'कृपया लॉगिन पासवर्ड टाका.'
            : 'Please enter your login password.';
      });
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    final res = await widget.appState.verifyCurrentLoginPassword(pwd);
    if (!mounted) return;
    if (res.error != null) {
      setState(() {
        _verifying = false;
        _error = res.error == LoginError.invalidCredentials
            ? (widget.isMr
                ? 'चुकीचा पासवर्ड. कृपया बरोबर सुपर अ‍ॅडमिन पासवर्ड टाका.'
                : 'Incorrect password. Please enter your Super Admin password.')
            : (widget.isMr
                ? 'पासवर्ड तपासता आला नाही. पुन्हा प्रयत्न करा.'
                : 'Could not verify password. Please try again.');
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isMr = widget.isMr;
    return AlertDialog(
      icon: Icon(Icons.lock_person_rounded, color: scheme.error, size: 28),
      iconPadding: const EdgeInsets.only(top: 14, bottom: 4),
      titlePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      title: Text(
        isMr ? 'लॉगिन पासवर्ड तपासा' : 'Verify Super Admin Password',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isMr
                  ? '${widget.dairyName} चा सर्व डेटा साफ करण्यापूर्वी सुरक्षिततेसाठी तुमचा सुपर अ‍ॅडमिन पासवर्ड टाका.'
                  : 'For security, enter your Super Admin password before clearing all data for ${widget.dairyName}.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('clear_data_password_field'),
              controller: _passwordController,
              obscureText: _obscure,
              enabled: !_verifying,
              decoration: InputDecoration(
                labelText: isMr ? 'लॉगिन पासवर्ड' : 'Login Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                suffixIcon: IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                ),
                isDense: true,
              ),
              onSubmitted: (_) => _verifying ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                key: const Key('clear_data_password_error'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.error,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _verifying ? null : () => Navigator.of(context).pop(false),
          child: Text(isMr ? 'रद्द करा' : 'Cancel'),
        ),
        FilledButton(
          key: const Key('clear_data_verify_btn'),
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: _verifying ? null : _submit,
          child: _verifying
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.onError,
                  ),
                )
              : Text(isMr ? 'तपासा' : 'Verify'),
        ),
      ],
    );
  }
}

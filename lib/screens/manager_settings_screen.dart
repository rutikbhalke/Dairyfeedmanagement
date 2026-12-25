import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class ManagerSettingsScreen extends StatefulWidget {
  const ManagerSettingsScreen({
    super.key,
    this.showDairySettings = true,
    this.showAdminPasswordSettings = false,
  });

  final bool showDairySettings;
  final bool showAdminPasswordSettings;

  @override
  State<ManagerSettingsScreen> createState() => _ManagerSettingsScreenState();
}

class _ManagerSettingsScreenState extends State<ManagerSettingsScreen> {
  final _dairyNameController = TextEditingController();
  final _locationController = TextEditingController();
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _adminNameController = TextEditingController();

  String? _loadedTenantId;
  String? _loadedAdminEmail;
  MusterFrequency _selectedFrequency = MusterFrequency.days15;
  DairyPaymentCollectionMode _selectedPaymentCollectionMode =
      DairyPaymentCollectionMode.both;
  List<int> _selectedPaymentDays = const [20, 5];
  String? _errorText;
  String? _adminNameErrorText;
  String? _passwordErrorText;
  bool _obscureOldPassword = true;
  bool _obscureNewPassword = true;
  bool _isSavingPassword = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final appState = context.read<AppState>();
    final emailKey = appState.session.userEmail ?? '';
    if (_loadedAdminEmail != emailKey ||
        (_adminNameController.text.isEmpty && appState.adminName.isNotEmpty)) {
      _loadedAdminEmail = emailKey;
      _adminNameController.text = appState.adminName;
    }
    final tenant = appState.activeTenant;
    if (tenant != null && tenant.id != _loadedTenantId) {
      _syncFromState(appState);
    }
  }

  void _syncFromState(AppState appState) {
    final tenant = appState.activeTenant;
    if (tenant == null) return;
    final manager = appState.activeManager;
    _loadedTenantId = tenant.id;
    _dairyNameController.text =
        (appState.language == AppLanguage.marathi &&
                tenant.marathiName.trim().isNotEmpty)
            ? tenant.marathiName
            : tenant.name;
    _locationController.text = tenant.location;
    _nameController.text =
        tenant.ownerName.isNotEmpty ? tenant.ownerName : (manager?.fullName ?? '');
    _contactController.text =
        tenant.phone.isNotEmpty ? tenant.phone : (manager?.phone ?? '');
    _selectedFrequency = tenant.musterFrequency;
    _selectedPaymentCollectionMode = tenant.paymentCollectionMode;
    _selectedPaymentDays = List<int>.from(tenant.effectiveMusterPaymentDays);
    _errorText = null;
  }

  @override
  void dispose() {
    _dairyNameController.dispose();
    _locationController.dispose();
    _nameController.dispose();
    _contactController.dispose();
    _oldPasswordController.dispose();
    _newPasswordController.dispose();
    _adminNameController.dispose();
    super.dispose();
  }

  void _saveAdminName() {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final cleanName = _adminNameController.text.trim();
    if (cleanName.isEmpty) {
      setState(() => _adminNameErrorText = strings.invalidInputError);
      return;
    }
    appState.updateAdminName(cleanName);
    setState(() => _adminNameErrorText = null);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.adminNameSavedToast)),
      );
  }

  Future<void> _saveAdminPassword() async {
    if (_isSavingPassword) return;
    setState(() {
      _isSavingPassword = true;
      _passwordErrorText = null;
    });

    final appState = context.read<AppState>();
    final strings = appState.strings;
    final result = await appState.changeSuperAdminPassword(
      oldPassword: _oldPasswordController.text,
      newPassword: _newPasswordController.text,
    );

    if (!mounted) return;
    if (result.error != null) {
      final msg = result.error == LoginError.networkOrServerError &&
              result.detail != null &&
              result.detail!.isNotEmpty
          ? '${strings.loginErrorText(result.error!, UserRole.superAdmin)} (${result.detail})'
          : strings.loginErrorText(result.error!, UserRole.superAdmin);
      setState(() {
        _isSavingPassword = false;
        _passwordErrorText = msg;
      });
      return;
    }

    _oldPasswordController.clear();
    _newPasswordController.clear();
    setState(() {
      _isSavingPassword = false;
      _passwordErrorText = null;
    });
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.passwordChangedSuccess)),
      );
  }

  void _saveSettings() {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final dairyName = _dairyNameController.text.trim();
    final location = _locationController.text.trim();
    final name = _nameController.text.trim();
    final contact = _contactController.text.trim();

    if (dairyName.isEmpty ||
        location.isEmpty ||
        name.isEmpty ||
        contact.isEmpty) {
      setState(() => _errorText = strings.invalidInputError);
      return;
    }

    final saved = appState.updateManagerSettings(
      dairyNameEn: dairyName,
      dairyNameMr: dairyName,
      location: location,
      ownerOrManagerName: name,
      contactNo: contact,
      musterFrequency: _selectedFrequency,
      paymentCollectionMode: _selectedPaymentCollectionMode,
      musterPaymentDays: _selectedPaymentDays,
    );

    if (!saved) {
      setState(() => _errorText = strings.invalidInputError);
      return;
    }

    setState(() => _errorText = null);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.settingsSavedSuccess)),
      );
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final tenant = appState.activeTenant;

    if (tenant != null && tenant.id != _loadedTenantId) {
      _syncFromState(appState);
    }

    final dairyName = tenant == null
        ? strings.appTitle
        : (appState.language == AppLanguage.marathi
            ? tenant.marathiName
            : tenant.name);

    final isDark = appState.themeMode == ThemeMode.dark;

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.navSettings),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (widget.showDairySettings) ...[
              SectionHeader(title: strings.settingsTitle),
              const SizedBox(height: 4),
              Text(
                strings.settingsSubtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 14),
              if (tenant != null)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(
                          Icons.storefront_rounded,
                          color: scheme.primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dairyName,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: scheme.onPrimaryContainer,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              tenant.location,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: scheme.onPrimaryContainer
                                        .withValues(alpha: 0.8),
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        controller: _dairyNameController,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: strings.dairyNameLabel,
                          prefixIcon: const Icon(Icons.storefront_outlined),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_errorText != null) {
                            setState(() => _errorText = null);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _locationController,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: strings.locationLabel,
                          prefixIcon: const Icon(Icons.location_on_outlined),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_errorText != null) {
                            setState(() => _errorText = null);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: strings.ownerOrManagerNameLabel,
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_errorText != null) {
                            setState(() => _errorText = null);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        controller: _contactController,
                        keyboardType: TextInputType.phone,
                        textInputAction: TextInputAction.done,
                        decoration: InputDecoration(
                          labelText: strings.contactNumberLabel,
                          prefixIcon: const Icon(Icons.phone_outlined),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_errorText != null) {
                            setState(() => _errorText = null);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      SearchableDropdownField<MusterFrequency>(
                        value: _selectedFrequency,
                        labelText: strings.musterScheduleLabel,
                        prefixIcon: const Icon(Icons.calendar_month_outlined),
                        searchHintText: strings.searchDropdownHint,
                        noResultsText: strings.noSearchResultsText,
                        items: [
                          SearchableDropdownItem(
                            value: MusterFrequency.days15,
                            label: strings.musterOption15Days,
                          ),
                          SearchableDropdownItem(
                            value: MusterFrequency.days10,
                            label: strings.musterOption10Days,
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() {
                              _selectedFrequency = value;
                              _selectedPaymentDays = value == MusterFrequency.days10
                                  ? (_selectedPaymentDays.length == 3
                                      ? _selectedPaymentDays
                                      : [15, 25, 5])
                                  : (_selectedPaymentDays.length == 2
                                      ? _selectedPaymentDays
                                      : [20, 5]);
                            });
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      Text(
                        strings.musterPaymentDaysTitle,
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: List.generate(
                          _selectedFrequency == MusterFrequency.days10 ? 3 : 2,
                          (index) {
                            final dayVal = index < _selectedPaymentDays.length
                                ? _selectedPaymentDays[index]
                                : 5;
                            return Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  right: index + 1 <
                                          (_selectedFrequency ==
                                                  MusterFrequency.days10
                                              ? 3
                                              : 2)
                                      ? 8
                                      : 0,
                                ),
                                child: DropdownButtonFormField<int>(
                                  key: Key('muster_payment_day_$index'),
                                  initialValue: dayVal.clamp(1, 31),
                                  decoration: InputDecoration(
                                    labelText:
                                        strings.musterPaymentDayLabel(index + 1),
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: List.generate(31, (d) => d + 1)
                                      .map(
                                        (day) => DropdownMenuItem(
                                          value: day,
                                          child: Text('$day'),
                                        ),
                                      )
                                      .toList(),
                                  onChanged: (picked) {
                                    if (picked == null) return;
                                    setState(() {
                                      final updated =
                                          List<int>.from(_selectedPaymentDays);
                                      while (updated.length <= index) {
                                        updated.add(5);
                                      }
                                      updated[index] = picked;
                                      _selectedPaymentDays = updated;
                                    });
                                  },
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                      const SizedBox(height: 14),
                      SearchableDropdownField<DairyPaymentCollectionMode>(
                        key: const Key('settings_payment_collection_dropdown'),
                        value: _selectedPaymentCollectionMode,
                        labelText: strings.paymentCollectionModeLabel,
                        prefixIcon: const Icon(Icons.payments_outlined),
                        searchHintText: strings.searchDropdownHint,
                        noResultsText: strings.noSearchResultsText,
                        items: DairyPaymentCollectionMode.values.map((mode) {
                          return SearchableDropdownItem(
                            value: mode,
                            label: strings.paymentCollectionModeLabelOf(mode),
                          );
                        }).toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(
                              () => _selectedPaymentCollectionMode = value,
                            );
                          }
                        },
                      ),
                      if (_errorText != null) ...[
                        const SizedBox(height: 12),
                        Text(
                          _errorText!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.error,
                                    fontWeight: FontWeight.w600,
                                  ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        onPressed: _saveSettings,
                        icon: const Icon(Icons.save_rounded, size: 18),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        label: Text(
                          strings.saveSettingsBtn,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            if (widget.showAdminPasswordSettings) ...[
              SectionHeader(title: strings.adminNameSectionTitle),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('admin_name_field'),
                        controller: _adminNameController,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _saveAdminName(),
                        decoration: InputDecoration(
                          labelText: strings.adminNameLabel,
                          prefixIcon: const Icon(Icons.person_outline_rounded),
                          border: const OutlineInputBorder(),
                          errorText: _adminNameErrorText,
                        ),
                        onChanged: (_) {
                          if (_adminNameErrorText != null) {
                            setState(() => _adminNameErrorText = null);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      FilledButton.icon(
                        key: const Key('admin_save_name_btn'),
                        onPressed: _saveAdminName,
                        icon: const Icon(Icons.save_rounded, size: 18),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        label: Text(
                          strings.saveNameBtn,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              SectionHeader(title: strings.changePasswordTitle),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('admin_old_password_field'),
                        controller: _oldPasswordController,
                        obscureText: _obscureOldPassword,
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: strings.oldPasswordLabel,
                          prefixIcon: const Icon(Icons.lock_outline_rounded),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscureOldPassword = !_obscureOldPassword,
                            ),
                            icon: Icon(
                              _obscureOldPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_passwordErrorText != null) {
                            setState(() => _passwordErrorText = null);
                          }
                        },
                      ),
                      const SizedBox(height: 14),
                      TextField(
                        key: const Key('admin_new_password_field'),
                        controller: _newPasswordController,
                        obscureText: _obscureNewPassword,
                        textInputAction: TextInputAction.done,
                        onSubmitted: (_) => _saveAdminPassword(),
                        decoration: InputDecoration(
                          labelText: strings.newPasswordLabel,
                          prefixIcon: const Icon(Icons.lock_reset_rounded),
                          suffixIcon: IconButton(
                            onPressed: () => setState(
                              () => _obscureNewPassword = !_obscureNewPassword,
                            ),
                            icon: Icon(
                              _obscureNewPassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                            ),
                          ),
                          border: const OutlineInputBorder(),
                        ),
                        onChanged: (_) {
                          if (_passwordErrorText != null) {
                            setState(() => _passwordErrorText = null);
                          }
                        },
                      ),
                      if (_passwordErrorText != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: scheme.errorContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            _passwordErrorText!,
                            style:
                                Theme.of(context).textTheme.bodySmall?.copyWith(
                                      color: scheme.onErrorContainer,
                                      fontWeight: FontWeight.w600,
                                    ),
                          ),
                        ),
                      ],
                      const SizedBox(height: 16),
                      FilledButton.icon(
                        key: const Key('admin_save_password_btn'),
                        onPressed:
                            _isSavingPassword ? null : _saveAdminPassword,
                        icon: _isSavingPassword
                            ? SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: scheme.onPrimary,
                                ),
                              )
                            : const Icon(Icons.save_rounded, size: 18),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                        ),
                        label: Text(
                          strings.savePasswordBtn,
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
            ],
            // Backup, Theme (Light/Dark) & Logout
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    if (widget.showDairySettings && tenant != null) ...[
                      ListTile(
                        key: const Key('settings_backup_btn'),
                        leading: Icon(
                          Icons.backup_rounded,
                          color: scheme.primary,
                        ),
                        title: Text(
                          strings.backupTileTitle,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => const _BackupManagementDialog(),
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                    SwitchListTile(
                      secondary: Icon(
                        isDark
                            ? Icons.dark_mode_rounded
                            : Icons.light_mode_rounded,
                        color: scheme.primary,
                      ),
                      title: Text(
                        isDark ? strings.darkMode : strings.lightMode,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        '${strings.lightMode} / ${strings.darkMode}',
                      ),
                      value: isDark,
                      onChanged: (_) => appState.toggleTheme(),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: Icon(
                        Icons.logout_rounded,
                        color: scheme.error,
                      ),
                      title: Text(
                        strings.logoutTooltip,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: scheme.error,
                        ),
                      ),
                      onTap: () {
                        Navigator.of(context).popUntil((route) => route.isFirst);
                        appState.logout();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BackupManagementDialog extends StatefulWidget {
  const _BackupManagementDialog();

  @override
  State<_BackupManagementDialog> createState() =>
      _BackupManagementDialogState();
}

class _BackupManagementDialogState extends State<_BackupManagementDialog> {
  late BackupFrequency _schedule;
  late TextEditingController _emailController;
  String? _errorText;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    final tenant = appState.activeTenant;
    _schedule = tenant?.backupFrequency ?? BackupFrequency.musterWise;
    _emailController = TextEditingController();
  }

  @override
  void dispose() {
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final tenant = appState.activeTenant;
    if (tenant == null) return const SizedBox.shrink();

    final lastBackupStr = tenant.lastBackupAt != null
        ? AppFormatters.formatDate(tenant.lastBackupAt!, appState.language)
        : '-';

    return AlertDialog(
      title: Row(
        children: [
          Icon(Icons.backup_rounded, color: scheme.primary),
          const SizedBox(width: 8),
          Expanded(child: Text(strings.backupTileTitle)),
        ],
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                strings.backupScheduleLabel,
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              SegmentedButton<BackupFrequency>(
                key: const Key('backup_schedule_segmented'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: BackupFrequency.musterWise,
                    label: Text(strings.backupWeekly),
                  ),
                  ButtonSegment(
                    value: BackupFrequency.monthly,
                    label: Text(strings.backupMonthly),
                  ),
                ],
                selected: {_schedule},
                onSelectionChanged: (sel) {
                  setState(() => _schedule = sel.first);
                },
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('backup_email_field'),
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                autofillHints: null,
                enableSuggestions: false,
                autocorrect: false,
                decoration: InputDecoration(
                  labelText: strings.backupEmailLabel,
                  prefixIcon: const Icon(Icons.email_outlined),
                  border: const OutlineInputBorder(),
                  errorText: _errorText,
                ),
                onChanged: (_) {
                  if (_errorText != null) setState(() => _errorText = null);
                },
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  'Last Backup: $lastBackupStr',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                key: const Key('take_backup_now_btn'),
                onPressed: () async {
                  final email = _emailController.text.trim();
                  if (email.isEmpty || !email.contains('@')) {
                    setState(() => _errorText = strings.loginInvalidEmailError);
                    return;
                  }
                  final now = DateTime.now();
                  // Update schedule/email first without advancing lastBackupAt yet,
                  // so incremental export reads the previous lastBackupAt.
                  appState.updateBackupSettings(
                    backupFrequency: _schedule,
                    backupEmail: email,
                  );
                  final jsonContent = appState.exportActiveTenantBackupJson();
                  appState.updateBackupSettings(
                    backupFrequency: _schedule,
                    backupEmail: email,
                    lastBackupAt: now,
                  );
                  await BackupService.saveOrShareBackup(
                    tenant: appState.activeTenant!,
                    jsonContent: jsonContent,
                    now: now,
                  );
                  await BackupService.openGoogleDrive();
                  if (!context.mounted) return;
                  Navigator.of(context).pop();
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(content: Text(strings.backupSavedToast)),
                    );
                },
                icon: const Icon(Icons.cloud_upload_rounded, size: 18),
                label: Text(strings.takeBackupNowBtn),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.cancel),
        ),
      ],
    );
  }
}

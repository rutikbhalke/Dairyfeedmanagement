import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/app_strings.dart';
import '../models/app_preferences.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';
import '../services/app_lock_service.dart';
import '../services/native_messaging_service.dart';
import '../services/share_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/animated_ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/festival_message_dialog.dart';
import 'backup_restore_screen.dart';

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

class _ManagerSettingsScreenState extends State<ManagerSettingsScreen>
    with WidgetsBindingObserver {
  final _dairyNameController = TextEditingController();
  final _dairyCodeController = TextEditingController();
  final _locationController = TextEditingController();
  final _nameController = TextEditingController();
  final _contactController = TextEditingController();
  final _oldPasswordController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _adminNameController = TextEditingController();

  String? _loadedTenantId;
  String? _loadedAdminEmail;
  bool _waAutoSendReady = false;
  bool _smsPermReady = false;
  AppLockCapability _appLockCapability = AppLockCapability.unsupported;
  bool _appLockBusy = false;
  MusterFrequency _selectedFrequency = MusterFrequency.days15;
  MusterCuttingMode _selectedCuttingMode = MusterCuttingMode.bagWise;
  DairyPaymentCollectionMode _selectedPaymentCollectionMode =
      DairyPaymentCollectionMode.both;
  WhatsAppSendMode _selectedWhatsAppSendMode = WhatsAppSendMode.off;
  SmsSendMode _selectedSmsSendMode = SmsSendMode.off;
  List<int> _selectedPaymentDays = const [20, 5];
  String? _errorText;
  String? _adminNameErrorText;
  String? _passwordErrorText;
  bool _obscureOldPassword = true;
  bool _obscureNewPassword = true;
  bool _isSavingPassword = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAppLockCapability();
      _refreshNativeMessagingPermissions();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshNativeMessagingPermissions();
    }
  }

  Future<void> _refreshAppLockCapability() async {
    final cap = await context.read<AppState>().getAppLockCapability();
    if (!mounted) return;
    setState(() => _appLockCapability = cap);
  }

  Future<void> _toggleAppLock(bool nextValue) async {
    if (_appLockBusy) return;
    final appState = context.read<AppState>();
    final strings = appState.strings;
    setState(() => _appLockBusy = true);
    final result = await appState.setAppLockEnabled(nextValue);
    if (!mounted) return;
    setState(() => _appLockBusy = false);

    final msg = switch (result) {
      AppLockResult.authenticated =>
        nextValue ? strings.appLockEnabledToast : strings.appLockDisabledToast,
      AppLockResult.notAvailable => strings.appLockNotAvailableToast,
      AppLockResult.notEnrolled => strings.appLockNotEnrolledToast,
      AppLockResult.cancelled => strings.appLockCancelledToast,
      AppLockResult.lockedOut => strings.appLockLockedOutToast,
      _ => strings.appLockFailedToast,
    };
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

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
    _dairyCodeController.text = tenant.dairyCode;
    _locationController.text = tenant.location;
    _nameController.text =
        tenant.ownerName.isNotEmpty ? tenant.ownerName : (manager?.fullName ?? '');
    _contactController.text =
        tenant.phone.isNotEmpty ? tenant.phone : (manager?.phone ?? '');
    _selectedFrequency = tenant.musterFrequency;
    _selectedCuttingMode = tenant.cuttingMode;
    _selectedPaymentCollectionMode = tenant.paymentCollectionMode;
    _selectedWhatsAppSendMode = tenant.whatsappSendMode;
    _selectedSmsSendMode = tenant.smsSendMode;
    _selectedPaymentDays = List<int>.from(tenant.effectiveMusterPaymentDays);
    _errorText = null;
    _refreshNativeMessagingPermissions();
  }

  Future<void> _refreshNativeMessagingPermissions() async {
    final waReady = await NativeMessagingService.isWhatsAppAutoSendEnabled();
    final smsReady = await NativeMessagingService.isSmsPermissionGranted();
    if (!mounted) return;
    setState(() {
      _waAutoSendReady = waReady;
      _smsPermReady = smsReady;
    });
  }

  Future<void> _requestWhatsAppAutoSendPermission() async {
    if (!NativeMessagingService.isAndroidSupported) return;
    final already = await NativeMessagingService.isWhatsAppAutoSendEnabled();
    if (already) {
      if (mounted) setState(() => _waAutoSendReady = true);
      return;
    }
    if (!mounted) return;
    final isMr = context.read<AppState>().language == AppLanguage.marathi;
    final openSettings = await showDialog<bool>(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        icon: Icon(
          Icons.accessibility_new_rounded,
          color: Theme.of(dlgCtx).colorScheme.primary,
          size: 30,
        ),
        title: Text(
          isMr
              ? 'WhatsApp ऑटो-सेंड परवानगी'
              : 'Enable WhatsApp Auto-Send',
          textAlign: TextAlign.center,
        ),
        content: Text(
          isMr
              ? 'बॅग दिल्यानंतर WhatsApp उघडून मेसेज ऑटो पाठवून पुन्हा डेअरीबुकमध्ये परत येण्यासाठी Android Accessibility सेटिंगमध्ये "DairyBook Auto-Send" सुरू करा.'
              : 'Turn on "DairyBook Auto-Send" in Android Accessibility Settings so receipts open in WhatsApp, press Send automatically, and return straight back to DairyBook.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dlgCtx).pop(false),
            child: Text(isMr ? 'नंतर' : 'Later'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dlgCtx).pop(true),
            child: Text(isMr ? 'सेटिंग उघडा' : 'Open Settings'),
          ),
        ],
      ),
    );
    if (openSettings == true) {
      await NativeMessagingService.openAccessibilitySettings();
    }
  }

  Future<void> _requestSmsPermission() async {
    if (!NativeMessagingService.isAndroidSupported) return;
    final granted = await NativeMessagingService.requestSmsPermission();
    if (!mounted) return;
    setState(() => _smsPermReady = granted);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _dairyNameController.dispose();
    _dairyCodeController.dispose();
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
    final dairyCode = _dairyCodeController.text.trim();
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
      dairyCode: dairyCode,
      ownerOrManagerName: name,
      contactNo: contact,
      musterFrequency: _selectedFrequency,
      cuttingMode: _selectedCuttingMode,
      paymentCollectionMode: _selectedPaymentCollectionMode,
      musterPaymentDays: _selectedPaymentDays,
      whatsappSendMode: _selectedWhatsAppSendMode,
      smsSendMode: _selectedSmsSendMode,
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

  Future<void> _startClearAllDataFlow(AppState appState) async {
    final isMr = appState.language == AppLanguage.marathi;
    final passwordVerified = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _ClearDataPasswordDialog(
        appState: appState,
        isMr: isMr,
      ),
    );
    if (passwordVerified != true || !mounted) return;

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        final scheme = Theme.of(dialogCtx).colorScheme;
        return AlertDialog(
          icon: Icon(Icons.delete_forever_rounded, color: scheme.error, size: 36),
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
                isMr
                    ? 'यामुळे या डेअरीमधील खालील सर्व डेटा कायमचा डिलीट होईल:'
                    : 'This will permanently delete all of the following data for this dairy:',
                style: Theme.of(dialogCtx).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              const SizedBox(height: 8),
              Text(
                isMr
                    ? '• सर्व सभासद व त्यांची खाती\n• सर्व पशुखाद्य साठा व रीस्टॉक नोंदी\n• सर्व खाद्य वाटप, पेमेंट्स आणि जमा\n• सर्व जुनी मस्टर्स व सेटल अहवाल'
                    : '• All members and their accounts\n• All feed stock and restock entries\n• All feed issues and payments\n• All old musters and settled reports',
                style: Theme.of(dialogCtx).textTheme.bodySmall,
              ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.errorContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  isMr
                      ? 'डेअरी नाव, लायसन्स आणि तुमचे लॉगिन सुरक्षित राहील. डिलीट करण्यापूर्वी बॅकअप घेण्याची शिफारस करतो. ही क्रिया परत फिरवता येणार नाही.'
                      : 'Your dairy profile, license, and login account will remain intact. We recommend taking a backup first. This action cannot be undone.',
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
    if (confirmed != true || !mounted) return;

    try {
      await appState.clearAllActiveTenantData();
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).popUntil((route) => route.isFirst);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              isMr
                  ? 'सर्व डेअरी डेटा यशस्वीरित्या डिलीट केला.'
                  : 'All dairy data cleared successfully.',
            ),
          ),
        );
    } catch (e) {
      if (!mounted) return;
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
                AnimatedSheenSweep(
                  borderRadius: BorderRadius.circular(18),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: AppTheme.heroGradient(
                        Theme.of(context).brightness,
                        appState.themePreset,
                      ),
                      borderRadius: BorderRadius.circular(18),
                      boxShadow: [
                        BoxShadow(
                          color: scheme.primary.withValues(alpha: 0.24),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.2),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.storefront_rounded,
                            color: Colors.white,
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
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                tenant.location,
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                      color:
                                          Colors.white.withValues(alpha: 0.85),
                                    ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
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
                        key: const Key('settings_dairy_code_field'),
                        controller: _dairyCodeController,
                        textInputAction: TextInputAction.next,
                        textCapitalization: TextCapitalization.characters,
                        decoration: InputDecoration(
                          labelText: appState.language == AppLanguage.marathi
                              ? 'डेअरी कोड (ऐच्छिक)'
                              : 'Dairy Code (optional)',
                          hintText: appState.language == AppLanguage.marathi
                              ? 'उदा. D-101'
                              : 'e.g. D-101',
                          prefixIcon: const Icon(Icons.badge_outlined),
                          border: const OutlineInputBorder(),
                        ),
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
                                  isExpanded: true,
                                  iconSize: 18,
                                  decoration: InputDecoration(
                                    labelText:
                                        strings.musterPaymentDayLabel(index + 1),
                                    border: const OutlineInputBorder(),
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 10,
                                    ),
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
                      Text(
                        appState.language == AppLanguage.marathi
                            ? 'मस्टर कपात पद्धत'
                            : 'Muster Cutting Mode',
                        style: Theme.of(context).textTheme.labelLarge,
                      ),
                      const SizedBox(height: 8),
                      SegmentedButton<MusterCuttingMode>(
                        key: const Key('settings_cutting_mode_segmented'),
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: MusterCuttingMode.bagWise,
                            icon: const Icon(Icons.inventory_2_outlined, size: 16),
                            label: Text(
                              appState.language == AppLanguage.marathi
                                  ? 'बॅगनुसार'
                                  : 'Bag-wise',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          ButtonSegment(
                            value: MusterCuttingMode.moneyWise,
                            icon: const Icon(Icons.currency_rupee_rounded, size: 16),
                            label: Text(
                              appState.language == AppLanguage.marathi
                                  ? 'रकमेनुसार'
                                  : 'Money-wise',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        selected: {_selectedCuttingMode},
                        onSelectionChanged: (sel) {
                          setState(() => _selectedCuttingMode = sel.first);
                        },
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              SectionHeader(
                title: appState.language == AppLanguage.marathi
                    ? 'मेसेज व पावती सेटिंग्ज'
                    : 'Messaging & Receipts',
              ),
              const SizedBox(height: 8),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _WhatsAppSendModeCard(
                        selectedMode: _selectedWhatsAppSendMode,
                        permissionReady: _waAutoSendReady,
                        strings: strings,
                        onChanged: (mode) {
                          setState(() => _selectedWhatsAppSendMode = mode);
                          if (mode == WhatsAppSendMode.direct) {
                            _requestWhatsAppAutoSendPermission();
                          }
                        },
                        onEnablePermission: _requestWhatsAppAutoSendPermission,
                        onOpenFestivalMsg: () => showFestivalMessageDialog(
                          context,
                          channel: FestivalChannel.whatsapp,
                        ),
                      ),
                      const SizedBox(height: 12),
                      _SmsSendModeCard(
                        selectedMode: _selectedSmsSendMode,
                        permissionReady: _smsPermReady,
                        strings: strings,
                        onChanged: (mode) {
                          setState(() => _selectedSmsSendMode = mode);
                          if (mode == SmsSendMode.direct) {
                            _requestSmsPermission();
                          }
                        },
                        onEnablePermission: _requestSmsPermission,
                        onOpenFestivalMsg: () => showFestivalMessageDialog(
                          context,
                          channel: FestivalChannel.sms,
                        ),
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
                      const SizedBox(height: 14),
                      AnimatedPressScale(
                        child: FilledButton.icon(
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
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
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
            // Appearance & Theme Color Picker Section (collapsed row; opens on click)
            SectionHeader(title: strings.appearanceSectionTitle),
            const SizedBox(height: 8),
            _AppearanceThemeSection(
              activePreset: appState.themePreset,
              isDark: isDark,
              language: appState.language,
              strings: strings,
              onOpenThemePicker: () async {
                final applied = await _showThemePickerDialog(
                  context,
                  activePreset: appState.themePreset,
                  isDark: isDark,
                  strings: strings,
                );
                if (applied != null && context.mounted) {
                  await appState.setThemePreset(applied);
                  if (!context.mounted) return;
                  ScaffoldMessenger.of(context)
                    ..hideCurrentSnackBar()
                    ..showSnackBar(
                      SnackBar(
                        content: Text(
                          '${strings.themeAppliedToast} ${strings.themePresetName(applied)}',
                        ),
                      ),
                    );
                }
              },
              onToggleDark: () => appState.toggleTheme(),
              onToggleLanguage: () => appState.toggleLanguage(),
            ),
            const SizedBox(height: 18),

            // Security & App Lock Section (Fingerprint / Face / Mobile PIN)
            SectionHeader(title: strings.securitySectionTitle),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                child: Column(
                  children: [
                    SwitchListTile(
                      key: const Key('settings_app_lock_switch'),
                      contentPadding: EdgeInsets.zero,
                      secondary: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: appState.appLockEnabled
                              ? scheme.secondaryContainer
                              : scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          appState.appLockEnabled
                              ? Icons.fingerprint_rounded
                              : Icons.lock_outline_rounded,
                          size: 20,
                          color: appState.appLockEnabled
                              ? scheme.secondary
                              : scheme.primary,
                        ),
                      ),
                      title: Text(
                        strings.appLockTitle,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        _appLockCapability.supported
                            ? strings.appLockSubtitleSupported
                            : strings.appLockSubtitleUnsupported,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                      value: appState.appLockEnabled,
                      onChanged: _appLockBusy ? null : _toggleAppLock,
                    ),
                    if (_appLockCapability.supported) ...[
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              if (_appLockCapability.hasFingerprint)
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: Icon(
                                    Icons.fingerprint_rounded,
                                    size: 14,
                                    color: scheme.primary,
                                  ),
                                  label: Text(
                                    appState.language == AppLanguage.marathi
                                        ? 'फिंगरप्रिंट'
                                        : 'Fingerprint',
                                  ),
                                ),
                              if (_appLockCapability.hasFace)
                                Chip(
                                  visualDensity: VisualDensity.compact,
                                  avatar: Icon(
                                    Icons.face_rounded,
                                    size: 14,
                                    color: scheme.secondary,
                                  ),
                                  label: Text(
                                    appState.language == AppLanguage.marathi
                                        ? 'फेस लॉक'
                                        : 'Face',
                                  ),
                                ),
                              Chip(
                                visualDensity: VisualDensity.compact,
                                avatar: Icon(
                                  Icons.password_rounded,
                                  size: 14,
                                  color: scheme.tertiary,
                                ),
                                label: Text(
                                  appState.language == AppLanguage.marathi
                                      ? 'पिन / पासवर्ड'
                                      : 'PIN / Password',
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                    if (appState.appLockEnabled) ...[
                      const Divider(height: 1),
                      ListTile(
                        key: const Key('settings_lock_app_now_btn'),
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.lock_rounded,
                          size: 20,
                          color: scheme.primary,
                        ),
                        title: Text(
                          strings.appLockNowBtn,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () {
                          appState.lockAppNow();
                          Navigator.of(context)
                              .popUntil((route) => route.isFirst);
                        },
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),

            // Account & Backup Section
            SectionHeader(title: strings.accountSectionTitle),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: [
                    if (widget.showDairySettings && tenant != null) ...[
                      ListTile(
                        key: const Key('settings_backup_btn'),
                        leading: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.backup_rounded,
                            size: 20,
                            color: scheme.primary,
                          ),
                        ),
                        title: Text(
                          appState.language == AppLanguage.marathi
                              ? 'बॅकअप आणि रिस्टोर'
                              : 'Backup & Restore',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        subtitle: Text(
                          appState.language == AppLanguage.marathi
                              ? 'लोकल बॅकअप व Google Drive सिंक'
                              : 'Local Backup & Google Drive Sync',
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const BackupRestoreScreen(),
                          ),
                        ),
                      ),
                      const Divider(height: 1),
                    ],
                    ListTile(
                      leading: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: scheme.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          Icons.logout_rounded,
                          size: 20,
                          color: scheme.error,
                        ),
                      ),
                      title: Text(
                        strings.logoutTooltip,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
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
            if (widget.showDairySettings && tenant != null) ...[
              const SizedBox(height: 16),
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: scheme.error.withValues(alpha: 0.45),
                  ),
                ),
                child: ListTile(
                  key: const Key('settings_clear_all_data_btn'),
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 6,
                  ),
                  leading: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scheme.errorContainer,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.delete_forever_rounded,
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
                        ? 'सर्व सभासद, साठा, बिले, पेमेंट्स व अहवाल डिलीट करा'
                        : 'Delete all members, stock, bills, payments & reports',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                  trailing: Icon(
                    Icons.chevron_right_rounded,
                    color: scheme.error,
                  ),
                  onTap: () => _startClearAllDataFlow(appState),
                ),
              ),
            ],
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _ClearDataPasswordDialog extends StatefulWidget {
  const _ClearDataPasswordDialog({
    required this.appState,
    required this.isMr,
  });

  final AppState appState;
  final bool isMr;

  @override
  State<_ClearDataPasswordDialog> createState() =>
      _ClearDataPasswordDialogState();
}

class _ClearDataPasswordDialogState extends State<_ClearDataPasswordDialog> {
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
                ? 'चुकीचा पासवर्ड. कृपया बरोबर लॉगिन पासवर्ड टाका.'
                : 'Incorrect password. Please enter your login password.')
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
      icon: Icon(Icons.lock_person_rounded, color: scheme.error, size: 32),
      title: Text(
        isMr ? 'लॉगिन पासवर्ड तपासा' : 'Verify Login Password',
        textAlign: TextAlign.center,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
          Text(
            isMr
                ? 'सर्व डेटा साफ करण्यापूर्वी सुरक्षिततेसाठी तुमचा लॉगिन पासवर्ड टाका.'
                : 'For security, enter your login password before clearing all dairy data.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('clear_data_password_field'),
            controller: _passwordController,
            obscureText: _obscure,
            autofocus: true,
            enabled: !_verifying,
            decoration: InputDecoration(
              labelText: isMr ? 'लॉगिन पासवर्ड' : 'Login Password',
              prefixIcon: const Icon(Icons.lock_outline_rounded, size: 20),
              suffixIcon: IconButton(
                onPressed: () => setState(() => _obscure = !_obscure),
                icon: Icon(
                  _obscure
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 20,
                ),
              ),
              isDense: true,
            ),
            onSubmitted: (_) => _verifying ? null : _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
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

class _AppearanceThemeSection extends StatelessWidget {
  const _AppearanceThemeSection({
    required this.activePreset,
    required this.isDark,
    required this.language,
    required this.strings,
    required this.onOpenThemePicker,
    required this.onToggleDark,
    required this.onToggleLanguage,
  });

  final AppThemePreset activePreset;
  final bool isDark;
  final AppLanguage language;
  final AppStrings strings;
  final VoidCallback onOpenThemePicker;
  final VoidCallback onToggleDark;
  final VoidCallback onToggleLanguage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = AppTheme.palette(activePreset);
    final accent = isDark ? palette.darkPrimary : palette.primary;
    final second = isDark ? palette.secondaryDark : palette.secondaryLight;
    final grad = isDark ? palette.darkGradient : palette.lightGradient;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        child: Column(
          children: [
            // Compact Theme Row — clicking opens full 12-theme gallery modal
            ListTile(
              key: const Key('settings_open_theme_picker_btn'),
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: grad,
                  ),
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: accent.withValues(alpha: 0.28),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.palette_rounded,
                  size: 20,
                  color: Colors.white,
                ),
              ),
              title: Text(
                strings.themeColorTitle,
                style: theme.textTheme.bodyMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              subtitle: Text(
                '${strings.themePresetName(activePreset)} • ${strings.tapToChangeThemeHint}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    width: 10,
                    height: 10,
                    decoration: BoxDecoration(
                      color: second,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 4),
                  const Icon(Icons.chevron_right_rounded),
                ],
              ),
              onTap: onOpenThemePicker,
            ),
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              secondary: Icon(
                isDark ? Icons.dark_mode_rounded : Icons.light_mode_rounded,
                color: scheme.primary,
              ),
              title: Text(
                isDark ? strings.darkMode : strings.lightMode,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text('${strings.lightMode} / ${strings.darkMode}'),
              value: isDark,
              onChanged: (_) => onToggleDark(),
            ),
            const Divider(height: 1),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.translate_rounded, color: scheme.primary),
              title: Text(
                strings.languageLabel,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              trailing: AnimatedLanguagePill(
                label: language == AppLanguage.english ? 'मराठी' : 'EN',
                onTap: onToggleLanguage,
              ),
              onTap: onToggleLanguage,
            ),
          ],
        ),
      ),
    );
  }
}

enum _ThemeFilter { all, standard, mix }

Future<AppThemePreset?> _showThemePickerDialog(
  BuildContext context, {
  required AppThemePreset activePreset,
  required bool isDark,
  required AppStrings strings,
}) {
  return showGeneralDialog<AppThemePreset>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.5),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (_, _, _) => _ThemePickerDialog(
      activePreset: activePreset,
      isDark: isDark,
      strings: strings,
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.93, end: 1.0).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

class _ThemePickerDialog extends StatefulWidget {
  const _ThemePickerDialog({
    required this.activePreset,
    required this.isDark,
    required this.strings,
  });

  final AppThemePreset activePreset;
  final bool isDark;
  final AppStrings strings;

  @override
  State<_ThemePickerDialog> createState() => _ThemePickerDialogState();
}

class _ThemePickerDialogState extends State<_ThemePickerDialog> {
  late AppThemePreset _selected;
  _ThemeFilter _filter = _ThemeFilter.all;

  @override
  void initState() {
    super.initState();
    _selected = widget.activePreset;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final strings = widget.strings;
    final hasChange = _selected != widget.activePreset;
    final pendingPalette = AppTheme.palette(_selected);
    final pendingPrimary =
        widget.isDark ? pendingPalette.darkPrimary : pendingPalette.primary;
    final pendingOnPrimary =
        widget.isDark ? pendingPalette.darkOnPrimary : Colors.white;

    final filtered = switch (_filter) {
      _ThemeFilter.all => AppThemePreset.values,
      _ThemeFilter.standard =>
        AppThemePreset.values.where((p) => !p.isMix).toList(),
      _ThemeFilter.mix => AppThemePreset.values.where((p) => p.isMix).toList(),
    };

    final maxDialogHeight =
        (MediaQuery.of(context).size.height * 0.82).clamp(380.0, 680.0);

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 420,
              maxHeight: maxDialogHeight,
            ),
            child: Material(
              color: scheme.surface,
              elevation: 14,
              shadowColor: Colors.black.withValues(alpha: 0.25),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(color: scheme.outlineVariant),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 16, 10, 8),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: widget.isDark
                                  ? pendingPalette.darkGradient
                                  : pendingPalette.lightGradient,
                            ),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(
                            Icons.palette_rounded,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.themeColorTitle,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              Text(
                                strings.themeColorSubtitle,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                  ),

                  // Category filter bar (All / Standard / Mix Colors) — all 3 visible on narrow phones
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Container(
                      height: 38,
                      padding: const EdgeInsets.all(3),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest
                            .withValues(alpha: 0.7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          for (final item in [
                            (
                              _ThemeFilter.all,
                              strings.themeCategoryAll,
                              const Key('theme_filter_all'),
                            ),
                            (
                              _ThemeFilter.standard,
                              strings.themeCategoryStandard,
                              const Key('theme_filter_standard'),
                            ),
                            (
                              _ThemeFilter.mix,
                              strings.themeCategoryMix,
                              const Key('theme_filter_mix'),
                            ),
                          ])
                            Expanded(
                              child: InkWell(
                                key: item.$3,
                                borderRadius: BorderRadius.circular(9),
                                onTap: () =>
                                    setState(() => _filter = item.$1),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 180),
                                  decoration: BoxDecoration(
                                    color: _filter == item.$1
                                        ? scheme.primary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(9),
                                  ),
                                  alignment: Alignment.center,
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(
                                    item.$2,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                      color: _filter == item.$1
                                          ? scheme.onPrimary
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Scrollable 2-column visual theme preview grid
                  Flexible(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 2, 16, 12),
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final itemWidth = (constraints.maxWidth - 10) / 2;
                          return Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: filtered.map((preset) {
                              return SizedBox(
                                width: itemWidth,
                                child: _ThemeColorPreviewCard(
                                  key: Key('theme_preview_${preset.name}'),
                                  preset: preset,
                                  label: strings.themePresetName(preset),
                                  isActive: preset == widget.activePreset,
                                  isSelected: preset == _selected,
                                  isDark: widget.isDark,
                                  strings: strings,
                                  onTap: () =>
                                      setState(() => _selected = preset),
                                ),
                              );
                            }).toList(),
                          );
                        },
                      ),
                    ),
                  ),

                  // Footer Cancel + Apply Theme
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLow,
                      border: Border(
                        top: BorderSide(color: scheme.outlineVariant),
                      ),
                    ),
                    child: Row(
                      children: [
                        TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          child: Text(strings.cancel),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('apply_theme_color_btn'),
                            onPressed: hasChange
                                ? () => Navigator.of(context).pop(_selected)
                                : null,
                            style: FilledButton.styleFrom(
                              minimumSize: const Size.fromHeight(44),
                              backgroundColor:
                                  hasChange ? pendingPrimary : null,
                              foregroundColor:
                                  hasChange ? pendingOnPrimary : null,
                            ),
                            icon: Icon(
                              hasChange
                                  ? Icons.check_circle_rounded
                                  : Icons.done_all_rounded,
                              size: 18,
                            ),
                            label: Text(
                              hasChange
                                  ? '${strings.applyThemeBtn} (${strings.themePresetName(_selected)})'
                                  : '${strings.appliedBadgeLabel}: ${strings.themePresetName(widget.activePreset)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Visual mini-UI mockup card showing how the app looks in a chosen color theme.
class _ThemeColorPreviewCard extends StatelessWidget {
  const _ThemeColorPreviewCard({
    super.key,
    required this.preset,
    required this.label,
    required this.isActive,
    required this.isSelected,
    required this.isDark,
    required this.strings,
    required this.onTap,
  });

  final AppThemePreset preset;
  final String label;
  final bool isActive;
  final bool isSelected;
  final bool isDark;
  final AppStrings strings;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final p = AppTheme.palette(preset);
    final accent = isDark ? p.darkPrimary : p.primary;
    final second = isDark ? p.secondaryDark : p.secondaryLight;
    final soft = isDark ? p.darkPrimaryContainer : p.primaryContainer;
    final scaffoldBg = isDark ? p.scaffoldDark : p.scaffoldLight;
    final cardBg = isDark ? p.surfaceDark : Colors.white;
    final gradient = isDark ? p.darkGradient : p.lightGradient;

    return AnimatedPressScale(
      pressedScale: 0.96,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: isSelected ? soft.withValues(alpha: 0.45) : scheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? accent : scheme.outlineVariant,
            width: isSelected ? 2.0 : 1.0,
          ),
          boxShadow: isSelected
              ? [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.22),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ]
              : null,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(16),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Mini-app UI mockup preview "image"
                  Stack(
                    children: [
                      Container(
                        height: 82,
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          color: scaffoldBg,
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(
                            color: isDark ? p.outlineDark : p.outlineLight,
                            width: 0.8,
                          ),
                        ),
                        child: Column(
                          children: [
                            // Mini AppBar
                            Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  width: 34,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: (isDark
                                            ? Colors.white
                                            : Colors.black)
                                        .withValues(alpha: 0.25),
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                const Spacer(),
                                Container(
                                  width: 12,
                                  height: 6,
                                  decoration: BoxDecoration(
                                    color: soft,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 5),
                            // Mini gradient hero banner
                            Container(
                              height: 22,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 5),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: gradient),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              alignment: Alignment.centerLeft,
                              child: Row(
                                children: [
                                  Container(
                                    width: 28,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.9),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    width: 12,
                                    height: 6,
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.35),
                                      borderRadius: BorderRadius.circular(3),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 5),
                            // Mini KPI cards
                            Row(
                              children: [
                                Expanded(
                                  child: Container(
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: isDark
                                            ? p.outlineVariantDark
                                            : p.outlineVariantLight,
                                        width: 0.6,
                                      ),
                                    ),
                                    alignment: Alignment.centerLeft,
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Container(
                                      width: 16,
                                      height: 3.5,
                                      decoration: BoxDecoration(
                                        color: accent,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Container(
                                    height: 16,
                                    decoration: BoxDecoration(
                                      color: cardBg,
                                      borderRadius: BorderRadius.circular(4),
                                      border: Border.all(
                                        color: isDark
                                            ? p.outlineVariantDark
                                            : p.outlineVariantLight,
                                        width: 0.6,
                                      ),
                                    ),
                                    alignment: Alignment.centerLeft,
                                    padding: const EdgeInsets.only(left: 4),
                                    child: Container(
                                      width: 14,
                                      height: 3.5,
                                      decoration: BoxDecoration(
                                        color: second,
                                        borderRadius: BorderRadius.circular(2),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const Spacer(),
                            // Mini bottom nav bar
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                              children: [
                                Container(
                                  width: 18,
                                  height: 5,
                                  decoration: BoxDecoration(
                                    color: accent,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                                for (var i = 0; i < 3; i++)
                                  Container(
                                    width: 6,
                                    height: 4,
                                    decoration: BoxDecoration(
                                      color: (isDark
                                              ? Colors.white
                                              : Colors.black)
                                          .withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(2),
                                    ),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      if (isSelected)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.all(2),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              shape: BoxShape.circle,
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.15),
                                  blurRadius: 4,
                                ),
                              ],
                            ),
                            child: Icon(
                              Icons.check_circle_rounded,
                              size: 16,
                              color: accent,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      // Color swatch dots
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: accent,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 3),
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: preset.isMix ? second : soft,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: accent.withValues(alpha: 0.4),
                            width: 0.7,
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          label,
                          style: theme.textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: isSelected ? accent : scheme.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  if (isActive || isSelected) ...[
                    const SizedBox(height: 4),
                    Text(
                      isActive
                          ? strings.appliedBadgeLabel
                          : strings.selectedBadgeLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: isActive ? scheme.secondary : accent,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WhatsAppSendModeCard extends StatelessWidget {
  const _WhatsAppSendModeCard({
    required this.selectedMode,
    required this.permissionReady,
    required this.strings,
    required this.onChanged,
    required this.onEnablePermission,
    required this.onOpenFestivalMsg,
  });

  final WhatsAppSendMode selectedMode;
  final bool permissionReady;
  final AppStrings strings;
  final ValueChanged<WhatsAppSendMode> onChanged;
  final VoidCallback onEnablePermission;
  final VoidCallback onOpenFestivalMsg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final modes = WhatsAppSendMode.values;
    final selectedIndex = modes.indexOf(selectedMode).clamp(0, 2);
    final alignmentX = -1.0 + (selectedIndex * (2.0 / (modes.length - 1)));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selectedMode == WhatsAppSendMode.off
              ? scheme.outlineVariant
              : scheme.secondary.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: scheme.secondaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.chat_rounded,
                  size: 18,
                  color: scheme.secondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.whatsappReceiptSectionTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      strings.whatsappSendModeLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(scale: anim, child: child),
                ),
                child: selectedMode == WhatsAppSendMode.direct
                    ? Padding(
                        key: const ValueKey('wa_festival_btn_visible'),
                        padding: const EdgeInsets.only(left: 8),
                        child: FilledButton.tonalIcon(
                          key: const Key('whatsapp_festival_msg_btn'),
                          onPressed: onOpenFestivalMsg,
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            backgroundColor: scheme.secondaryContainer,
                            foregroundColor: scheme.onSecondaryContainer,
                          ),
                          icon: const Icon(
                            Icons.celebration_rounded,
                            size: 15,
                          ),
                          label: Text(
                            strings.festivalMsgBtnLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onSecondaryContainer,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(
                        key: ValueKey('wa_festival_btn_hidden'),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 44,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(alignmentX, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1.0 / modes.length,
                    heightFactor: 1.0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: selectedMode == WhatsAppSendMode.off
                            ? scheme.surface
                            : scheme.secondary,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: modes.map((mode) {
                    final isSelected = mode == selectedMode;
                    final key = switch (mode) {
                      WhatsAppSendMode.off => const Key('whatsapp_mode_off'),
                      WhatsAppSendMode.manual =>
                        const Key('whatsapp_mode_manual'),
                      WhatsAppSendMode.direct =>
                        const Key('whatsapp_mode_direct'),
                    };
                    final fg = isSelected
                        ? (mode == WhatsAppSendMode.off
                            ? scheme.onSurface
                            : scheme.onSecondary)
                        : scheme.onSurfaceVariant;
                    return Expanded(
                      child: InkWell(
                        key: key,
                        borderRadius: BorderRadius.circular(9),
                        onTap: () => onChanged(mode),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 180),
                            style: theme.textTheme.labelSmall!.copyWith(
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                            child: Text(
                              strings.whatsappSendModeLabelOf(mode),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (selectedMode == WhatsAppSendMode.direct) ...[
            const SizedBox(height: 8),
            _NativePermissionRow(
              key: const Key('whatsapp_permission_row'),
              ready: permissionReady,
              isSms: false,
              onRequestPermission: onEnablePermission,
            ),
          ] else if (selectedMode == WhatsAppSendMode.manual) ...[
            const SizedBox(height: 8),
            Text(
              strings.whatsappSendModeDescOf(selectedMode),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SmsSendModeCard extends StatelessWidget {
  const _SmsSendModeCard({
    required this.selectedMode,
    required this.permissionReady,
    required this.strings,
    required this.onChanged,
    required this.onEnablePermission,
    required this.onOpenFestivalMsg,
  });

  final SmsSendMode selectedMode;
  final bool permissionReady;
  final AppStrings strings;
  final ValueChanged<SmsSendMode> onChanged;
  final VoidCallback onEnablePermission;
  final VoidCallback onOpenFestivalMsg;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final modes = SmsSendMode.values;
    final selectedIndex = modes.indexOf(selectedMode).clamp(0, 2);
    final alignmentX = -1.0 + (selectedIndex * (2.0 / (modes.length - 1)));

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: selectedMode == SmsSendMode.off
              ? scheme.outlineVariant
              : scheme.primary.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  Icons.sms_rounded,
                  size: 18,
                  color: scheme.primary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.smsReceiptSectionTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      strings.whatsappSendModeLabel,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: ScaleTransition(scale: anim, child: child),
                ),
                child: selectedMode == SmsSendMode.direct
                    ? Padding(
                        key: const ValueKey('sms_festival_btn_visible'),
                        padding: const EdgeInsets.only(left: 8),
                        child: FilledButton.tonalIcon(
                          key: const Key('sms_festival_msg_btn'),
                          onPressed: onOpenFestivalMsg,
                          style: FilledButton.styleFrom(
                            visualDensity: VisualDensity.compact,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                          ),
                          icon: const Icon(
                            Icons.celebration_rounded,
                            size: 15,
                          ),
                          label: Text(
                            strings.festivalMsgBtnLabel,
                            style: theme.textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      )
                    : const SizedBox.shrink(
                        key: ValueKey('sms_festival_btn_hidden'),
                      ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            height: 44,
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Stack(
              children: [
                AnimatedAlign(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOutCubic,
                  alignment: Alignment(alignmentX, 0),
                  child: FractionallySizedBox(
                    widthFactor: 1.0 / modes.length,
                    heightFactor: 1.0,
                    child: Container(
                      decoration: BoxDecoration(
                        color: selectedMode == SmsSendMode.off
                            ? scheme.surface
                            : scheme.primary,
                        borderRadius: BorderRadius.circular(9),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.1),
                            blurRadius: 6,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Row(
                  children: modes.map((mode) {
                    final isSelected = mode == selectedMode;
                    final key = switch (mode) {
                      SmsSendMode.off => const Key('sms_mode_off'),
                      SmsSendMode.manual => const Key('sms_mode_manual'),
                      SmsSendMode.direct => const Key('sms_mode_direct'),
                    };
                    final fg = isSelected
                        ? (mode == SmsSendMode.off
                            ? scheme.onSurface
                            : scheme.onPrimary)
                        : scheme.onSurfaceVariant;
                    return Expanded(
                      child: InkWell(
                        key: key,
                        borderRadius: BorderRadius.circular(9),
                        onTap: () => onChanged(mode),
                        child: Center(
                          child: AnimatedDefaultTextStyle(
                            duration: const Duration(milliseconds: 180),
                            style: theme.textTheme.labelSmall!.copyWith(
                              fontWeight: FontWeight.w700,
                              color: fg,
                            ),
                            child: Text(
                              strings.smsSendModeLabelOf(mode),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          if (selectedMode == SmsSendMode.direct) ...[
            const SizedBox(height: 8),
            _NativePermissionRow(
              key: const Key('sms_permission_row'),
              ready: permissionReady,
              isSms: true,
              onRequestPermission: onEnablePermission,
            ),
          ] else if (selectedMode == SmsSendMode.manual) ...[
            const SizedBox(height: 8),
            Text(
              strings.smsSendModeDescOf(selectedMode),
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NativePermissionRow extends StatelessWidget {
  const _NativePermissionRow({
    super.key,
    required this.ready,
    required this.isSms,
    required this.onRequestPermission,
  });

  final bool ready;
  final bool isSms;
  final VoidCallback onRequestPermission;

  @override
  Widget build(BuildContext context) {
    final isMr = context.read<AppState>().language == AppLanguage.marathi;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isAndroid = NativeMessagingService.isAndroidSupported;

    if (!isAndroid) {
      return Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(
          isSms
              ? (isMr
                  ? 'बॅकग्राउंड फ्री SMS Android APK मध्ये SIM वरून चालतो.'
                  : 'Free background SMS runs via SIM in the Android app.')
              : (isMr
                  ? 'ऑटो-ओपन, ऑटो-सेंड व ऑटो-बॅक Android APK मध्ये चालते.'
                  : 'Auto-open, auto-send & auto-return run in the Android app.'),
          style: theme.textTheme.labelSmall?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }

    final fg = ready ? scheme.secondary : scheme.primary;
    final bg = ready
        ? scheme.secondaryContainer.withValues(alpha: 0.65)
        : scheme.primaryContainer.withValues(alpha: 0.55);

    final statusText = isSms
        ? (ready
            ? (isMr ? 'बॅकग्राउंड SMS सुरू' : 'Background SMS Ready')
            : (isMr ? 'SMS परवानगी आवश्यक' : 'SMS Permission Needed'))
        : (ready
            ? (isMr ? 'WhatsApp ऑटो-सेंड सुरू' : 'Auto-Send Ready')
            : (isMr ? 'Accessibility परवानगी आवश्यक' : 'Permission Needed'));

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(
            ready ? Icons.check_circle_rounded : Icons.security_rounded,
            size: 16,
            color: fg,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: fg,
              ),
            ),
          ),
          if (!ready) ...[
            const SizedBox(width: 6),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: const Size(0, 28),
              ),
              onPressed: onRequestPermission,
              child: Text(isMr ? 'परवानगी द्या' : 'Allow'),
            ),
          ],
        ],
      ),
    );
  }
}

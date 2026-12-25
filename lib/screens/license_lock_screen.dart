import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/tenant_models.dart';
import '../state/app_state.dart';

class LicenseLockScreen extends StatefulWidget {
  const LicenseLockScreen({super.key, required this.tenant});

  final DairyTenant tenant;

  @override
  State<LicenseLockScreen> createState() => _LicenseLockScreenState();
}

class _LicenseLockScreenState extends State<LicenseLockScreen> {
  final _keyController = TextEditingController();
  String? _errorText;

  @override
  void didUpdateWidget(covariant LicenseLockScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tenant.id != widget.tenant.id) {
      _keyController.clear();
      _errorText = null;
    }
  }

  @override
  void dispose() {
    _keyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final tenantName = appState.language == AppLanguage.marathi
        ? widget.tenant.marathiName
        : widget.tenant.name;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 84,
              height: 84,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.errorContainer,
              ),
              child: Icon(
                Icons.lock_rounded,
                size: 42,
                color: scheme.error,
              ),
            ),
            const SizedBox(height: 18),
            Text(
              strings.licenseExpiredTitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(height: 8),
            Text(
              tenantName,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            Text(
              strings.licenseExpiredSubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 18),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 6,
                      children: [
                        Text(
                          '${strings.issueDateLabel}: ${AppFormatters.formatDate(widget.tenant.license.issueDate, appState.language)}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                        Text(
                          '${strings.expiryDateLabel}: ${AppFormatters.formatDate(widget.tenant.license.expiryDate, appState.language)}',
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: scheme.error,
                                    fontWeight: FontWeight.bold,
                                  ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _keyController,
                      decoration: InputDecoration(
                        labelText: strings.enterLicenseKeyHint,
                        prefixIcon: const Icon(Icons.key_rounded),
                        border: const OutlineInputBorder(),
                        errorText: _errorText,
                      ),
                      onChanged: (_) => setState(() => _errorText = null),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      strings.licenseKeyOrContactAdminNote,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () {
                        final result = appState.activateLicense(
                          widget.tenant.id,
                          _keyController.text,
                        );
                        switch (result) {
                          case LicenseActivationSuccess():
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(
                                SnackBar(
                                  content: Text(strings.licenseActivatedToast),
                                ),
                              );
                          case LicenseActivationFailure(:final error):
                            setState(() {
                              _errorText = strings.licenseErrorText(error);
                            });
                        }
                      },
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                      ),
                      child: Text(
                        strings.activateLicenseBtn,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: () => appState.canSwitchToSuperAdmin
                  ? appState.switchToSuperAdmin()
                  : appState.logout(),
              icon: Icon(
                appState.canSwitchToSuperAdmin
                    ? Icons.admin_panel_settings_rounded
                    : Icons.logout_rounded,
                size: 18,
              ),
              label: Text(
                appState.canSwitchToSuperAdmin
                    ? strings.switchToSuperAdminEscape
                    : strings.switchAccountSignOut,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

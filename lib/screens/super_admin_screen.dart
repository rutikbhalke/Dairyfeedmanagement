import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'dairy_tenant_detail_screen.dart';

enum AdminDairyFilter { all, active, expiringSoon, expired }

class SuperAdminScreen extends StatefulWidget {
  const SuperAdminScreen({
    super.key,
    required this.tabIndex,
    required this.selectedFilter,
    required this.onSelectFilter,
    required this.onOpenDairiesWithFilter,
    required this.onOpenedTenantAsManager,
  });

  final int tabIndex;
  final AdminDairyFilter selectedFilter;
  final ValueChanged<AdminDairyFilter> onSelectFilter;
  final ValueChanged<AdminDairyFilter> onOpenDairiesWithFilter;
  final VoidCallback onOpenedTenantAsManager;

  @override
  State<SuperAdminScreen> createState() => _SuperAdminScreenState();
}

class _SuperAdminScreenState extends State<SuperAdminScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _searchQuery = '';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      if (_searchQuery != value) {
        setState(() => _searchQuery = value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    return widget.tabIndex == 0
        ? _buildDashboardTab(context, appState)
        : _buildDairiesTab(context, appState);
  }

  Widget _buildDashboardTab(BuildContext context, AppState appState) {
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final activeColors =
        AppTheme.licenseStatusColors(brightness, LicenseVisualState.active);
    final expiringSoonColors = AppTheme.licenseStatusColors(
      brightness,
      LicenseVisualState.expiringSoon,
    );
    final expiredColors =
        AppTheme.licenseStatusColors(brightness, LicenseVisualState.expired);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: strings.superAdminHeader,
          trailing: FilledButton.icon(
            onPressed: () => _showCreateTenantDialog(context),
            icon: const Icon(Icons.add_business_rounded, size: 18),
            label: Text(strings.createDairyTenant),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          strings.licenseSummaryTitle,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
                color: scheme.onSurfaceVariant,
              ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _AdminCountTile(
                title: strings.totalDairies,
                count: appState.tenants.length,
                subtitle:
                    '${appState.activeManagersCount} ${strings.activeManagersCountLabel}',
                icon: Icons.storefront_rounded,
                accentColor: scheme.primary,
                onTap: () =>
                    widget.onOpenDairiesWithFilter(AdminDairyFilter.all),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AdminCountTile(
                title: strings.activeLicenses,
                count: appState.activeLicensesCount,
                subtitle: strings.statusActive,
                icon: Icons.verified_rounded,
                accentColor: activeColors.foreground,
                onTap: () =>
                    widget.onOpenDairiesWithFilter(AdminDairyFilter.active),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: _AdminCountTile(
                title: strings.expiringSoonLicenses,
                count: appState.expiringSoonLicensesCount,
                subtitle: strings.expiringSoonSubtitle,
                icon: Icons.schedule_rounded,
                accentColor: expiringSoonColors.foreground,
                onTap: () => widget.onOpenDairiesWithFilter(
                  AdminDairyFilter.expiringSoon,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _AdminCountTile(
                title: strings.expiredLicenses,
                count: appState.expiredLicensesCount,
                subtitle: strings.licenseExpired1YrLabel,
                icon: Icons.error_outline_rounded,
                accentColor: expiredColors.foreground,
                onTap: () =>
                    widget.onOpenDairiesWithFilter(AdminDairyFilter.expired),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildDairiesTab(BuildContext context, AppState appState) {
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final query = _searchQuery.trim().toLowerCase();

    final filtered = appState.adminOverviews.where((overview) {
      final tenant = overview.tenant;
      final matchesFilter = switch (widget.selectedFilter) {
        AdminDairyFilter.all => true,
        AdminDairyFilter.active => !tenant.license.isExpired,
        AdminDairyFilter.expiringSoon => tenant.license.isExpiringSoon(),
        AdminDairyFilter.expired => tenant.license.isExpired,
      };
      if (!matchesFilter) return false;
      if (query.isEmpty) return true;
      return tenant.name.toLowerCase().contains(query) ||
          tenant.marathiName.toLowerCase().contains(query) ||
          tenant.location.toLowerCase().contains(query);
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: strings.manageDairiesTitle,
          trailing: FilledButton.icon(
            onPressed: () => _showCreateTenantDialog(context),
            icon: const Icon(Icons.add_business_rounded, size: 18),
            label: Text(strings.createDairyTenant),
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _searchController,
          decoration: InputDecoration(
            hintText: strings.searchDairiesHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _searchQuery.isNotEmpty
                ? IconButton(
                    onPressed: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    icon: const Icon(Icons.clear_rounded),
                  )
                : null,
            border: const OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: _onSearchChanged,
        ),
        const SizedBox(height: 10),
        Row(
          children: AdminDairyFilter.values.map((filter) {
            final count = switch (filter) {
              AdminDairyFilter.all => appState.tenants.length,
              AdminDairyFilter.active => appState.activeLicensesCount,
              AdminDairyFilter.expiringSoon =>
                appState.expiringSoonLicensesCount,
              AdminDairyFilter.expired => appState.expiredLicensesCount,
            };
            final label = switch (filter) {
              AdminDairyFilter.all => strings.allFilterLabel,
              AdminDairyFilter.active => strings.statusActive,
              AdminDairyFilter.expiringSoon => strings.expiringSoonLicenses,
              AdminDairyFilter.expired => strings.expiredLicenses,
            };
            final flex = switch (filter) {
              AdminDairyFilter.all => 18,
              AdminDairyFilter.active => 23,
              AdminDairyFilter.expiringSoon => 35,
              AdminDairyFilter.expired => 24,
            };
            final brightness = Theme.of(context).brightness;
            final chipColors = switch (filter) {
              AdminDairyFilter.all => null,
              AdminDairyFilter.active => AppTheme.licenseStatusColors(
                  brightness,
                  LicenseVisualState.active,
                ),
              AdminDairyFilter.expiringSoon => AppTheme.licenseStatusColors(
                  brightness,
                  LicenseVisualState.expiringSoon,
                ),
              AdminDairyFilter.expired => AppTheme.licenseStatusColors(
                  brightness,
                  LicenseVisualState.expired,
                ),
            };
            final isSelected = widget.selectedFilter == filter;
            return Expanded(
              flex: flex,
              child: Padding(
                padding: EdgeInsets.only(
                  right: filter == AdminDairyFilter.expired ? 0 : 6,
                ),
                child: ChoiceChip(
                  showCheckmark: false,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 9,
                  ),
                  labelPadding: EdgeInsets.zero,
                  label: SizedBox(
                    width: double.infinity,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        '$label ($count)',
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 13,
                          color: chipColors?.foreground,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  selected: isSelected,
                  backgroundColor: chipColors?.background,
                  selectedColor: chipColors?.selectedBackground,
                  side: chipColors != null
                      ? BorderSide(
                          color: chipColors.border,
                          width: isSelected ? 1.8 : 1,
                        )
                      : (isSelected
                          ? BorderSide(color: scheme.primary, width: 1.5)
                          : null),
                  onSelected: (_) => widget.onSelectFilter(filter),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  strings.noDairiesMatchFilter,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            ),
          )
        else
          ...filtered.map((overview) {
            final tenant = overview.tenant;
            final displayName = appState.language == AppLanguage.marathi
                ? tenant.marathiName
                : tenant.name;
            final isExpired = tenant.license.isExpired;
            final isExpiringSoon = tenant.license.isExpiringSoon();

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
                : (isExpiringSoon
                    ? strings.expiringSoonLicenses
                    : strings.statusActive);
            final statusBg = statusColors.background;
            final statusFg = statusColors.foreground;

            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: statusColors.border,
                  ),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _openDairyDetail(context, tenant.id),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(9),
                              decoration: BoxDecoration(
                                color: statusBg,
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                Icons.storefront_rounded,
                                size: 20,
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
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    tenant.location,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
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
                            const SizedBox(width: 8),
                            StatusPill(
                              text: statusLabel,
                              backgroundColor: statusBg,
                              foregroundColor: statusFg,
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${strings.expiryDateLabel}: ${AppFormatters.formatDate(tenant.license.expiryDate, appState.language)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context)
                                    .textTheme
                                    .labelSmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton.tonalIcon(
                              onPressed: () =>
                                  _openDairyDetail(context, tenant.id),
                              icon: const Icon(
                                Icons.visibility_rounded,
                                size: 16,
                              ),
                              label: Text(strings.viewAllDetailsBtn),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }),
      ],
    );
  }

  void _openDairyDetail(BuildContext context, String tenantId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DairyTenantDetailScreen(
          tenantId: tenantId,
          onOpenedTenantAsManager: widget.onOpenedTenantAsManager,
        ),
      ),
    );
  }

  Future<void> _showCreateTenantDialog(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const _CreateTenantDialog(),
    );
  }
}

class _AdminCountTile extends StatelessWidget {
  const _AdminCountTile({
    required this.title,
    required this.count,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    required this.onTap,
  });

  final String title;
  final int count;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                  Icon(icon, size: 18, color: accentColor),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                '$count',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: accentColor,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CreateTenantDialog extends StatefulWidget {
  const _CreateTenantDialog();

  @override
  State<_CreateTenantDialog> createState() => _CreateTenantDialogState();
}

class _CreateTenantDialogState extends State<_CreateTenantDialog> {
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  final _phoneController = TextEditingController();
  final _managerNameController = TextEditingController();
  final _managerEmailController = TextEditingController();
  final _managerPasswordController = TextEditingController();
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _locationController.dispose();
    _phoneController.dispose();
    _managerNameController.dispose();
    _managerEmailController.dispose();
    _managerPasswordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;

    return AlertDialog(
      title: Text(strings.createDairyTenant),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('create_dairy_name_en'),
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.dairyNameLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _locationController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.locationLabel,
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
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
              key: const Key('create_dairy_manager_name'),
              controller: _managerNameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.initialManagerNameLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('create_dairy_manager_email'),
              controller: _managerEmailController,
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
              key: const Key('create_dairy_manager_password'),
              controller: _managerPasswordController,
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
          key: const Key('create_dairy_save_btn'),
          onPressed: () {
            final dairyName = _nameController.text.trim();
            final managerEmail = _managerEmailController.text.trim().toLowerCase();
            final managerPassword = _managerPasswordController.text;
            if (dairyName.isEmpty) {
              setState(() => _error = strings.invalidInputError);
              return;
            }
            if (managerEmail.isEmpty ||
                !managerEmail.contains('@') ||
                !managerEmail.contains('.')) {
              setState(() => _error = strings.loginInvalidEmailError);
              return;
            }
            if (appState.isManagerEmailInUse(managerEmail)) {
              setState(() => _error = strings.duplicateManagerEmailError);
              return;
            }
            if (managerPassword.length < 4) {
              setState(() => _error = strings.managerPasswordLengthError);
              return;
            }
            final ok = appState.createTenant(
              name: dairyName,
              marathiName: dairyName,
              location: _locationController.text,
              phone: _phoneController.text,
              initialManagerName: _managerNameController.text,
              initialManagerPhone: _phoneController.text,
              initialManagerEmail: managerEmail,
              initialManagerPassword: managerPassword,
            );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.tenantCreatedSuccess)),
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

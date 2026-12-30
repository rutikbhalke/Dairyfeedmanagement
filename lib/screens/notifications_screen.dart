import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../models/app_notification.dart';
import '../models/app_preferences.dart';
import '../state/app_state.dart';
import '../widgets/muster_settlement_preview_dialog.dart';

/// Activity & alert notification feed showing real dairy events:
/// feed bags issued, payments cut/received, muster settlements, stock restocks,
/// and active low-stock alerts with exact date & time.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _searchController = TextEditingController();
  AppNotificationType? _selectedFilter;
  bool _showLogsTab = false;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final isMr = appState.language == AppLanguage.marathi;
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    final notifItems = appState.tenantNotifications;
    final logItems = appState.tenantActivityLogs;
    final sourceItems = _showLogsTab ? logItems : notifItems;
    final unreadCount = notifItems.where((n) => n.isUnread).length;

    final filtered = sourceItems.where((item) {
      if (_selectedFilter != null) {
        if (_selectedFilter == AppNotificationType.restock) {
          if (item.type != AppNotificationType.restock &&
              item.type != AppNotificationType.lowStock) {
            return false;
          }
        } else if (item.type != _selectedFilter) {
          return false;
        }
      }
      if (_showLogsTab && _query.isNotEmpty) {
        final q = _query.toLowerCase();
        return item.title.toLowerCase().contains(q) ||
            item.subtitle.toLowerCase().contains(q) ||
            item.badgeText.toLowerCase().contains(q) ||
            item.amountText.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    final dateFmt = DateFormat('dd MMM yyyy • hh:mm a');

    return Scaffold(
      appBar: AppBar(
        title: Text(isMr ? 'सूचना' : 'Notifications'),
        actions: [
          if (!_showLogsTab && unreadCount > 0)
            TextButton.icon(
              key: const Key('notifications_mark_read_btn'),
              onPressed: () => appState.markAllNotificationsRead(),
              icon: const Icon(Icons.done_all_rounded, size: 18),
              label: Text(isMr ? 'सर्व वाचले' : 'Mark read'),
            ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 2),
              child: SegmentedButton<bool>(
                key: const Key('notifications_tab_switcher'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.notifications_outlined, size: 16),
                    label: Text(
                      isMr ? 'सूचना' : 'Notifications',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.receipt_long_outlined, size: 16),
                    label: Text(
                      isMr
                          ? 'लॉग्स (${logItems.length})'
                          : 'Logs (${logItems.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                selected: {_showLogsTab},
                onSelectionChanged: (sel) => setState(() {
                  _showLogsTab = sel.first;
                  if (!_showLogsTab) {
                    _query = '';
                    _searchController.clear();
                  }
                }),
              ),
            ),
            if (_showLogsTab)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TextField(
                  key: const Key('notifications_logs_search_field'),
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: isMr
                        ? 'लॉग शोधा (नाव, फीड, टीप)...'
                        : 'Search logs (name, feed, note)...',
                    prefixIcon: const Icon(Icons.search_rounded, size: 18),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 16),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
              ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
              child: Row(
                children: [
                  _FilterChipBtn(
                    key: const Key('notif_filter_all'),
                    label: isMr
                        ? 'सर्व (${sourceItems.length})'
                        : 'All (${sourceItems.length})',
                    selected: _selectedFilter == null,
                    onTap: () => setState(() => _selectedFilter = null),
                  ),
                  const SizedBox(width: 6),
                  _FilterChipBtn(
                    key: const Key('notif_filter_bags'),
                    label: isMr ? 'बॅग वाटप' : 'Bags Issued',
                    selected: _selectedFilter == AppNotificationType.feedIssued,
                    onTap: () => setState(
                      () => _selectedFilter = AppNotificationType.feedIssued,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _FilterChipBtn(
                    key: const Key('notif_filter_payments'),
                    label: isMr ? 'पेमेंट' : 'Payments',
                    selected: _selectedFilter == AppNotificationType.payment,
                    onTap: () => setState(
                      () => _selectedFilter = AppNotificationType.payment,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _FilterChipBtn(
                    key: const Key('notif_filter_settlements'),
                    label: isMr ? 'सेटलमेंट' : 'Settlements',
                    selected: _selectedFilter == AppNotificationType.settlement,
                    onTap: () => setState(
                      () => _selectedFilter = AppNotificationType.settlement,
                    ),
                  ),
                  const SizedBox(width: 6),
                  _FilterChipBtn(
                    key: const Key('notif_filter_stock'),
                    label: isMr ? 'साठा' : 'Stock',
                    selected: _selectedFilter == AppNotificationType.restock,
                    onTap: () => setState(
                      () => _selectedFilter = AppNotificationType.restock,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: filtered.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.notifications_none_rounded,
                              size: 48,
                              color: scheme.outline,
                            ),
                            const SizedBox(height: 10),
                            Text(
                              isMr
                                  ? 'सध्या कोणतीही सूचना उपलब्ध नाही.'
                                  : 'No notifications yet.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(14),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        final visual = _visualFor(item.type, scheme);
                        return Card(
                          margin: EdgeInsets.zero,
                          color: item.isUnread
                              ? scheme.primaryContainer.withValues(alpha: 0.28)
                              : null,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                            side: BorderSide(
                              color: item.type == AppNotificationType.lowStock
                                  ? scheme.error.withValues(alpha: 0.45)
                                  : (item.isUnread
                                      ? scheme.primary.withValues(alpha: 0.35)
                                      : scheme.outlineVariant.withValues(
                                          alpha: 0.65,
                                        )),
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            onTap: item.settlementRecord == null
                                ? null
                                : () => showMusterSettlementPreviewDialog(
                                      context,
                                      previewRecord: item.settlementRecord!,
                                      readOnlySavedReport: true,
                                    ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: visual.bg,
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      visual.icon,
                                      size: 19,
                                      color: visual.fg,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Expanded(
                                              child: Text(
                                                item.title,
                                                style: theme
                                                    .textTheme.bodyMedium
                                                    ?.copyWith(
                                                  fontWeight: item.isUnread
                                                      ? FontWeight.w800
                                                      : FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                            if (item.isUnread) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                width: 8,
                                                height: 8,
                                                margin: const EdgeInsets.only(
                                                  top: 5,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: visual.fg,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          item.subtitle,
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 8,
                                          runSpacing: 4,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              dateFmt.format(item.timestamp),
                                              style: theme.textTheme.labelSmall
                                                  ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                                fontSize: 11,
                                              ),
                                            ),
                                            if (item.badgeText.isNotEmpty)
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 7,
                                                  vertical: 2,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: visual.bg,
                                                  borderRadius:
                                                      BorderRadius.circular(20),
                                                ),
                                                child: Text(
                                                  item.badgeText,
                                                  style: theme
                                                      .textTheme.labelSmall
                                                      ?.copyWith(
                                                    color: visual.fg,
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 10.5,
                                                  ),
                                                ),
                                              ),
                                            if (item.amountText.isNotEmpty)
                                              Text(
                                                item.amountText,
                                                style: theme
                                                    .textTheme.labelMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w800,
                                                  color: visual.fg,
                                                ),
                                              ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }

  ({IconData icon, Color bg, Color fg}) _visualFor(
    AppNotificationType type,
    ColorScheme scheme,
  ) {
    return switch (type) {
      AppNotificationType.lowStock => (
          icon: Icons.warning_amber_rounded,
          bg: scheme.errorContainer,
          fg: scheme.error,
        ),
      AppNotificationType.feedIssued => (
          icon: Icons.inventory_2_rounded,
          bg: scheme.primaryContainer,
          fg: scheme.primary,
        ),
      AppNotificationType.payment => (
          icon: Icons.payments_rounded,
          bg: scheme.secondaryContainer,
          fg: scheme.secondary,
        ),
      AppNotificationType.settlement => (
          icon: Icons.fact_check_rounded,
          bg: scheme.tertiaryContainer,
          fg: scheme.tertiary,
        ),
      AppNotificationType.restock => (
          icon: Icons.add_box_rounded,
          bg: scheme.primaryContainer.withValues(alpha: 0.7),
          fg: scheme.primary,
        ),
    };
  }
}

class _FilterChipBtn extends StatelessWidget {
  const _FilterChipBtn({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return FilterChip(
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      showCheckmark: false,
      label: Text(label, style: const TextStyle(fontSize: 12)),
      selected: selected,
      onSelected: (_) => onTap(),
    );
  }
}

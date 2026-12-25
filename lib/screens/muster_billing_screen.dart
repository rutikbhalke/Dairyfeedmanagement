import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/muster_models.dart';
import '../services/share_service.dart';
import '../state/app_state.dart';
import '../widgets/action_dialogs.dart';
import '../widgets/common_widgets.dart';

class MusterBillingScreen extends StatefulWidget {
  const MusterBillingScreen({super.key});

  @override
  State<MusterBillingScreen> createState() => _MusterBillingScreenState();
}

class _MusterBillingScreenState extends State<MusterBillingScreen> {
  String? _selectedMonthKey;

  String _monthKey(DateTime date) =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final allCycles = appState.reportAvailableMusterCycles;
    final selectedCycle = appState.selectedCycle;
    final totals = appState.selectedCycleTotals;
    final summaries = appState.farmerMusterSummaries;

    // Collect distinct months (newest first) for month-wise muster browsing
    final monthEntries = <String, DateTime>{};
    for (final c in allCycles) {
      final key = _monthKey(c.startDate);
      monthEntries.putIfAbsent(key, () => DateTime(c.startDate.year, c.startDate.month));
    }
    final activeMonthKey =
        (_selectedMonthKey != null && monthEntries.containsKey(_selectedMonthKey))
            ? _selectedMonthKey
            : null;
    final visibleCycles = activeMonthKey == null
        ? allCycles
        : allCycles.where((c) => _monthKey(c.startDate) == activeMonthKey).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: strings.musterLedgerTitleFor(appState.activeMusterFrequency),
        ),
        if (monthEntries.length > 1) ...[
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(strings.allFeedsFilter),
                    selected: activeMonthKey == null,
                    onSelected: (_) => setState(() => _selectedMonthKey = null),
                  ),
                ),
                ...monthEntries.entries.map((entry) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(
                        AppFormatters.formatMonthYear(
                          entry.value,
                          appState.language,
                        ),
                      ),
                      selected: activeMonthKey == entry.key,
                      onSelected: (_) {
                        setState(() => _selectedMonthKey = entry.key);
                        final firstInMonth = allCycles
                            .where((c) => _monthKey(c.startDate) == entry.key)
                            .firstOrNull;
                        if (firstInMonth != null) {
                          appState.selectMusterCycle(firstInMonth.id);
                        }
                      },
                    ),
                  );
                }),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (visibleCycles.isNotEmpty) ...[
          Row(
            children: [
              Expanded(
                child: SearchableDropdownField<String>(
                  key: const Key('muster_cycle_switcher'),
                  value: selectedCycle?.id,
                  labelText: strings.changeMusterLabel,
                  prefixIcon: const Icon(Icons.calendar_month_rounded),
                  searchHintText: strings.searchDropdownHint,
                  noResultsText: strings.noSearchResultsText,
                  items: visibleCycles.map((cycle) {
                    final range =
                        AppFormatters.formatMusterRange(cycle, appState.language);
                    final status = strings.musterStatusLabel(cycle.status);
                    return SearchableDropdownItem(
                      value: cycle.id,
                      label: '$range ($status)',
                    );
                  }).toList(),
                  onChanged: (cycleId) {
                    if (cycleId != null) {
                      appState.selectMusterCycle(cycleId);
                    }
                  },
                ),
              ),
              if (visibleCycles.length > 1 && selectedCycle != null) ...[
                const SizedBox(width: 6),
                IconButton.outlined(
                  key: const Key('muster_prev_btn'),
                  tooltip: strings.selectMusterCycle,
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () {
                    final idx = visibleCycles.indexWhere(
                      (c) => c.id == selectedCycle.id,
                    );
                    if (idx >= 0 && idx + 1 < visibleCycles.length) {
                      appState.selectMusterCycle(visibleCycles[idx + 1].id);
                    }
                  },
                ),
                const SizedBox(width: 4),
                IconButton.outlined(
                  key: const Key('muster_next_btn'),
                  tooltip: strings.selectMusterCycle,
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () {
                    final idx = visibleCycles.indexWhere(
                      (c) => c.id == selectedCycle.id,
                    );
                    if (idx > 0) {
                      appState.selectMusterCycle(visibleCycles[idx - 1].id);
                    }
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
        ],
        if (visibleCycles.length > 1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: visibleCycles.map((cycle) {
                final isSelected = cycle.id == selectedCycle?.id;
                final range = AppFormatters.formatMusterRange(cycle, appState.language);
                final status = strings.musterStatusLabel(cycle.status);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    avatar: Icon(
                      cycle.status == MusterStatus.active
                          ? Icons.calendar_today_rounded
                          : Icons.check_circle_rounded,
                      size: 16,
                    ),
                    label: Text('$range ($status)'),
                    selected: isSelected,
                    onSelected: (_) => appState.selectMusterCycle(cycle.id),
                  ),
                );
              }).toList(),
            ),
          ),
        const SizedBox(height: 12),
        if (selectedCycle != null && totals != null)
          Card(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.65),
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
                          AppFormatters.formatMusterRange(
                            selectedCycle,
                            appState.language,
                          ),
                          style: Theme.of(context)
                              .textTheme
                              .titleLarge
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      StatusPill(
                        text:
                            '${AppFormatters.formatCycleDaysBadge(selectedCycle, appState.language)} • ${strings.musterStatusLabel(selectedCycle.status)}',
                        backgroundColor: selectedCycle.status == MusterStatus.active
                            ? scheme.primaryContainer
                            : scheme.secondaryContainer,
                        foregroundColor: selectedCycle.status == MusterStatus.active
                            ? scheme.onPrimaryContainer
                            : scheme.onSecondaryContainer,
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.openingCarryForward,
                          value: AppFormatters.formatInr(
                            totals.totalOpeningCarryForward,
                          ),
                        ),
                      ),
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.feedTakenInCycle,
                          value: AppFormatters.formatInr(
                            totals.totalFeedIssuedAmount,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.paymentsReceived,
                          value: AppFormatters.formatInr(
                            totals.totalPaymentsReceived,
                          ),
                          valueColor: scheme.primary,
                        ),
                      ),
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.netPendingCarryForward,
                          value: AppFormatters.formatInr(
                            totals.totalNetPendingBalance,
                          ),
                          valueColor: scheme.secondary,
                        ),
                      ),
                    ],
                  ),
                  if (selectedCycle.status == MusterStatus.active) ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => _confirmSettleCycle(context),
                        child: Text(
                          strings.settleAndStartNextCycleFor(
                            appState.activeMusterFrequency,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (!appState.isMilkBillDeductionOnly) ...[
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showRecordPaymentDialog(context),
                  icon: const Icon(Icons.payments_rounded, size: 18),
                  label: Text(
                    strings.recordPaymentAction,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: FilledButton.tonalIcon(
                onPressed: () => showAddFarmerDialog(context),
                icon: const Icon(Icons.person_add_rounded, size: 18),
                label: Text(
                  strings.addFarmerAction,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ...summaries.map((summary) {
          final farmerName = appState.language == AppLanguage.marathi
              ? summary.farmer.marathiName
              : summary.farmer.name;
          final isCleared = summary.netPendingBalance <= 0;

          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                farmerName,
                                style: Theme.of(context)
                                    .textTheme
                                    .titleMedium
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                '${summary.farmer.cattleGroupCode} • ${summary.farmer.phone}',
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
                          text: isCleared
                              ? strings.settledBadge
                              : AppFormatters.formatInr(
                                  summary.netPendingBalance,
                                ),
                          backgroundColor: isCleared
                              ? scheme.primaryContainer
                              : scheme.secondaryContainer,
                          foregroundColor: isCleared
                              ? scheme.onPrimaryContainer
                              : scheme.onSecondaryContainer,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Divider(color: scheme.outline.withValues(alpha: 0.35)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: SummaryStatItem(
                            label: strings.openingCarryForward,
                            value: AppFormatters.formatInr(
                              summary.openingCarryForward,
                            ),
                          ),
                        ),
                        Expanded(
                          child: SummaryStatItem(
                            label: strings.feedTakenInCycle,
                            value: AppFormatters.formatInr(
                              summary.feedTakenAmount,
                            ),
                          ),
                        ),
                        Expanded(
                          child: SummaryStatItem(
                            label: strings.paymentsReceived,
                            value: AppFormatters.formatInr(
                              summary.paymentsReceived,
                            ),
                            valueColor: scheme.primary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _showFarmerHishobSheet(
                              context,
                              summary.farmer.id,
                            ),
                            icon: const Icon(Icons.receipt_rounded, size: 16),
                            label: Text(
                              strings.viewDetailedHishob,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (!appState.isMilkBillDeductionOnly) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.tonal(
                              onPressed: () => showRecordPaymentDialog(
                                context,
                                preselectedFarmerId: summary.farmer.id,
                              ),
                              child: Text(
                                strings.recordPaymentAction,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ],
    );
  }

  Future<void> _confirmSettleCycle(BuildContext context) async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final frequency = appState.activeMusterFrequency;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(strings.settleConfirmTitleFor(frequency)),
        content: Text(strings.settleConfirmMessageFor(frequency)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.confirm),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      appState.settleAndStartNextCycle();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.cycleSettledSuccess)),
      );
    }
  }

  void _showFarmerHishobSheet(BuildContext context, String farmerId) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _FarmerHishobSheet(farmerId: farmerId),
    );
  }
}

class _FarmerHishobSheet extends StatelessWidget {
  const _FarmerHishobSheet({required this.farmerId});

  final String farmerId;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final cycle = appState.selectedCycle;
    final summary = appState.farmerMusterSummaries
        .where((s) => s.farmer.id == farmerId)
        .firstOrNull;

    if (summary == null) {
      return const SizedBox.shrink();
    }

    final farmerName = appState.language == AppLanguage.marathi
        ? summary.farmer.marathiName
        : summary.farmer.name;
    final cycleRange = cycle != null
        ? AppFormatters.formatMusterRange(cycle, appState.language)
        : '';

    final totalBags = summary.issueEntries.fold<double>(
      0.0,
      (sum, e) => sum + e.quantity,
    );
    final deferredTotal = summary.issueEntries
        .where((e) => e.deferToNextMuster)
        .fold<double>(0.0, (sum, e) => sum + e.totalCost);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      strings.detailedHishobTitle,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: scheme.primary,
                          ),
                    ),
                    Text(
                      '$farmerName (${summary.farmer.cattleGroupCode})',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                    Text(
                      '${summary.farmer.phone} • $cycleRange',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              IconButton.filledTonal(
                key: const Key('hishob_share_whatsapp_btn'),
                tooltip: strings.shareHishobWhatsAppBtn,
                onPressed: () async {
                  final text = ShareService.buildMemberHishobText(
                    tenant: appState.activeTenant,
                    member: summary.farmer,
                    activeCycle: cycle,
                    activeSummary: summary,
                    allIssues: appState.feedIssuesForMember(summary.farmer.id),
                    allPayments: appState.paymentsForMember(summary.farmer.id),
                    language: appState.language,
                    strings: strings,
                    periodLabel: cycleRange,
                    openingBalance: summary.openingCarryForward,
                    feedAmount: summary.feedTakenAmount,
                    paymentsAmount: summary.paymentsReceived,
                    pendingBalance: summary.netPendingBalance,
                    periodIssues: summary.issueEntries,
                  );
                  await ShareService.shareOnWhatsApp(
                    message: text,
                    phoneNumber: summary.farmer.phone,
                  );
                },
                icon: const Icon(Icons.share_rounded),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _LedgerRow(
                  label: strings.openingCarryForward,
                  value: AppFormatters.formatInr(summary.openingCarryForward),
                ),
                const SizedBox(height: 6),
                _LedgerRow(
                  label: strings.bagsTakenLabel,
                  value: AppFormatters.formatQty(totalBags),
                ),
                const SizedBox(height: 6),
                _LedgerRow(
                  label: strings.feedTakenInCycle,
                  value: AppFormatters.formatInr(summary.feedTakenAmount),
                ),
                const SizedBox(height: 6),
                _LedgerRow(
                  label: appState.isMilkBillDeductionOnly
                      ? strings.milkBillCutLabel
                      : strings.paymentsReceived,
                  value:
                      '- ${AppFormatters.formatInr(summary.paymentsReceived)}',
                ),
                if (deferredTotal > 0) ...[
                  const SizedBox(height: 6),
                  _LedgerRow(
                    label: strings.deferredToNextLabel,
                    value: AppFormatters.formatInr(deferredTotal),
                  ),
                ],
                const Divider(),
                _LedgerRow(
                  label: strings.netPendingCarryForward,
                  value: AppFormatters.formatInr(summary.netPendingBalance),
                  bold: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => showIssueFeedDialog(
                    context,
                    preselectedFarmerId: summary.farmer.id,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 16),
                  label: Text(strings.issueFeedAction),
                ),
              ),
              if (!appState.isMilkBillDeductionOnly) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton(
                    onPressed: () => showRecordPaymentDialog(
                      context,
                      preselectedFarmerId: summary.farmer.id,
                    ),
                    child: Text(strings.recordPaymentAction),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 16),
          Text(
            strings.issuanceHistory,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          if (summary.issueEntries.isEmpty)
            Text(
              strings.noFeedIssuesYet,
              style: TextStyle(color: scheme.onSurfaceVariant),
            )
          else
            ...summary.issueEntries.map((entry) {
              final feedName = appState.language == AppLanguage.marathi
                  ? entry.feedNameMr
                  : entry.feedNameEn;
              return Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  feedName,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${AppFormatters.formatDate(entry.issuedDate, appState.language)} • ${entry.formatRateDetails(strings.feedUnitDisplay(entry.unit, entry.unitWeightKg), AppFormatters.formatQty, AppFormatters.formatInr, qtyLabel: strings.qtyShortLabel)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppFormatters.formatInr(entry.totalCost),
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      FilterChip(
                        key: Key('toggle_defer_${entry.id}'),
                        selected: entry.deferToNextMuster,
                        label: Text(
                          entry.deferToNextMuster
                              ? strings.deferToNextMusterLabel
                              : strings.cutInCurrentMusterLabel,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                        onSelected: (_) =>
                            appState.toggleFeedIssueDeferToNextMuster(entry.id),
                      ),
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 6),
          Text(
            strings.paymentHistory,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 6),
          if (summary.paymentRecords.isEmpty)
            Text(
              strings.noPaymentsInCycle,
              style: TextStyle(color: scheme.onSurfaceVariant),
            )
          else
            ...summary.paymentRecords.map((payment) {
              final notePart =
                  payment.note.isNotEmpty ? ' • ${payment.note}' : '';
              return Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${strings.paymentModeLabelOf(payment.mode)}$notePart',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            AppFormatters.formatDate(
                                payment.paymentDate, appState.language),
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      AppFormatters.formatInr(payment.amount),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: scheme.primary,
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _LedgerRow extends StatelessWidget {
  const _LedgerRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            color: bold ? scheme.primary : scheme.onSurface,
          ),
        ),
      ],
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/report_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/action_dialogs.dart';
import '../widgets/animated_ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/dashboard_detail_dialogs.dart';
import '../widgets/period_picker_dialog.dart';

class ManagerDashboardScreen extends StatefulWidget {
  const ManagerDashboardScreen({
    super.key,
    required this.onOpenFeedTab,
    required this.onOpenMusterTab,
  });

  final VoidCallback onOpenFeedTab;
  final VoidCallback onOpenMusterTab;

  @override
  State<ManagerDashboardScreen> createState() => _ManagerDashboardScreenState();
}

class _ManagerDashboardScreenState extends State<ManagerDashboardScreen> {
  String? _lastTenantId;
  bool _isCustomDateRange = false;
  String? _selectedCycleId;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  DateTime _resolveStart(AppState appState) {
    final cycle = appState.reportAvailableMusterCycles
            .where((c) => c.id == _selectedCycleId)
            .firstOrNull ??
        appState.selectedCycle;
    if (cycle != null) {
      return DateTime(
        cycle.startDate.year,
        cycle.startDate.month,
        cycle.startDate.day,
      );
    }
    return DateTime(appState.currentDate.year, appState.currentDate.month, 1);
  }

  DateTime _resolveEnd(AppState appState) {
    final cycle = appState.reportAvailableMusterCycles
            .where((c) => c.id == _selectedCycleId)
            .firstOrNull ??
        appState.selectedCycle;
    if (cycle != null) {
      return DateTime(
        cycle.endDate.year,
        cycle.endDate.month,
        cycle.endDate.day,
      );
    }
    final now = appState.currentDate;
    return DateTime(now.year, now.month, now.day);
  }

  Future<void> _openPeriodPicker(
    BuildContext context,
    AppState appState,
  ) async {
    final selection = await showReportPeriodPicker(
      context: context,
      cycles: appState.reportAvailableMusterCycles,
      selectedCycleId: _selectedCycleId ?? appState.selectedCycle?.id,
      initialStartDate: _customStartDate ?? _resolveStart(appState),
      initialEndDate: _customEndDate ?? _resolveEnd(appState),
      today: appState.currentDate,
      language: appState.language,
      strings: appState.strings,
      startOnDateRange: _isCustomDateRange,
    );
    if (selection == null || !mounted) return;
    setState(() {
      switch (selection) {
        case MusterCycleSelection(:final cycleId):
          _isCustomDateRange = false;
          _selectedCycleId = cycleId;
        case CustomDateRangeSelection(:final startDate, :final endDate):
          _isCustomDateRange = true;
          _customStartDate = startDate;
          _customEndDate = endDate;
      }
    });
  }

  void _resetToActiveMuster() {
    setState(() {
      _isCustomDateRange = false;
      _selectedCycleId = null;
      _customStartDate = null;
      _customEndDate = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final tenant = appState.activeTenant;

    if (_lastTenantId != tenant?.id) {
      _lastTenantId = tenant?.id;
      _isCustomDateRange = false;
      _selectedCycleId = null;
      _customStartDate = null;
      _customEndDate = null;
    }

    final availableCycles = appState.reportAvailableMusterCycles;
    final activeCycle = appState.selectedCycle;
    final effectiveCycleId = (_selectedCycleId != null &&
            availableCycles.any((c) => c.id == _selectedCycleId))
        ? _selectedCycleId
        : (activeCycle?.id ?? availableCycles.firstOrNull?.id);
    final effectiveCycle =
        availableCycles.where((c) => c.id == effectiveCycleId).firstOrNull;
    final isViewingActiveMuster = !_isCustomDateRange &&
        (activeCycle == null || effectiveCycleId == activeCycle.id);

    final effectiveStart = _customStartDate ?? _resolveStart(appState);
    final effectiveEnd = _customEndDate ?? _resolveEnd(appState);

    final periodReport = appState.buildPeriodReport(
      periodType: _isCustomDateRange
          ? ReportPeriodType.customRange
          : ReportPeriodType.muster,
      cycleId: effectiveCycleId,
      startDate: effectiveStart,
      endDate: effectiveEnd,
    );

    final openingTotal = periodReport.totalOpeningBalance;
    final issuedTotal = periodReport.totalFeedAmount;
    final totalPaid = periodReport.totalPaymentsAmount;
    final netPending = periodReport.totalPendingBalance;
    final totalDue = openingTotal + issuedTotal;
    final collectedRatio =
        totalDue > 0 ? (totalPaid / totalDue).clamp(0.0, 1.0) : 0.0;
    final activeMemberCount = periodReport.memberRows
        .where(
          (r) =>
              r.openingBalance != 0 ||
              r.feedAmount > 0 ||
              r.paymentsAmount > 0,
        )
        .length;

    final periodIssues = periodReport.memberRows
        .expand((r) => r.issueEntries)
        .toList()
      ..sort((a, b) => b.issuedDate.compareTo(a.issuedDate));
    final periodIssueIds = periodIssues.map((e) => e.id).toSet();
    final settledBagItems = <DashboardBagStatusItem>[];
    final pendingBagItems = <DashboardBagStatusItem>[];
    for (final entry in periodIssues) {
      final rate =
          entry.quantity > 0 ? entry.totalCost / entry.quantity : entry.unitPrice;
      if (entry.settledQty > 0.001) {
        settledBagItems.add(
          DashboardBagStatusItem(
            entry: entry,
            qty: entry.settledQty,
            unitRate: rate,
            amount: entry.settledQty * rate,
          ),
        );
      }
      if (entry.remainingUnsettledQty > 0.001) {
        pendingBagItems.add(
          DashboardBagStatusItem(
            entry: entry,
            qty: entry.remainingUnsettledQty,
            unitRate: rate,
            amount: entry.remainingUnsettledQty * rate,
          ),
        );
      }
    }
    // Include earlier unsettled bags up to the selected period end date so
    // Pending Bags matches carried-forward dues awaiting payment.
    final endCutoff = DateTime(
      effectiveEnd.year,
      effectiveEnd.month,
      effectiveEnd.day,
      23,
      59,
      59,
      999,
    );
    for (final entry in appState.recentTenantFeedIssues) {
      if (periodIssueIds.contains(entry.id)) continue;
      if (entry.issuedDate.isAfter(endCutoff)) continue;
      if (entry.remainingUnsettledQty <= 0.001) continue;
      final rate =
          entry.quantity > 0 ? entry.totalCost / entry.quantity : entry.unitPrice;
      pendingBagItems.add(
        DashboardBagStatusItem(
          entry: entry,
          qty: entry.remainingUnsettledQty,
          unitRate: rate,
          amount: entry.remainingUnsettledQty * rate,
          isOldPending: true,
        ),
      );
    }
    final settledBagsCount =
        settledBagItems.fold<double>(0.0, (sum, i) => sum + i.qty);
    final settledBagsAmount =
        settledBagItems.fold<double>(0.0, (sum, i) => sum + i.amount);
    final pendingBagsCount =
        pendingBagItems.fold<double>(0.0, (sum, i) => sum + i.qty);

    final periodPayments = periodReport.memberRows
        .expand((r) => r.paymentRecords)
        .toList()
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    final paymentBreakdown = buildDashboardPaymentBreakdown(
      periodPayments: periodPayments,
      settlementRecords: appState.tenantSettlementRecords,
      allTenantIssues: appState.recentTenantFeedIssues,
      isMr: isMr,
    );
    final totalPeriodBags = periodIssues.fold<double>(
      0.0,
      (sum, entry) => sum + entry.quantity,
    );
    final recentIssues = periodIssues.take(5).toList();
    final bagsWord = isMr ? 'बॅग' : 'Bags';

    final daySpan = effectiveEnd.difference(effectiveStart).inDays + 1;
    final periodHeadline = _isCustomDateRange
        ? AppFormatters.formatDateRange(
            effectiveStart,
            effectiveEnd,
            appState.language,
          )
        : (effectiveCycle != null
            ? AppFormatters.formatMusterRange(
                effectiveCycle,
                appState.language,
              )
            : '-');
    final heroTitle = _isCustomDateRange
        ? (daySpan == 1
            ? (isMr ? 'निवडलेली तारीख' : 'Selected Date')
            : (isMr ? 'निवडलेला कालावधी' : 'Selected Date Range'))
        : strings.activeMusterCycleFor(appState.activeMusterFrequency);
    final heroPill = _isCustomDateRange
        ? (isMr ? '$daySpan दिवस' : (daySpan == 1 ? '1 Day' : '$daySpan Days'))
        : (effectiveCycle != null
            ? strings.musterStatusLabel(effectiveCycle.status)
            : '-');
    final periodSubtitle = _isCustomDateRange
        ? (daySpan == 1
            ? (isMr ? 'दैनिक हिशोब' : 'Daily Summary')
            : (isMr ? '$daySpan दिवसांचा हिशोब' : '$daySpan Days Summary'))
        : strings.musterCycleBadgeFor(appState.activeMusterFrequency);
    final tenantDisplayName = tenant == null
        ? ''
        : (isMr ? tenant.marathiName : tenant.name);
    final heroSubtitle = _isCustomDateRange
        ? '$periodSubtitle • $tenantDisplayName'
        : '${strings.musterCycleBadgeFor(appState.activeMusterFrequency)}${effectiveCycle != null ? ' • ${AppFormatters.formatCycleDaysBadge(effectiveCycle, appState.language)}' : ''} • $tenantDisplayName';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (tenant != null && (effectiveCycle != null || _isCustomDateRange))
          EntranceFadeSlide(
            delayMs: 0,
            offsetY: 14,
            child: AnimatedSheenSweep(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  gradient: AppTheme.heroGradient(Theme.of(context).brightness),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.28),
                      blurRadius: 16,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(6),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Icon(
                                  _isCustomDateRange
                                      ? Icons.date_range_rounded
                                      : Icons.calendar_month_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  heroTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelLarge
                                      ?.copyWith(
                                        color:
                                            Colors.white.withValues(alpha: 0.94),
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        StatusPill(
                          text: heroPill,
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                          foregroundColor: Colors.white,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: InkWell(
                            key: const Key('dashboard_period_selector_btn'),
                            borderRadius: BorderRadius.circular(12),
                            onTap: () => _openPeriodPicker(context, appState),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                children: [
                                  Flexible(
                                    child: Text(
                                      periodHeadline,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Theme.of(context)
                                          .textTheme
                                          .headlineSmall
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w800,
                                            letterSpacing: -0.3,
                                          ),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color:
                                          Colors.white.withValues(alpha: 0.2),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                      Icons.keyboard_arrow_down_rounded,
                                      size: 18,
                                      color: Colors.white,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        if (!isViewingActiveMuster) ...[
                          const SizedBox(width: 8),
                          Material(
                            color: Colors.white.withValues(alpha: 0.22),
                            borderRadius: BorderRadius.circular(20),
                            child: InkWell(
                              key: const Key('dashboard_reset_period_btn'),
                              borderRadius: BorderRadius.circular(20),
                              onTap: _resetToActiveMuster,
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.refresh_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    ),
                                    const SizedBox(width: 4),
                                    Text(
                                      isMr ? 'सक्रिय' : 'Active',
                                      style: Theme.of(context)
                                          .textTheme
                                          .labelSmall
                                          ?.copyWith(
                                            color: Colors.white,
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      heroSubtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    if (!appState.isMilkBillDeductionOnly && totalDue > 0) ...[
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              strings.paymentsReceived,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: Colors.white.withValues(alpha: 0.86),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            '${(collectedRatio * 100).round()}%',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AnimatedProgressBar(
                        progress: collectedRatio,
                        fillColor: Colors.white,
                        trackColor: Colors.white.withValues(alpha: 0.24),
                        height: 6,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: EntranceFadeSlide(
                delayMs: 70,
                child: MetricCard(
                  key: const Key('dashboard_total_issued_card'),
                  title: strings.totalFeedIssued,
                  value: AppFormatters.formatInr(issuedTotal),
                  animatedCurrencyValue: issuedTotal,
                  subtitle:
                      '$activeMemberCount ${strings.membersCountLabel} • ${AppFormatters.formatQty(totalPeriodBags)} $bagsWord',
                  icon: Icons.receipt_long_rounded,
                  accentColor: scheme.primary,
                  onTap: () => showDashboardFeedIssuedDialog(
                    context,
                    periodLabel: periodHeadline,
                    issues: periodIssues,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EntranceFadeSlide(
                delayMs: 120,
                child: MetricCard(
                  key: const Key('dashboard_payments_card'),
                  title: strings.paymentsReceived,
                  value: AppFormatters.formatInr(totalPaid),
                  animatedCurrencyValue: totalPaid,
                  subtitle:
                      '${AppFormatters.formatQty(paymentBreakdown.totalBags)} ${isMr ? 'बॅग जमा' : 'Bags Paid'}',
                  icon: Icons.payments_rounded,
                  accentColor: scheme.secondary,
                  onTap: () => showDashboardPaymentsDialog(
                    context,
                    periodLabel: periodHeadline,
                    rows: paymentBreakdown.rows,
                    totalBags: paymentBreakdown.totalBags,
                    totalAmount: paymentBreakdown.totalAmount,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: EntranceFadeSlide(
                delayMs: 155,
                child: MetricCard(
                  key: const Key('dashboard_settled_card'),
                  title: isMr ? 'सेटल बॅग' : 'Settled',
                  value: AppFormatters.formatInr(settledBagsAmount),
                  animatedCurrencyValue: settledBagsAmount,
                  subtitle:
                      '${AppFormatters.formatQty(settledBagsCount)} $bagsWord',
                  icon: Icons.task_alt_rounded,
                  accentColor: scheme.secondary,
                  onTap: () => showDashboardBagStatusDialog(
                    context,
                    periodLabel: periodHeadline,
                    items: settledBagItems,
                    isSettledMode: true,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EntranceFadeSlide(
                delayMs: 180,
                child: MetricCard(
                  key: const Key('dashboard_pending_card'),
                  title: isMr ? 'बाकी' : 'Pending',
                  value: AppFormatters.formatInr(netPending),
                  animatedCurrencyValue: netPending,
                  subtitle:
                      '${AppFormatters.formatQty(pendingBagsCount)} $bagsWord',
                  icon: Icons.account_balance_wallet_rounded,
                  accentColor: pendingBagsCount > 0.001
                      ? scheme.error
                      : scheme.tertiary,
                  onTap: () => showDashboardBagStatusDialog(
                    context,
                    periodLabel: periodHeadline,
                    items: pendingBagItems,
                    isSettledMode: false,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (appState.tenantFeeds.isNotEmpty) ...[
          const SizedBox(height: 14),
          EntranceFadeSlide(
            delayMs: 210,
            child: _FeedStockBreakdownCard(
              feeds: appState.tenantFeeds,
              language: appState.language,
              onOpenFeedTab: widget.onOpenFeedTab,
            ),
          ),
        ],
        const SizedBox(height: 16),
        EntranceFadeSlide(
          delayMs: 250,
          child: SectionHeader(title: strings.quickActions),
        ),
        const SizedBox(height: 8),
        EntranceFadeSlide(
          delayMs: 280,
          child: Row(
            children: [
              Expanded(
                child: AnimatedPressScale(
                  child: FilledButton.icon(
                    onPressed: () => showIssueFeedDialog(context),
                    icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                    label: Text(
                      strings.issueFeedAction,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ),
              if (!appState.isMilkBillDeductionOnly) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: AnimatedPressScale(
                    child: FilledButton.tonalIcon(
                      onPressed: () => showRecordPaymentDialog(context),
                      icon: const Icon(Icons.payments_rounded, size: 18),
                      label: Text(
                        strings.recordPaymentAction,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 18),
        EntranceFadeSlide(
          delayMs: 310,
          child: SectionHeader(
            title: strings.recentFeedLedger,
            trailing: OutlinedButton(
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                minimumSize: const Size(0, 36),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
              ),
              onPressed: widget.onOpenMusterTab,
              child: Text(
                strings.navMusterFor(appState.activeMusterFrequency),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (recentIssues.isEmpty)
          EntranceFadeSlide(
            delayMs: 340,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  _isCustomDateRange
                      ? (isMr
                          ? 'निवडलेल्या कालावधीत खाद्य वाटप नाही.'
                          : 'No feed issues in the selected period.')
                      : strings.noFeedIssuesYet,
                ),
              ),
            ),
          )
        else
          ...recentIssues.asMap().entries.map((entry) {
            final idx = entry.key;
            final issue = entry.value;
            final farmer = appState.findFarmerById(issue.farmerId);
            final farmerName = farmer != null
                ? (appState.language == AppLanguage.marathi
                    ? farmer.marathiName
                    : farmer.name)
                : issue.farmerId;
            final memberTitle = farmer != null
                ? '${farmer.cattleGroupCode} • $farmerName'
                : farmerName;
            final feedName = appState.language == AppLanguage.marathi
                ? issue.feedNameMr
                : issue.feedNameEn;
            final initial = farmerName.trim().isNotEmpty
                ? farmerName.trim()[0].toUpperCase()
                : 'M';
            return EntranceFadeSlide(
              delayMs: 330 + (idx * 50),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AnimatedPressScale(
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: scheme.primaryContainer,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: Text(
                              initial,
                              style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: scheme.primary,
                                fontSize: 15,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  memberTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13.5,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '$feedName • ${issue.formatRateDetails(strings.feedUnitDisplay(issue.unit, issue.unitWeightKg), AppFormatters.formatQty, AppFormatters.formatInr, qtyLabel: strings.qtyShortLabel)} • ${AppFormatters.formatDate(issue.issuedDate, appState.language)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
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
                          const SizedBox(width: 8),
                          Text(
                            AppFormatters.formatInr(issue.totalCost),
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: scheme.primary,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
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
          }),
      ],
    );
  }
}

class _FeedStockBreakdownCard extends StatelessWidget {
  const _FeedStockBreakdownCard({
    required this.feeds,
    required this.language,
    required this.onOpenFeedTab,
  });

  final List<FeedItem> feeds;
  final AppLanguage language;
  final VoidCallback onOpenFeedTab;

  @override
  Widget build(BuildContext context) {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = language == AppLanguage.marathi;

    // Show low-stock items first so urgent restocks stand out immediately.
    final sorted = List<FeedItem>.from(feeds)
      ..sort((a, b) {
        final aLow = a.isLowStock ? 0 : 1;
        final bLow = b.isLowStock ? 0 : 1;
        if (aLow != bLow) return aLow.compareTo(bLow);
        return a.stockQty.compareTo(b.stockQty);
      });
    final visible = sorted.take(5).toList();
    final lowCount = feeds.where((f) => f.isLowStock).length;

    return Card(
      key: const Key('dashboard_feed_stock_card'),
      child: Padding(
        padding: const EdgeInsets.all(14),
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
                    Icons.inventory_2_rounded,
                    size: 16,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isMr ? 'उपलब्ध पशुखाद्य साठा' : 'Available Feed Stock',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onOpenFeedTab,
                  child: Text(strings.viewAllDetailsBtn),
                ),
              ],
            ),
            if (lowCount > 0) ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: StatusPill(
                  text: '$lowCount ${strings.lowStockBadge}',
                  backgroundColor: scheme.errorContainer,
                  foregroundColor: scheme.onErrorContainer,
                ),
              ),
            ],
            const SizedBox(height: 10),
            for (var i = 0; i < visible.length; i++) ...[
              Builder(
                builder: (context) {
                  final feed = visible[i];
                  final isLow = feed.isLowStock;
                  final name = isMr ? feed.nameMr : feed.nameEn;
                  final unit = strings.feedUnitDisplay(
                    feed.unit,
                    feed.unitWeightKg,
                  );
                  final ratio = feed.stockFillRatio;
                  final stockColors = AppTheme.stockStatusColors(
                    scheme,
                    isLowStock: isLow,
                  );
                  final accent = stockColors.barFill;
                  final badgeBg = stockColors.badgeBackground;
                  final badgeFg = stockColors.badgeForeground;

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: onOpenFeedTab,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 6,
                        horizontal: 4,
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      '$unit • ${AppFormatters.formatInr(feed.activeUnitPrice)}',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  '${AppFormatters.formatQty(feed.stockQty)} ${strings.qtyShortLabel}',
                                  style: theme.textTheme.labelMedium?.copyWith(
                                    color: badgeFg,
                                    fontWeight: FontWeight.w800,
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          AnimatedProgressBar(
                            progress: ratio,
                            fillColor: accent,
                            trackColor: scheme.surfaceContainerHighest,
                            height: 5,
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
              if (i + 1 < visible.length) const Divider(height: 4),
            ],
          ],
        ),
      ),
    );
  }
}

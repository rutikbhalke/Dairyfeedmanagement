import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/muster_models.dart';
import '../state/app_state.dart';
import '../widgets/action_dialogs.dart';
import '../widgets/common_widgets.dart';

class ManagerDashboardScreen extends StatelessWidget {
  const ManagerDashboardScreen({
    super.key,
    required this.onOpenFeedTab,
    required this.onOpenMusterTab,
  });

  final VoidCallback onOpenFeedTab;
  final VoidCallback onOpenMusterTab;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final tenant = appState.activeTenant;
    final cycle = appState.selectedCycle;
    final totals = appState.selectedCycleTotals;
    final recentIssues = appState.recentTenantFeedIssues.take(5).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (tenant != null && cycle != null)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(18),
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
                          Icon(Icons.calendar_month_rounded,
                              size: 18, color: scheme.primary),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              strings.activeMusterCycleFor(
                                appState.activeMusterFrequency,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: scheme.onPrimaryContainer,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    StatusPill(
                      text: strings.musterStatusLabel(cycle.status),
                      backgroundColor: cycle.status == MusterStatus.active
                          ? scheme.primary
                          : scheme.secondary,
                      foregroundColor: scheme.onPrimary,
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppFormatters.formatMusterRange(cycle, appState.language),
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${strings.musterCycleBadgeFor(appState.activeMusterFrequency)} • ${AppFormatters.formatCycleDaysBadge(cycle, appState.language)} • ${appState.language == AppLanguage.marathi ? tenant.marathiName : tenant.name}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onPrimaryContainer.withValues(alpha: 0.85),
                      ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                title: strings.totalFeedIssued,
                value:
                    AppFormatters.formatInr(totals?.totalFeedIssuedAmount ?? 0),
                subtitle:
                    '${totals?.activeFarmerCount ?? 0} ${strings.membersCountLabel}',
                icon: Icons.receipt_long_rounded,
                accentColor: scheme.primary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MetricCard(
                title: strings.paymentsReceived,
                value:
                    AppFormatters.formatInr(totals?.totalPaymentsReceived ?? 0),
                subtitle: strings.musterCycleBadgeFor(
                  appState.activeMusterFrequency,
                ),
                icon: Icons.payments_rounded,
                accentColor: scheme.tertiary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: MetricCard(
                title: strings.netPendingCarryForward,
                value: AppFormatters.formatInr(
                    totals?.totalNetPendingBalance ?? 0),
                subtitle:
                    '${strings.openingCarryForward}: ${AppFormatters.formatInr(totals?.totalOpeningCarryForward ?? 0)}',
                icon: Icons.account_balance_wallet_rounded,
                accentColor: scheme.secondary,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: MetricCard(
                title: strings.totalStockValue,
                value: AppFormatters.formatInr(appState.totalStockValue),
                subtitle:
                    '${appState.tenantFeeds.length} ${strings.feedCatalogAndStock}',
                icon: Icons.inventory_2_rounded,
                accentColor: scheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionHeader(title: strings.quickActions),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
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
            if (!appState.isMilkBillDeductionOnly) ...[
              const SizedBox(width: 8),
              Expanded(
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
            ],
          ],
        ),
        const SizedBox(height: 18),
        SectionHeader(
          title: strings.recentFeedLedger,
          trailing: OutlinedButton(
            onPressed: onOpenMusterTab,
            child: Text(strings.navMusterFor(appState.activeMusterFrequency)),
          ),
        ),
        const SizedBox(height: 8),
        if (recentIssues.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Text(strings.noFeedIssuesYet),
            ),
          )
        else
          ...recentIssues.map((issue) {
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
            return Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Card(
                margin: EdgeInsets.zero,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Row(
                    children: [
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
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        AppFormatters.formatInr(issue.totalCost),
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: scheme.primary,
                            ),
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
}

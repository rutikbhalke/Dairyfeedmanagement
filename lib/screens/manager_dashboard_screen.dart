import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/action_dialogs.dart';
import '../widgets/animated_ui.dart';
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

    final totalDue = (totals?.totalOpeningCarryForward ?? 0) +
        (totals?.totalFeedIssuedAmount ?? 0);
    final totalPaid = totals?.totalPaymentsReceived ?? 0;
    final collectedRatio =
        totalDue > 0 ? (totalPaid / totalDue).clamp(0.0, 1.0) : 0.0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (tenant != null && cycle != null)
          EntranceFadeSlide(
            delayMs: 0,
            offsetY: 14,
            child: AnimatedSheenSweep(
              borderRadius: BorderRadius.circular(20),
              child: Container(
                padding: const EdgeInsets.all(18),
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
                                child: const Icon(
                                  Icons.calendar_month_rounded,
                                  size: 16,
                                  color: Colors.white,
                                ),
                              ),
                              const SizedBox(width: 8),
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
                          text: strings.musterStatusLabel(cycle.status),
                          backgroundColor: Colors.white.withValues(alpha: 0.22),
                          foregroundColor: Colors.white,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      AppFormatters.formatMusterRange(cycle, appState.language),
                      style:
                          Theme.of(context).textTheme.headlineSmall?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                letterSpacing: -0.3,
                              ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${strings.musterCycleBadgeFor(appState.activeMusterFrequency)} • ${AppFormatters.formatCycleDaysBadge(cycle, appState.language)} • ${appState.language == AppLanguage.marathi ? tenant.marathiName : tenant.name}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Colors.white.withValues(alpha: 0.86),
                            fontWeight: FontWeight.w500,
                          ),
                    ),
                    if (!appState.isMilkBillDeductionOnly && totalDue > 0) ...[
                      const SizedBox(height: 14),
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
                  title: strings.totalFeedIssued,
                  value: AppFormatters.formatInr(
                    totals?.totalFeedIssuedAmount ?? 0,
                  ),
                  animatedCurrencyValue: totals?.totalFeedIssuedAmount ?? 0,
                  subtitle:
                      '${totals?.activeFarmerCount ?? 0} ${strings.membersCountLabel}',
                  icon: Icons.receipt_long_rounded,
                  accentColor: scheme.primary,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: EntranceFadeSlide(
                delayMs: 120,
                child: MetricCard(
                  title: strings.paymentsReceived,
                  value: AppFormatters.formatInr(
                    totals?.totalPaymentsReceived ?? 0,
                  ),
                  animatedCurrencyValue: totals?.totalPaymentsReceived ?? 0,
                  subtitle: strings.musterCycleBadgeFor(
                    appState.activeMusterFrequency,
                  ),
                  icon: Icons.payments_rounded,
                  accentColor: scheme.secondary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        EntranceFadeSlide(
          delayMs: 170,
          child: MetricCard(
            title: strings.netPendingCarryForward,
            value: AppFormatters.formatInr(
              totals?.totalNetPendingBalance ?? 0,
            ),
            animatedCurrencyValue: totals?.totalNetPendingBalance ?? 0,
            subtitle:
                '${strings.openingCarryForward}: ${AppFormatters.formatInr(totals?.totalOpeningCarryForward ?? 0)}',
            icon: Icons.account_balance_wallet_rounded,
            accentColor: scheme.tertiary,
          ),
        ),
        if (appState.tenantFeeds.isNotEmpty) ...[
          const SizedBox(height: 14),
          EntranceFadeSlide(
            delayMs: 210,
            child: _FeedStockBreakdownCard(
              feeds: appState.tenantFeeds,
              language: appState.language,
              onOpenFeedTab: onOpenFeedTab,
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
              onPressed: onOpenMusterTab,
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
                child: Text(strings.noFeedIssuesYet),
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

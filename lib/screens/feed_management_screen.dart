import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/action_dialogs.dart';
import '../widgets/animated_ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/feed_stock_history_dialog.dart';

class FeedManagementScreen extends StatefulWidget {
  const FeedManagementScreen({super.key});

  @override
  State<FeedManagementScreen> createState() => _FeedManagementScreenState();
}

class _FeedManagementScreenState extends State<FeedManagementScreen> {
  final _searchController = TextEditingController();
  String? _selectedCategoryId;
  String _query = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final categories = appState.tenantFeedCategories;
    final activeCategoryId = (_selectedCategoryId != null &&
            categories.any((c) => c.id == _selectedCategoryId))
        ? _selectedCategoryId
        : null;

    final allFeeds = appState.tenantFeeds;
    final lowStockCount = allFeeds.where((f) => f.isLowStock).length;
    final stockHistoryCount = appState.tenantRestockEntries.length;
    final isMr = appState.language == AppLanguage.marathi;
    final filteredFeeds = allFeeds.where((f) {
      if (activeCategoryId != null &&
          f.effectiveCategoryId != activeCategoryId) {
        return false;
      }
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return f.nameEn.toLowerCase().contains(q) ||
          f.nameMr.toLowerCase().contains(q) ||
          appState.feedCategoryLabelForItem(f).toLowerCase().contains(q);
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(title: strings.feedHishobTitle),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _FeedTopStatCard(
                        title: isMr ? 'साठा किंमत' : 'Stock Value',
                        value: AppFormatters.formatInr(
                          appState.totalStockValue,
                        ),
                        subtitle: isMr
                            ? '${allFeeds.length} प्रकार'
                            : '${allFeeds.length} items',
                        icon: Icons.inventory_2_rounded,
                        accentColor: scheme.primary,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _FeedTopStatCard(
                        key: const Key('low_stock_alerts_card'),
                        title: isMr ? 'कमी साठा' : 'Low Stock',
                        value: '$lowStockCount',
                        subtitle: lowStockCount == 0
                            ? (isMr ? 'पुरेसा' : 'Healthy')
                            : (isMr ? 'अलर्ट' : 'Alert'),
                        icon: lowStockCount == 0
                            ? Icons.notifications_active_outlined
                            : Icons.warning_amber_rounded,
                        accentColor: AppTheme.stockStatusColors(
                          scheme,
                          isLowStock: lowStockCount > 0,
                        ).barFill,
                        onTap: () => showManageStockAlertsDialog(context),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _FeedTopStatCard(
                        key: const Key('feed_all_stock_history_card'),
                        title: isMr ? 'इतिहास' : 'History',
                        value: '$stockHistoryCount',
                        subtitle: isMr ? 'नोंदी पहा' : 'Restocks',
                        icon: Icons.history_rounded,
                        accentColor: scheme.tertiary,
                        onTap: () => showAllFeedStockHistoryDialog(context),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: AnimatedPressScale(
                        child: FilledButton.icon(
                          onPressed: () => showIssueFeedDialog(context),
                          icon: const Icon(
                            Icons.add_shopping_cart_rounded,
                            size: 18,
                          ),
                          label: Text(
                            strings.issueFeedAction,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: AnimatedPressScale(
                        child: FilledButton.tonalIcon(
                          onPressed: () => showAddFeedTypeDialog(context),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: Text(
                            strings.addFeedTypeAction,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                if (allFeeds.length > 3) ...[
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('feed_search_field'),
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: strings.searchDropdownHint,
                      prefixIcon: const Icon(Icons.search_rounded, size: 20),
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _query = '');
                              },
                              icon: const Icon(Icons.clear_rounded, size: 18),
                            )
                          : null,
                      isDense: true,
                    ),
                    onChanged: (val) => setState(() => _query = val.trim()),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        strings.feedCategoriesTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: TextButton.icon(
                        key: const Key('manage_feed_types_btn'),
                        onPressed: () =>
                            showManageFeedCategoriesDialog(context),
                        icon: const Icon(Icons.tune_rounded, size: 16),
                        label: Text(
                          strings.manageFeedTypesBtn,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        style: TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                      label: Text(
                        strings.allFeedsFilter,
                        style: const TextStyle(fontSize: 12),
                      ),
                      selected: activeCategoryId == null,
                      onSelected: (_) =>
                          setState(() => _selectedCategoryId = null),
                    ),
                    ...categories.map((cat) {
                      final isSelected = activeCategoryId == cat.id;
                      return FilterChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                        label: Text(
                          appState.categoryDisplayName(cat),
                          style: const TextStyle(fontSize: 12),
                        ),
                        selected: isSelected,
                        onSelected: (_) => setState(() {
                          _selectedCategoryId = isSelected ? null : cat.id;
                        }),
                      );
                    }),
                  ],
                ),
                const SizedBox(height: 14),
                SectionHeader(title: strings.feedCatalogAndStock),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          sliver: SliverList.builder(
            itemCount: filteredFeeds.length,
            itemBuilder: (context, index) {
              final feed = filteredFeeds[index];
          final feedName = appState.language == AppLanguage.marathi
              ? feed.nameMr
              : feed.nameEn;
          final unitText = strings.feedUnitDisplay(feed.unit, feed.unitWeightKg);
          final progress = feed.stockFillRatio;
          final isLow = feed.isLowStock;
          final stockColors = AppTheme.stockStatusColors(
            scheme,
            isLowStock: isLow,
          );
          final alertChipLabel = feed.lowStockThreshold > 0
              ? '${strings.alertAtPrefix} ${AppFormatters.formatQty(feed.lowStockThreshold)}'
              : strings.setAlertChipLabel;
          final card = Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: AnimatedPressScale(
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
                                  feedName,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${appState.feedCategoryLabelForItem(feed)} • ${strings.ratePerUnit}: ${AppFormatters.formatInr(feed.activeUnitPrice)} / $unitText',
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
                            text: AppFormatters.formatInr(feed.stockValue),
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Flexible(
                            child: Text(
                              '${strings.remainingStock}: ${AppFormatters.formatQty(feed.stockQty)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelLarge
                                  ?.copyWith(
                                    color: stockColors.text,
                                    fontWeight: FontWeight.w700,
                                  ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          InkWell(
                            key: Key('feed_alert_btn_${feed.id}'),
                            borderRadius: BorderRadius.circular(50),
                            onTap: () => showSetStockAlertDialog(context, feed),
                            child: isLow
                                ? StatusPill(
                                    text: strings.lowStockBadge,
                                    backgroundColor:
                                        stockColors.badgeBackground,
                                    foregroundColor:
                                        stockColors.badgeForeground,
                                  )
                                : Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: stockColors.badgeBackground,
                                      borderRadius: BorderRadius.circular(50),
                                      border: Border.all(
                                        color: stockColors.badgeForeground
                                            .withValues(alpha: 0.2),
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.notifications_outlined,
                                          size: 13,
                                          color: stockColors.badgeForeground,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          alertChipLabel,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color:
                                                    stockColors.badgeForeground,
                                                fontWeight: FontWeight.w700,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      AnimatedProgressBar(
                        key: Key('feed_stock_bar_${feed.id}'),
                        progress: progress,
                        fillColor: stockColors.barFill,
                        trackColor: scheme.surfaceContainerHighest,
                        height: 7,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${strings.peakStockPrefix} ${AppFormatters.formatQty(feed.effectiveStockCapacity)}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                          if (isLow)
                            InkWell(
                              borderRadius: BorderRadius.circular(6),
                              onTap: () =>
                                  showSetStockAlertDialog(context, feed),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 1,
                                ),
                                child: Text(
                                  alertChipLabel,
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: stockColors.text,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    if (feed.effectiveStockLots.length > 1) ...[
                      const SizedBox(height: 10),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest
                              .withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              strings.fifoLotsLabel,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    fontWeight: FontWeight.bold,
                                    color: scheme.primary,
                                  ),
                            ),
                            const SizedBox(height: 4),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: feed.effectiveStockLots
                                  .asMap()
                                  .entries
                                  .map((entry) {
                                final idx = entry.key;
                                final lot = entry.value;
                                return Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: idx == 0
                                        ? scheme.primaryContainer
                                        : scheme.surface,
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: scheme.outlineVariant,
                                    ),
                                  ),
                                  child: Text(
                                    '${strings.qtyShortLabel}: ${AppFormatters.formatQty(lot.remainingQty)} ($unitText) @ ${AppFormatters.formatInr(lot.unitPrice)}',
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall
                                        ?.copyWith(
                                          fontWeight: idx == 0
                                              ? FontWeight.bold
                                              : FontWeight.w500,
                                          color: idx == 0
                                              ? scheme.onPrimaryContainer
                                              : scheme.onSurface,
                                        ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: OutlinedButton.icon(
                            key: Key('feed_restock_btn_${feed.id}'),
                            onPressed: () =>
                                showRestockFeedDialog(context, feed),
                            icon: const Icon(Icons.inventory_rounded, size: 16),
                            label: Text(
                              strings.restockAction,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: OutlinedButton.icon(
                            key: Key('feed_history_btn_${feed.id}'),
                            onPressed: () =>
                                showFeedStockHistoryDialog(context, feed),
                            icon: const Icon(Icons.history_rounded, size: 16),
                            label: Text(
                              appState.language == AppLanguage.marathi
                                  ? 'इतिहास'
                                  : 'History',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            ),
          );
          if (index < 8) {
            return EntranceFadeSlide(
              delayMs: index * 35,
              durationMs: 320,
              offsetY: 14,
              child: card,
            );
          }
          return card;
            },
          ),
        ),
      ],
    );
  }
}

class _FeedTopStatCard extends StatelessWidget {
  const _FeedTopStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.subtitle,
    required this.icon,
    required this.accentColor,
    this.onTap,
  });

  final String title;
  final String value;
  final String subtitle;
  final IconData icon;
  final Color accentColor;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(icon, size: 15, color: accentColor),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: accentColor,
              fontWeight: FontWeight.w600,
              fontSize: 10.5,
            ),
          ),
        ],
      ),
    );

    return AnimatedPressScale(
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: onTap != null ? InkWell(onTap: onTap, child: body) : body,
      ),
    );
  }
}

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../state/app_state.dart';
import '../widgets/action_dialogs.dart';
import '../widgets/common_widgets.dart';

class FeedManagementScreen extends StatefulWidget {
  const FeedManagementScreen({super.key});

  @override
  State<FeedManagementScreen> createState() => _FeedManagementScreenState();
}

class _FeedManagementScreenState extends State<FeedManagementScreen> {
  String? _selectedCategoryId;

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

    final filteredFeeds = activeCategoryId == null
        ? appState.tenantFeeds
        : appState.tenantFeeds
            .where((f) => f.effectiveCategoryId == activeCategoryId)
            .toList();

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
                    const SizedBox(width: 8),
                    Expanded(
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
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      strings.feedCategoriesTitle,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    TextButton.icon(
                      key: const Key('manage_feed_types_btn'),
                      onPressed: () => showManageFeedCategoriesDialog(context),
                      icon: const Icon(Icons.tune_rounded, size: 16),
                      label: Text(strings.manageFeedTypesBtn),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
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
          final capRef = math.max(
            math.max(feed.lowStockThreshold * 4, feed.stockQty),
            1.0,
          );
          final progress = (feed.stockQty / capRef).clamp(0.05, 1.0);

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
                                feedName,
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
                                    ?.copyWith(color: scheme.onSurfaceVariant),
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
                    Text(
                      '${strings.remainingStock}: ${AppFormatters.formatQty(feed.stockQty)}',
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                            color: scheme.primary,
                          ),
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      borderRadius: BorderRadius.circular(4),
                      color: scheme.primary,
                      backgroundColor: scheme.surfaceContainerHighest,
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
                          child: OutlinedButton.icon(
                            onPressed: () =>
                                showRestockFeedDialog(context, feed),
                            icon: const Icon(Icons.inventory_rounded, size: 16),
                            label: Text(strings.restockAction),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: () => showIssueFeedDialog(context),
                            child: Text(strings.issueFeedAction),
                          ),
                        ),
                      ],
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
    );
  }
}

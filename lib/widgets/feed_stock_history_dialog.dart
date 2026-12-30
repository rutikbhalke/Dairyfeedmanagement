import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'action_dialogs.dart';
import 'animated_ui.dart';

/// Displays complete restock & bag addition history plus active FIFO lots
/// for a single [FeedItem].
Future<void> showFeedStockHistoryDialog(
  BuildContext context,
  FeedItem feedItem,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _FeedStockHistoryDialog(feedItemId: feedItem.id),
  );
}

/// Displays combined stock addition & restock history across ALL feeds for the
/// active dairy, sorted newest-first with exact date & time.
Future<void> showAllFeedStockHistoryDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _AllFeedStockHistoryDialog(),
  );
}

class _AllFeedStockHistoryDialog extends StatefulWidget {
  const _AllFeedStockHistoryDialog();

  @override
  State<_AllFeedStockHistoryDialog> createState() =>
      _AllFeedStockHistoryDialogState();
}

class _AllFeedStockHistoryDialogState
    extends State<_AllFeedStockHistoryDialog> {
  final _searchController = TextEditingController();
  String _query = '';
  int _filterMode = 0; // 0 = All, 1 = Restocks only, 2 = Opening only
  bool _loadingMore = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadOlder(AppState appState) async {
    setState(() => _loadingMore = true);
    await appState.loadMoreRestockEntries();
    if (mounted) {
      setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final bagsWord = isMr ? 'बॅग' : 'Bags';
    final dateFmt = DateFormat('dd MMM yyyy • hh:mm a');

    final feedsById = {for (final f in appState.tenantFeeds) f.id: f};
    final allEntries = appState.tenantRestockEntries;
    final filtered = allEntries.where((entry) {
      final isOpening = entry.note.trim().toLowerCase() == 'opening stock';
      if (_filterMode == 1 && isOpening) return false;
      if (_filterMode == 2 && !isOpening) return false;
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final feed = feedsById[entry.feedItemId];
      final feedText =
          feed == null ? entry.feedItemId : '${feed.nameEn} ${feed.nameMr}';
      return feedText.toLowerCase().contains(q) ||
          entry.note.toLowerCase().contains(q);
    }).toList();

    final legacyLots = <({FeedItem feed, FeedStockLot lot})>[];
    if (allEntries.isEmpty) {
      for (final f in appState.tenantFeeds) {
        for (final lot in f.effectiveStockLots) {
          legacyLots.add((feed: f, lot: lot));
        }
      }
      legacyLots.sort((a, b) => b.lot.receivedDate.compareTo(a.lot.receivedDate));
    }

    final totalAdded = allEntries.isNotEmpty
        ? filtered.fold<double>(0.0, (s, e) => s + e.quantityAdded)
        : legacyLots.fold<double>(0.0, (s, e) => s + e.lot.initialQty);
    final totalValue = allEntries.isNotEmpty
        ? filtered.fold<double>(0.0, (s, e) {
            final feed = feedsById[e.feedItemId];
            final rate = e.unitPrice > 0 ? e.unitPrice : (feed?.unitPrice ?? 0);
            return s + (e.quantityAdded * rate);
          })
        : legacyLots.fold<double>(
            0.0,
            (s, e) => s + (e.lot.initialQty * e.lot.unitPrice),
          );
    final entryCount =
        allEntries.isNotEmpty ? filtered.length : legacyLots.length;
    final showLoadOlder = allEntries.length >= 50;

    return Dialog(
      key: const Key('all_feed_stock_history_dialog'),
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 480,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      color: scheme.onTertiaryContainer,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMr ? 'सर्व साठा इतिहास' : 'All Feed Stock History',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          isMr
                              ? 'केव्हा कोणता साठा जोडला (तारीख व वेळ)'
                              : 'All stock additions & restocks (date & time)',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryMiniCard(
                      label: isMr ? 'नोंदी' : 'Entries',
                      value: '$entryCount',
                      sub: isMr ? 'एकूण' : 'total',
                      color: scheme.primary,
                      bgColor: scheme.primaryContainer.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryMiniCard(
                      label: isMr ? 'एकूण जोडले' : 'Total Added',
                      value: '+${AppFormatters.formatQty(totalAdded)}',
                      sub: bagsWord,
                      color: scheme.secondary,
                      bgColor:
                          scheme.secondaryContainer.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryMiniCard(
                      label: isMr ? 'एकूण किंमत' : 'Total Value',
                      value: AppFormatters.formatInr(totalValue),
                      sub: isMr ? 'अंदाजित' : 'purchase',
                      color: scheme.tertiary,
                      bgColor: scheme.tertiaryContainer.withValues(alpha: 0.45),
                    ),
                  ),
                ],
              ),
            ),
            if (allEntries.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(isMr ? 'सर्व' : 'All'),
                      selected: _filterMode == 0,
                      onSelected: (_) => setState(() => _filterMode = 0),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(isMr ? 'रीस्टॉक' : 'Restocks'),
                      selected: _filterMode == 1,
                      onSelected: (_) => setState(() => _filterMode = 1),
                    ),
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(isMr ? 'सुरुवात' : 'Opening'),
                      selected: _filterMode == 2,
                      onSelected: (_) => setState(() => _filterMode = 2),
                    ),
                  ],
                ),
              ),
              if (allEntries.length > 5)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: strings.searchDropdownHint,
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
            ],
            const Divider(height: 1),
            Flexible(
              child: allEntries.isEmpty
                  ? (legacyLots.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isMr
                                ? 'अद्याप कोणतीही साठा नोंद उपलब्ध नाही.'
                                : 'No stock history recorded yet.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: legacyLots.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final pair = legacyLots[idx];
                            final f = pair.feed;
                            final lot = pair.lot;
                            final name = isMr ? f.nameMr : f.nameEn;
                            final unitText =
                                strings.feedUnitDisplay(f.unit, f.unitWeightKg);
                            return _HistoryRowCard(
                              title: name,
                              badgeText: isMr ? 'लॉट साठा' : 'Lot Stock',
                              qtyText:
                                  '+${AppFormatters.formatQty(lot.initialQty)} $unitText',
                              rateText: AppFormatters.formatInr(lot.unitPrice),
                              totalText: AppFormatters.formatInr(
                                lot.initialQty * lot.unitPrice,
                              ),
                              dateText: dateFmt.format(lot.receivedDate),
                              note: lot.note,
                              isOpening: true,
                            );
                          },
                        ))
                  : (filtered.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isMr
                                ? 'निवडलेल्या फिल्टरमध्ये नोंद नाही.'
                                : 'No matching stock entries found.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: filtered.length + (showLoadOlder ? 1 : 0),
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            if (idx >= filtered.length) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: _loadingMore
                                      ? null
                                      : () => _loadOlder(appState),
                                  icon: _loadingMore
                                      ? const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.expand_more_rounded,
                                          size: 18,
                                        ),
                                  label: Text(isMr ? 'जुने पहा' : 'Load older'),
                                ),
                              );
                            }
                            final entry = filtered[idx];
                            final feed = feedsById[entry.feedItemId];
                            final isOpening =
                                entry.note.trim().toLowerCase() ==
                                    'opening stock';
                            final feedName = feed == null
                                ? (isMr ? 'पशुखाद्य' : 'Feed')
                                : (isMr ? feed.nameMr : feed.nameEn);
                            final unitText = feed == null
                                ? bagsWord
                                : strings.feedUnitDisplay(
                                    feed.unit,
                                    feed.unitWeightKg,
                                  );
                            final rate = entry.unitPrice > 0
                                ? entry.unitPrice
                                : (feed?.unitPrice ?? 0);
                            return _HistoryRowCard(
                              title: feedName,
                              badgeText: isOpening
                                  ? (isMr ? 'सुरुवात' : 'Opening')
                                  : (isMr ? 'रीस्टॉक' : 'Restock'),
                              qtyText:
                                  '+${AppFormatters.formatQty(entry.quantityAdded)} $unitText',
                              rateText: rate > 0
                                  ? AppFormatters.formatInr(rate)
                                  : '-',
                              totalText: rate > 0
                                  ? AppFormatters.formatInr(
                                      entry.quantityAdded * rate,
                                    )
                                  : '-',
                              dateText: dateFmt.format(entry.restockDate),
                              note: isOpening ? '' : entry.note.trim(),
                              isOpening: isOpening,
                            );
                          },
                        )),
            ),
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text(isMr ? 'बंद करा' : 'Close'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FeedStockHistoryDialog extends StatefulWidget {
  const _FeedStockHistoryDialog({required this.feedItemId});

  final String feedItemId;

  @override
  State<_FeedStockHistoryDialog> createState() =>
      _FeedStockHistoryDialogState();
}

class _FeedStockHistoryDialogState extends State<_FeedStockHistoryDialog> {
  bool _showActiveLotsTab = false;
  bool _loadingMore = false;

  Future<void> _loadOlder(AppState appState) async {
    setState(() => _loadingMore = true);
    await appState.loadMoreRestockEntries();
    if (mounted) {
      setState(() => _loadingMore = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final feed = appState.tenantFeeds
        .where((f) => f.id == widget.feedItemId)
        .firstOrNull;

    if (feed == null) {
      return AlertDialog(
        content: Text(isMr ? 'पशुखाद्य आढळले नाही.' : 'Feed item not found.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(isMr ? 'बंद करा' : 'Close'),
          ),
        ],
      );
    }

    final feedName = isMr ? feed.nameMr : feed.nameEn;
    final unitText = strings.feedUnitDisplay(feed.unit, feed.unitWeightKg);
    final restocks = appState.restockEntriesForFeed(feed.id);
    final activeLots = feed.effectiveStockLots;
    final dateFmt = DateFormat('dd MMM yyyy • hh:mm a');

    final totalLoggedAdded = restocks.fold<double>(
      0.0,
      (sum, entry) => sum + entry.quantityAdded,
    );
    final displayTotalAdded =
        restocks.isNotEmpty ? totalLoggedAdded : feed.lotInitialTotal;
    final totalLoggedCount =
        restocks.isNotEmpty ? restocks.length : activeLots.length;
    final stockColors = AppTheme.stockStatusColors(
      scheme,
      isLowStock: feed.isLowStock,
    );

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 460,
          maxHeight: MediaQuery.sizeOf(context).height * 0.86,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scheme.primaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.history_rounded,
                      color: scheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMr
                              ? '$feedName — साठा इतिहास'
                              : '$feedName — Stock History',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${appState.feedCategoryLabelForItem(feed)} • $unitText • ${AppFormatters.formatInr(feed.activeUnitPrice)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            // Summary strip
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryMiniCard(
                      label: isMr ? 'उपलब्ध साठा' : 'Current Stock',
                      value: AppFormatters.formatQty(feed.stockQty),
                      sub: AppFormatters.formatInr(feed.stockValue),
                      color: stockColors.text,
                      bgColor: stockColors.badgeBackground.withValues(
                        alpha: 0.65,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryMiniCard(
                      label: isMr ? 'एकूण जोडले' : 'Total Added',
                      value: '+${AppFormatters.formatQty(displayTotalAdded)}',
                      sub: unitText,
                      color: scheme.primary,
                      bgColor: scheme.primaryContainer.withValues(alpha: 0.45),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _SummaryMiniCard(
                      label: isMr ? 'नोंदी' : 'Entries',
                      value: '$totalLoggedCount',
                      sub: isMr
                          ? (restocks.isNotEmpty ? 'रीस्टॉक' : 'लॉट')
                          : (restocks.isNotEmpty ? 'restocks' : 'lots'),
                      color: scheme.secondary,
                      bgColor: scheme.secondaryContainer.withValues(
                        alpha: 0.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // 2-tab pill switcher
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: SegmentedButton<bool>(
                key: const Key('feed_history_tab_switcher'),
                showSelectedIcon: false,
                segments: [
                  ButtonSegment(
                    value: false,
                    icon: const Icon(Icons.inventory_rounded, size: 16),
                    label: Text(
                      isMr ? 'रीस्टॉक नोंदी' : 'Restock Log',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  ButtonSegment(
                    value: true,
                    icon: const Icon(Icons.layers_rounded, size: 16),
                    label: Text(
                      isMr
                          ? 'सक्रिय लॉट (${activeLots.length})'
                          : 'Active Lots (${activeLots.length})',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
                selected: {_showActiveLotsTab},
                onSelectionChanged: (sel) =>
                    setState(() => _showActiveLotsTab = sel.first),
              ),
            ),
            const Divider(height: 1),

            // Body list
            Flexible(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: !_showActiveLotsTab
                    ? _buildRestockList(
                        context,
                        appState: appState,
                        feed: feed,
                        restocks: restocks,
                        activeLots: activeLots,
                        unitText: unitText,
                        dateFmt: dateFmt,
                        isMr: isMr,
                      )
                    : _buildActiveLotsList(
                        context,
                        activeLots: activeLots,
                        unitText: unitText,
                        dateFmt: dateFmt,
                        isMr: isMr,
                      ),
              ),
            ),

            // Footer
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: Text(isMr ? 'बंद करा' : 'Close'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      key: const Key('feed_history_restock_btn'),
                      onPressed: () {
                        final rootCtx = Navigator.of(context).context;
                        Navigator.of(context).pop();
                        showRestockFeedDialog(rootCtx, feed);
                      },
                      icon: const Icon(Icons.add_box_rounded, size: 16),
                      label: Text(
                        strings.restockAction,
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
    );
  }

  Widget _buildRestockList(
    BuildContext context, {
    required AppState appState,
    required FeedItem feed,
    required List<StockRestockEntry> restocks,
    required List<FeedStockLot> activeLots,
    required String unitText,
    required DateFormat dateFmt,
    required bool isMr,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (restocks.isEmpty && activeLots.isEmpty) {
      return Padding(
        key: const ValueKey('empty_restocks'),
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.history_toggle_off_rounded,
                size: 40, color: scheme.outline),
            const SizedBox(height: 8),
            Text(
              isMr
                  ? 'अद्याप कोणतीही रीस्टॉक नोंद नाही.'
                  : 'No restock entries recorded yet.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }

    // Legacy fallback when feed was seeded/created before opening stock logs existed.
    if (restocks.isEmpty) {
      return ListView(
        key: const ValueKey('legacy_restocks'),
        shrinkWrap: true,
        padding: const EdgeInsets.all(12),
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded,
                    size: 16, color: scheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isMr
                        ? 'सक्रिय लॉट साठा दर्शवत आहे (स्वतंत्र रीस्टॉक नोंद उपलब्ध नाही).'
                        : 'Showing active lot stock (no separate restock log recorded yet).',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...activeLots.map((lot) {
            final lineTotal = lot.initialQty * lot.unitPrice;
            return _HistoryRowCard(
              title: isMr ? 'सुरुवातीचा / लॉट साठा' : 'Opening / Lot Stock',
              badgeText: isMr ? 'लॉट साठा' : 'Lot Stock',
              qtyText: '+${AppFormatters.formatQty(lot.initialQty)} $unitText',
              rateText: AppFormatters.formatInr(lot.unitPrice),
              totalText: AppFormatters.formatInr(lineTotal),
              dateText: dateFmt.format(lot.receivedDate),
              note: lot.note,
              isOpening: true,
            );
          }),
        ],
      );
    }

    final showLoadOlder = restocks.length >= 50;
    return ListView.separated(
      key: const ValueKey('recorded_restocks'),
      shrinkWrap: true,
      padding: const EdgeInsets.all(12),
      itemCount: restocks.length + (showLoadOlder ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        if (idx >= restocks.length) {
          return Center(
            child: TextButton.icon(
              onPressed: _loadingMore ? null : () => _loadOlder(appState),
              icon: _loadingMore
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.expand_more_rounded, size: 18),
              label: Text(isMr ? 'जुने पहा' : 'Load older'),
            ),
          );
        }
        final entry = restocks[idx];
        final isOpening = entry.note.trim().toLowerCase() == 'opening stock';
        final rate = entry.unitPrice > 0 ? entry.unitPrice : feed.unitPrice;
        final totalValue = entry.quantityAdded * rate;
        final cleanNote = isOpening ? '' : entry.note.trim();

        return _HistoryRowCard(
          title: isOpening
              ? (isMr ? 'सुरुवातीचा साठा' : 'Opening Stock')
              : (isMr ? 'साठा जोडला (रीस्टॉक)' : 'Stock Restocked'),
          badgeText: isOpening
              ? (isMr ? 'सुरुवात' : 'Opening')
              : (isMr ? 'रीस्टॉक' : 'Restock'),
          qtyText: '+${AppFormatters.formatQty(entry.quantityAdded)} $unitText',
          rateText: entry.unitPrice > 0
              ? AppFormatters.formatInr(entry.unitPrice)
              : '-',
          totalText: entry.unitPrice > 0
              ? AppFormatters.formatInr(totalValue)
              : '-',
          dateText: dateFmt.format(entry.restockDate),
          note: cleanNote,
          isOpening: isOpening,
        );
      },
    );
  }

  Widget _buildActiveLotsList(
    BuildContext context, {
    required List<FeedStockLot> activeLots,
    required String unitText,
    required DateFormat dateFmt,
    required bool isMr,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    if (activeLots.isEmpty) {
      return Padding(
        key: const ValueKey('empty_lots'),
        padding: const EdgeInsets.all(24),
        child: Text(
          isMr
              ? 'सध्या कोणताही सक्रिय साठा लॉट उपलब्ध नाही.'
              : 'No active stock lots available.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: scheme.onSurfaceVariant,
          ),
        ),
      );
    }

    return ListView.separated(
      key: const ValueKey('active_lots_list'),
      shrinkWrap: true,
      padding: const EdgeInsets.all(12),
      itemCount: activeLots.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, idx) {
        final lot = activeLots[idx];
        final isActiveRate = idx == 0;
        final soldQty = (lot.initialQty - lot.remainingQty)
            .clamp(0.0, lot.initialQty);
        final ratio = lot.initialQty > 0
            ? (lot.remainingQty / lot.initialQty).clamp(0.0, 1.0)
            : 0.0;
        final remVal = lot.remainingQty * lot.unitPrice;

        return Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: isActiveRate
                ? scheme.primaryContainer.withValues(alpha: 0.25)
                : scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isActiveRate
                  ? scheme.primary.withValues(alpha: 0.45)
                  : scheme.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '${isMr ? 'लॉट' : 'Lot'} ${idx + 1} • ${AppFormatters.formatInr(lot.unitPrice)}',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  if (isActiveRate)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        isMr ? 'सध्याचा दर (FIFO)' : 'Active Rate (FIFO)',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onPrimary,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                dateFmt.format(lot.receivedDate),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 12,
                runSpacing: 4,
                children: [
                  Text(
                    '${isMr ? 'शिल्लक' : 'Left'}: ${AppFormatters.formatQty(lot.remainingQty)} / ${AppFormatters.formatQty(lot.initialQty)} $unitText',
                    style: theme.textTheme.labelMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${isMr ? 'विक्री' : 'Sold'}: ${AppFormatters.formatQty(soldQty)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    '${isMr ? 'किंमत' : 'Value'}: ${AppFormatters.formatInr(remVal)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              AnimatedProgressBar(
                progress: ratio,
                fillColor: scheme.primary,
                trackColor: scheme.surfaceContainerHighest,
                height: 5,
              ),
              if (lot.note.trim().isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  lot.note.trim(),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SummaryMiniCard extends StatelessWidget {
  const _SummaryMiniCard({
    required this.label,
    required this.value,
    required this.sub,
    required this.color,
    required this.bgColor,
  });

  final String label;
  final String value;
  final String sub;
  final Color color;
  final Color bgColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 10.5,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            sub,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _HistoryRowCard extends StatelessWidget {
  const _HistoryRowCard({
    required this.title,
    required this.badgeText,
    required this.qtyText,
    required this.rateText,
    required this.totalText,
    required this.dateText,
    required this.note,
    required this.isOpening,
  });

  final String title;
  final String badgeText;
  final String qtyText;
  final String rateText;
  final String totalText;
  final String dateText;
  final String note;
  final bool isOpening;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badgeBg =
        isOpening ? scheme.tertiaryContainer : scheme.primaryContainer;
    final badgeFg =
        isOpening ? scheme.onTertiaryContainer : scheme.onPrimaryContainer;

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              isOpening
                  ? Icons.inventory_2_rounded
                  : Icons.add_box_rounded,
              size: 18,
              color: badgeFg,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badgeText,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: badgeFg,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  dateText,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 10,
                  runSpacing: 2,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      qtyText,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.primary,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (rateText != '-')
                      Text(
                        '@ $rateText',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    if (totalText != '-')
                      Text(
                        '= $totalText',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.secondary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                  ],
                ),
                if (note.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    note,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

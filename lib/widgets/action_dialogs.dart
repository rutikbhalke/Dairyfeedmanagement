import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../state/app_state.dart';
import 'common_widgets.dart';

Future<void> showIssueFeedDialog(
  BuildContext context, {
  String? preselectedFeedId,
  String? preselectedFarmerId,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _IssueFeedDialog(
      preselectedFeedId: preselectedFeedId,
      preselectedFarmerId: preselectedFarmerId,
    ),
  );
}

class _IssueFeedDialog extends StatefulWidget {
  const _IssueFeedDialog({
    this.preselectedFeedId,
    this.preselectedFarmerId,
  });

  final String? preselectedFeedId;
  final String? preselectedFarmerId;

  @override
  State<_IssueFeedDialog> createState() => _IssueFeedDialogState();
}

class _IssueFeedDialogState extends State<_IssueFeedDialog> {
  String? _farmerId;
  String? _feedId;
  final _qtyController = TextEditingController();
  bool _deferToNextMuster = false;
  bool _submitted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _farmerId = widget.preselectedFarmerId;
    _feedId = widget.preselectedFeedId;
  }

  @override
  void dispose() {
    _qtyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final farmers = appState.tenantFarmers;
    final feeds = appState.tenantFeeds;
    final selectedFeed = feeds.where((f) => f.id == _feedId).firstOrNull;
    final qty = double.tryParse(_qtyController.text.trim()) ?? 0;
    final fifoPreview = selectedFeed?.previewFifoIssue(qty);
    final estimated = fifoPreview?.totalCost ?? 0;

    return AlertDialog(
      title: Text(strings.issueFeedAction),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchableDropdownField<String>(
              key: const Key('issue_farmer_dropdown'),
              value: _farmerId,
              labelText: strings.selectFarmer,
              prefixIcon: const Icon(Icons.person_search_rounded),
              searchHintText: strings.searchMemberOrIdHint,
              noResultsText: strings.noSearchResultsText,
              errorText: _submitted && _farmerId == null
                  ? strings.invalidInputError
                  : null,
              items: farmers.map((f) {
                final label = appState.language == AppLanguage.marathi
                    ? f.marathiName
                    : f.name;
                return SearchableDropdownItem(
                  value: f.id,
                  label: '$label (${f.cattleGroupCode})',
                  subtitle: f.phone,
                  searchText:
                      '${f.cattleGroupCode} ${f.name} ${f.marathiName} ${f.phone}',
                );
              }).toList(),
              onChanged: (val) => setState(() {
                _farmerId = val;
                _error = null;
              }),
            ),
            const SizedBox(height: 12),
            SearchableDropdownField<String>(
              key: const Key('issue_feed_dropdown'),
              value: _feedId,
              labelText: strings.selectFeedItem,
              prefixIcon: const Icon(Icons.inventory_2_outlined),
              searchHintText: strings.searchDropdownHint,
              noResultsText: strings.noSearchResultsText,
              errorText: _submitted && _feedId == null
                  ? strings.invalidInputError
                  : null,
              items: feeds.map((feed) {
                final label = appState.language == AppLanguage.marathi
                    ? feed.nameMr
                    : feed.nameEn;
                return SearchableDropdownItem(
                  value: feed.id,
                  label:
                      '$label • ${AppFormatters.formatInr(feed.activeUnitPrice)}',
                  subtitle:
                      '${strings.qtyShortLabel}: ${AppFormatters.formatQty(feed.stockQty)} (${strings.feedUnitDisplay(feed.unit, feed.unitWeightKg)})',
                  searchText:
                      '${feed.nameEn} ${feed.nameMr} ${appState.feedCategoryLabelForItem(feed)}',
                );
              }).toList(),
              onChanged: (val) => setState(() {
                _feedId = val;
                _error = null;
              }),
            ),
            if (selectedFeed != null) ...[
              const SizedBox(height: 8),
              Text(
                '${strings.availableStockPrefix} ${strings.qtyShortLabel}: ${AppFormatters.formatQty(selectedFeed.stockQty)} (${strings.feedUnitDisplay(selectedFeed.unit, selectedFeed.unitWeightKg)}) • ${AppFormatters.formatInr(selectedFeed.activeUnitPrice)}/${strings.feedUnitDisplay(selectedFeed.unit, selectedFeed.unitWeightKg)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.primary,
                    ),
              ),
              if (selectedFeed.effectiveStockLots.length > 1) ...[
                const SizedBox(height: 4),
                Text(
                  selectedFeed.effectiveStockLots
                      .map(
                        (l) =>
                            '${AppFormatters.formatQty(l.remainingQty)} @ ${AppFormatters.formatInr(l.unitPrice)}',
                      )
                      .join(' → '),
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ],
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _qtyController,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.quantityLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && qty <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Theme.of(context)
                    .colorScheme
                    .primaryContainer
                    .withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(strings.estimatedTotal),
                      Text(
                        AppFormatters.formatInr(estimated),
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  if (selectedFeed != null &&
                      fifoPreview != null &&
                      fifoPreview.charges.length > 1) ...[
                    const SizedBox(height: 4),
                    Text(
                      fifoPreview.charges
                          .map(
                            (c) =>
                                '${strings.qtyShortLabel}: ${AppFormatters.formatQty(c.quantity)} (${strings.feedUnitDisplay(selectedFeed.unit, selectedFeed.unitWeightKg)}) × ${AppFormatters.formatInr(c.unitPrice)}',
                          )
                          .join(' + '),
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: Theme.of(context)
                                .colorScheme
                                .onPrimaryContainer,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              key: const Key('issue_feed_defer_checkbox'),
              value: _deferToNextMuster,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                strings.deferToNextMusterLabel,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              onChanged: (val) =>
                  setState(() => _deferToNextMuster = val ?? false),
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
          onPressed: () async {
            if (_farmerId == null || _feedId == null || qty <= 0) {
              setState(() {
                _submitted = true;
                _error = strings.invalidInputError;
              });
              return;
            }
            final farmer = appState.tenantFarmers
                .where((f) => f.id == _farmerId)
                .firstOrNull;
            final summary =
                '${farmer != null ? '${farmer.cattleGroupCode} • ${farmer.name}' : _farmerId}\n'
                '${selectedFeed?.nameEn ?? ''}: ${AppFormatters.formatQty(qty)} = ${AppFormatters.formatInr(estimated)}';
            final confirmed = await _confirmDualStepAction(
              context,
              appState: appState,
              actionLabel: strings.issueFeedAction,
              summaryText: summary,
              step1Key: const Key('issue_step1_continue'),
              step2CheckboxKey: const Key('issue_step2_checkbox'),
              step2ConfirmKey: const Key('issue_step2_confirm'),
            );
            if (!confirmed || !context.mounted) return;

            final error = appState.issueFeed(
              farmerId: _farmerId!,
              feedItemId: _feedId!,
              quantity: qty,
              deferToNextMuster: _deferToNextMuster,
            );
            if (error == null) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.entrySavedSuccess)),
              );
            } else {
              setState(() => _error = error);
            }
          },
          child: Text(strings.saveEntry),
        ),
      ],
    );
  }
}

Future<void> showRecordPaymentDialog(
  BuildContext context, {
  String? preselectedFarmerId,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _RecordPaymentDialog(
      preselectedFarmerId: preselectedFarmerId,
    ),
  );
}

class _RecordPaymentDialog extends StatefulWidget {
  const _RecordPaymentDialog({this.preselectedFarmerId});

  final String? preselectedFarmerId;

  @override
  State<_RecordPaymentDialog> createState() => _RecordPaymentDialogState();
}

class _RecordPaymentDialogState extends State<_RecordPaymentDialog> {
  String? _farmerId;
  PaymentMode _mode = PaymentMode.upi;
  final _amountController = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    final allowed = appState.allowedPaymentModes;
    if (!allowed.contains(_mode)) {
      _mode = allowed.first;
    }
    final summaries = appState.farmerMusterSummaries;
    final initial = widget.preselectedFarmerId != null
        ? summaries
            .where((s) => s.farmer.id == widget.preselectedFarmerId)
            .firstOrNull
        : summaries.where((s) => s.netPendingBalance > 0).firstOrNull ??
            summaries.firstOrNull;
    _farmerId = initial?.farmer.id;
    if (initial != null && initial.netPendingBalance > 0) {
      _amountController.text = initial.netPendingBalance.round().toString();
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final summaries = appState.farmerMusterSummaries;
    final selectedSummary =
        summaries.where((s) => s.farmer.id == _farmerId).firstOrNull;

    return AlertDialog(
      title: Text(strings.recordPaymentAction),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SearchableDropdownField<String>(
              value: _farmerId,
              labelText: strings.selectFarmer,
              prefixIcon: const Icon(Icons.person_search_rounded),
              searchHintText: strings.searchMemberOrIdHint,
              noResultsText: strings.noSearchResultsText,
              items: summaries.map((s) {
                final label = appState.language == AppLanguage.marathi
                    ? s.farmer.marathiName
                    : s.farmer.name;
                return SearchableDropdownItem(
                  value: s.farmer.id,
                  label:
                      '$label • ${AppFormatters.formatInr(s.netPendingBalance)}',
                  subtitle: '${s.farmer.cattleGroupCode} • ${s.farmer.phone}',
                  searchText:
                      '${s.farmer.cattleGroupCode} ${s.farmer.name} ${s.farmer.marathiName} ${s.farmer.phone}',
                );
              }).toList(),
              onChanged: (val) {
                final matched =
                    summaries.where((s) => s.farmer.id == val).firstOrNull;
                setState(() {
                  _farmerId = val;
                  if (matched != null && matched.netPendingBalance > 0) {
                    _amountController.text =
                        matched.netPendingBalance.round().toString();
                  }
                });
              },
            ),
            if (selectedSummary != null) ...[
              const SizedBox(height: 8),
              Text(
                '${strings.netPendingCarryForward}: ${AppFormatters.formatInr(selectedSummary.netPendingBalance)}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.secondary,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
            const SizedBox(height: 12),
            TextField(
              controller: _amountController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.amountLabel,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
            Text(
              strings.paymentModeLabel,
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: appState.allowedPaymentModes.map((mode) {
                return ChoiceChip(
                  label: Text(strings.paymentModeLabelOf(mode)),
                  selected: _mode == mode,
                  onSelected: (_) => setState(() => _mode = mode),
                );
              }).toList(),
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
          onPressed: () {
            final amt = double.tryParse(_amountController.text.trim()) ?? 0;
            if (_farmerId == null || amt <= 0) {
              setState(() => _error = strings.invalidInputError);
              return;
            }
            final ok = appState.recordPayment(
              farmerId: _farmerId!,
              amount: amt,
              mode: _mode,
            );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.entrySavedSuccess)),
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

Future<void> showRestockFeedDialog(BuildContext context, FeedItem feedItem) {
  return showDialog<void>(
    context: context,
    builder: (_) => _RestockFeedDialog(feedItem: feedItem),
  );
}

class _RestockFeedDialog extends StatefulWidget {
  const _RestockFeedDialog({required this.feedItem});

  final FeedItem feedItem;

  @override
  State<_RestockFeedDialog> createState() => _RestockFeedDialogState();
}

class _RestockFeedDialogState extends State<_RestockFeedDialog> {
  final _qtyController = TextEditingController();
  final _rateController = TextEditingController();
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _qtyController.dispose();
    _rateController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final feedName = appState.language == AppLanguage.marathi
        ? widget.feedItem.nameMr
        : widget.feedItem.nameEn;

    return AlertDialog(
      title: Text('${strings.restockAction}: $feedName'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${strings.remainingStock}: ${AppFormatters.formatQty(widget.feedItem.stockQty)}',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _qtyController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText:
                    '${strings.addStockQtyLabel} (${strings.feedUnitDisplay(widget.feedItem.unit, widget.feedItem.unitWeightKg)})',
                border: const OutlineInputBorder(),
                errorText: _submitted &&
                        (double.tryParse(_qtyController.text.trim()) ?? 0) <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _rateController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: strings.newRateOptionalLabel,
                hintText:
                    AppFormatters.formatInr(widget.feedItem.activeUnitPrice),
                border: const OutlineInputBorder(),
              ),
            ),
            if (widget.feedItem.stockQty > 0) ...[
              const SizedBox(height: 8),
              Text(
                strings.oldRateActiveNote,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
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
          onPressed: () async {
            final qty = double.tryParse(_qtyController.text.trim()) ?? 0;
            final rate = double.tryParse(_rateController.text.trim());
            if (qty <= 0) {
              setState(() {
                _submitted = true;
                _error = strings.invalidInputError;
              });
              return;
            }
            final summary =
                '${widget.feedItem.nameEn}\n+${AppFormatters.formatQty(qty)} (${strings.feedUnitDisplay(widget.feedItem.unit, widget.feedItem.unitWeightKg)})'
                '${rate != null ? ' @ ${AppFormatters.formatInr(rate)}' : ''}';
            final confirmed = await _confirmDualStepAction(
              context,
              appState: appState,
              actionLabel: strings.restockAction,
              summaryText: summary,
              step1Key: const Key('restock_step1_continue'),
              step2CheckboxKey: const Key('restock_step2_checkbox'),
              step2ConfirmKey: const Key('restock_step2_confirm'),
            );
            if (!confirmed || !context.mounted) return;

            final ok = appState.restockFeed(
              feedItemId: widget.feedItem.id,
              quantityToAdd: qty,
              newUnitPrice: rate,
            );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.entrySavedSuccess)),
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

Future<void> showAddFeedTypeDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _AddFeedTypeDialog(),
  );
}

class _AddFeedTypeDialog extends StatefulWidget {
  const _AddFeedTypeDialog();

  @override
  State<_AddFeedTypeDialog> createState() => _AddFeedTypeDialogState();
}

class _AddFeedTypeDialogState extends State<_AddFeedTypeDialog> {
  String? _categoryId;
  final _nameController = TextEditingController();
  final _kgController = TextEditingController();
  final _stockController = TextEditingController();
  final _rateController = TextEditingController();
  final _thresholdController = TextEditingController(text: '10');
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _kgController.dispose();
    _stockController.dispose();
    _rateController.dispose();
    _thresholdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final categories = appState.tenantFeedCategories;
    final effectiveCategoryId = (_categoryId != null &&
            categories.any((c) => c.id == _categoryId))
        ? _categoryId
        : null;
    final selectedCategory = categories
        .where((c) => c.id == effectiveCategoryId)
        .firstOrNull;
    final kgVal = double.tryParse(_kgController.text.trim()) ?? 0;
    final qtyVal = double.tryParse(_stockController.text.trim()) ?? 0;
    final rateVal = double.tryParse(_rateController.text.trim()) ?? 0;

    return AlertDialog(
      title: Text(strings.addFeedTypeAction),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.feedNameLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && _nameController.text.trim().isEmpty
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            if (categories.isNotEmpty)
              SearchableDropdownField<String>(
                key: const Key('add_feed_category_dropdown'),
                value: effectiveCategoryId,
                labelText: strings.feedCategoryLabel,
                prefixIcon: const Icon(Icons.category_outlined),
                searchHintText: strings.searchDropdownHint,
                noResultsText: strings.noSearchResultsText,
                errorText: _submitted && effectiveCategoryId == null
                    ? strings.invalidInputError
                    : null,
                items: categories
                    .map(
                      (c) => SearchableDropdownItem(
                        value: c.id,
                        label: appState.categoryDisplayName(c),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value != null) {
                    setState(() {
                      _categoryId = value;
                      _error = null;
                    });
                  }
                },
              ),
            const SizedBox(height: 10),
            TextField(
              controller: _kgController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.kgPerUnitLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && kgVal <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _stockController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: strings.stockQtyUnitsLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted &&
                        (double.tryParse(_stockController.text.trim()) ?? -1) <
                            0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _rateController,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: strings.ratePerSingleGonLabel,
                border: const OutlineInputBorder(),
                errorText: _submitted && rateVal <= 0
                    ? strings.invalidInputError
                    : null,
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            if (qtyVal > 0 && kgVal > 0 && rateVal > 0) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Theme.of(context)
                      .colorScheme
                      .primaryContainer
                      .withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${AppFormatters.formatQty(qtyVal)} × ${AppFormatters.formatQty(kgVal)} kg (${AppFormatters.formatQty(qtyVal * kgVal)} kg) • ${AppFormatters.formatInr(qtyVal * rateVal)}',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.onPrimaryContainer,
                      ),
                ),
              ),
            ],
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
          onPressed: () {
            final kg = double.tryParse(_kgController.text.trim()) ?? 0;
            final rate = double.tryParse(_rateController.text.trim()) ?? 0;
            final stock = double.tryParse(_stockController.text.trim()) ?? -1;
            const threshold = 0.0;
            final feedName = _nameController.text.trim();
            if (feedName.isEmpty ||
                (categories.isNotEmpty && selectedCategory == null) ||
                kg <= 0 ||
                rate <= 0 ||
                stock < 0) {
              setState(() {
                _submitted = true;
                _error = strings.invalidInputError;
              });
              return;
            }
            final ok = appState.addFeedItem(
              type: selectedCategory?.legacyType ?? FeedType.pellets,
              categoryId: selectedCategory?.id,
              categoryName: selectedCategory != null
                  ? appState.categoryDisplayName(selectedCategory)
                  : '',
              nameEn: feedName,
              nameMr: feedName,
              unit: FeedUnit.bag50Kg,
              unitWeightKg: kg,
              unitPrice: rate,
              initialStock: stock,
              lowStockThreshold: threshold,
            );
            if (ok) {
              Navigator.of(context).pop();
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text(strings.entrySavedSuccess)),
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

Future<void> showAddFarmerDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _AddEditFarmerDialog(),
  );
}

Future<void> showEditFarmerDialog(
  BuildContext context,
  FarmerAccount farmer,
) {
  return showDialog<void>(
    context: context,
    builder: (_) => _AddEditFarmerDialog(farmer: farmer),
  );
}

String _stripMemberPrefix(String raw) {
  var cleaned = raw.trim();
  while (true) {
    final upper = cleaned.toUpperCase();
    if (upper.startsWith('MEM-')) {
      cleaned = cleaned.substring(4).trim();
    } else if (upper.startsWith('M-')) {
      cleaned = cleaned.substring(2).trim();
    } else {
      break;
    }
  }
  return cleaned;
}

String _formatMemberCode(String rawInput) {
  final cleaned = _stripMemberPrefix(rawInput);
  if (cleaned.isEmpty) return '';
  return 'M-$cleaned';
}

class _AddEditFarmerDialog extends StatefulWidget {
  const _AddEditFarmerDialog({this.farmer});

  final FarmerAccount? farmer;

  @override
  State<_AddEditFarmerDialog> createState() => _AddEditFarmerDialogState();
}

class _AddEditFarmerDialogState extends State<_AddEditFarmerDialog> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();
  final _phoneController = TextEditingController();
  String? _error;

  bool get _isEditing => widget.farmer != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.farmer;
    if (existing != null) {
      final lang = context.read<AppState>().language;
      _nameController.text =
          (lang == AppLanguage.marathi &&
                  existing.marathiName.trim().isNotEmpty)
              ? existing.marathiName
              : existing.name;
      _phoneController.text = existing.phone;
      _codeController.text = _stripMemberPrefix(existing.cattleGroupCode);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final candidateCode = _formatMemberCode(_codeController.text);
    final duplicateMember = appState.findMemberByCode(
      candidateCode,
      excludeFarmerId: widget.farmer?.id,
    );
    final dupName = duplicateMember == null
        ? ''
        : (appState.language == AppLanguage.marathi
            ? duplicateMember.marathiName
            : duplicateMember.name);
    final duplicateErrorText = duplicateMember != null
        ? strings.duplicateMemberIdError(candidateCode, dupName)
        : null;

    return AlertDialog(
      title: Text(
        _isEditing ? strings.editMemberAction : strings.addMemberAction,
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              key: const Key('member_id_input'),
              controller: _codeController,
              decoration: InputDecoration(
                labelText: strings.memberIdLabel,
                floatingLabelBehavior: FloatingLabelBehavior.always,
                prefixText: 'M-',
                prefixStyle: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                prefixIcon: const Icon(Icons.badge_outlined),
                errorText: duplicateErrorText,
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _nameController,
              decoration: InputDecoration(
                labelText: strings.memberNameLabel,
                prefixIcon: const Icon(Icons.person_outline_rounded),
                border: const OutlineInputBorder(),
              ),
              onChanged: (_) => setState(() => _error = null),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                labelText: strings.whatsappNoLabel,
                prefixIcon: const Icon(Icons.phone_outlined),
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
          onPressed: duplicateMember != null
              ? null
              : () {
                  final memberName = _nameController.text.trim();
                  if (memberName.isEmpty ||
                      candidateCode.isEmpty ||
                      _phoneController.text.trim().isEmpty) {
                    setState(() => _error = strings.invalidInputError);
                    return;
                  }
                  final existingMatch = appState.findMemberByCode(
                    candidateCode,
                    excludeFarmerId: widget.farmer?.id,
                  );
                  if (existingMatch != null) {
                    setState(() => _error = duplicateErrorText);
                    return;
                  }
                  final ok = _isEditing
                      ? appState.updateFarmer(
                          farmerId: widget.farmer!.id,
                          name: memberName,
                          marathiName: memberName,
                          cattleGroupCode: candidateCode,
                          phone: _phoneController.text,
                        )
                      : appState.addFarmer(
                          name: memberName,
                          marathiName: memberName,
                          cattleGroupCode: candidateCode,
                          phone: _phoneController.text,
                        );
                  if (ok) {
                    Navigator.of(context).pop();
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          _isEditing
                              ? strings.memberUpdatedToast
                              : strings.entrySavedSuccess,
                        ),
                      ),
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

Future<void> showManageFeedCategoriesDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _ManageFeedCategoriesDialog(),
  );
}

class _ManageFeedCategoriesDialog extends StatefulWidget {
  const _ManageFeedCategoriesDialog();

  @override
  State<_ManageFeedCategoriesDialog> createState() =>
      _ManageFeedCategoriesDialogState();
}

class _ManageFeedCategoriesDialogState
    extends State<_ManageFeedCategoriesDialog> {
  final _addController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _addController.dispose();
    super.dispose();
  }

  Future<void> _renameCategory(
    BuildContext context,
    FeedCategory category,
  ) async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final editCtrl = TextEditingController(
      text: appState.categoryDisplayName(category),
    );
    String? dialogError;
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: Text(strings.editFeedCategoryTitle),
              content: TextField(
                key: const Key('edit_feed_type_input'),
                controller: editCtrl,
                autofocus: true,
                decoration: InputDecoration(
                  labelText: strings.feedCategoryNameLabel,
                  errorText: dialogError,
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) {
                  if (dialogError != null) {
                    setDialogState(() => dialogError = null);
                  }
                },
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: Text(strings.cancel),
                ),
                FilledButton(
                  key: const Key('save_edit_feed_type_btn'),
                  onPressed: () {
                    final newName = editCtrl.text.trim();
                    if (newName.isEmpty) {
                      setDialogState(
                        () => dialogError = strings.invalidInputError,
                      );
                      return;
                    }
                    final ok = appState.updateFeedCategory(category.id, newName);
                    if (!ok) {
                      setDialogState(
                        () => dialogError = strings.duplicateCategoryError,
                      );
                      return;
                    }
                    Navigator.of(dialogCtx).pop();
                    ScaffoldMessenger.of(context)
                      ..hideCurrentSnackBar()
                      ..showSnackBar(
                        SnackBar(content: Text(strings.feedCategoryUpdatedToast)),
                      );
                  },
                  child: Text(strings.saveEntry),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _deleteCategory(
    BuildContext context,
    FeedCategory category,
  ) async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: Text(strings.deleteFeedCategoryTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                appState.categoryDisplayName(category),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(strings.deleteFeedCategoryMessage),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(false),
              child: Text(strings.cancel),
            ),
            FilledButton(
              key: const Key('confirm_delete_feed_type_btn'),
              style: FilledButton.styleFrom(
                backgroundColor: scheme.error,
                foregroundColor: scheme.onError,
              ),
              onPressed: () => Navigator.of(dialogCtx).pop(true),
              child: Text(strings.confirm),
            ),
          ],
        );
      },
    );
    if (confirmed == true && context.mounted) {
      appState.deleteFeedCategory(category.id);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.feedCategoryDeletedToast)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final categories = appState.tenantFeedCategories;

    return AlertDialog(
      title: Text(strings.manageFeedTypesTitle),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('new_feed_type_input'),
                    controller: _addController,
                    decoration: InputDecoration(
                      labelText: strings.feedCategoryNameLabel,
                      border: const OutlineInputBorder(),
                      isDense: true,
                      errorText: _error,
                    ),
                    onChanged: (_) {
                      if (_error != null) setState(() => _error = null);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  key: const Key('add_feed_type_btn'),
                  onPressed: () {
                    final name = _addController.text.trim();
                    if (name.isEmpty) {
                      setState(() => _error = strings.invalidInputError);
                      return;
                    }
                    final ok = appState.addFeedCategory(name);
                    if (!ok) {
                      setState(() => _error = strings.duplicateCategoryError);
                      return;
                    }
                    _addController.clear();
                    setState(() => _error = null);
                  },
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(strings.addBtn),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 260),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: categories.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final cat = categories[index];
                  return ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      appState.categoryDisplayName(cat),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          key: Key('edit_feed_type_${cat.id}'),
                          icon: const Icon(Icons.edit_outlined, size: 18),
                          onPressed: () => _renameCategory(context, cat),
                        ),
                        IconButton(
                          key: Key('delete_feed_type_${cat.id}'),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: scheme.error,
                          ),
                          onPressed: () => _deleteCategory(context, cat),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(strings.confirm),
        ),
      ],
    );
  }
}

Future<bool> _confirmDualStepAction(
  BuildContext context, {
  required AppState appState,
  required String actionLabel,
  required String summaryText,
  required Key step1Key,
  required Key step2CheckboxKey,
  required Key step2ConfirmKey,
}) async {
  final strings = appState.strings;
  var verified = false;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogCtx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text(actionLabel),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(summaryText),
              const SizedBox(height: 10),
              CheckboxListTile(
                key: step2CheckboxKey,
                value: verified,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                onChanged: (val) =>
                    setDialogState(() => verified = val ?? false),
                title: Text(
                  strings.confirmActionCheckbox,
                  style: Theme.of(dialogCtx).textTheme.bodySmall,
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: step2ConfirmKey,
            onPressed:
                verified ? () => Navigator.of(dialogCtx).pop(true) : null,
            child: Text(strings.confirm),
          ),
        ],
      ),
    ),
  );
  return confirmed == true;
}

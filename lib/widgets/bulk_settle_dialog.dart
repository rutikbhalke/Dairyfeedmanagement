import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/muster_models.dart';
import '../repositories/dairy_repository.dart';
import '../state/app_state.dart';

Future<void> showBulkSettlePaymentsDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _BulkSettlePaymentsDialog(),
  );
}

class _BulkSettlePaymentsDialog extends StatefulWidget {
  const _BulkSettlePaymentsDialog();

  @override
  State<_BulkSettlePaymentsDialog> createState() =>
      _BulkSettlePaymentsDialogState();
}

class _BulkSettlePaymentsDialogState extends State<_BulkSettlePaymentsDialog> {
  final _searchController = TextEditingController();
  final Map<String, TextEditingController> _amountControllers = {};
  final Map<String, bool> _selected = {};
  final Map<String, double> _suggestedCutByFarmer = {};
  final Map<String, double> _deferredByFarmer = {};
  String _query = '';
  bool _showSettled = false;
  bool _closeCycleAndStartNext = false;
  late PaymentMode _mode;
  String? _error;

  @override
  void initState() {
    super.initState();
    final appState = context.read<AppState>();
    final allowed = appState.allowedPaymentModes;
    _mode = allowed.contains(PaymentMode.adjustment)
        ? PaymentMode.adjustment
        : allowed.first;

    final isMilkBillOnly = appState.isMilkBillDeductionOnly;
    for (final s in appState.farmerMusterSummaries) {
      final deferred = s.issueEntries
          .where((e) => e.deferToNextMuster)
          .fold<double>(0.0, (sum, e) => sum + e.totalCost);
      _deferredByFarmer[s.farmer.id] = deferred;

      final nonDeferredFeed = s.feedTakenAmount - deferred;
      final suggestedRaw = isMilkBillOnly
          ? (s.openingCarryForward + nonDeferredFeed - s.paymentsReceived)
          : s.netPendingBalance;
      final suggested = suggestedRaw <= 0.01 ? 0.0 : _round2(suggestedRaw);
      _suggestedCutByFarmer[s.farmer.id] = suggested;

      _amountControllers[s.farmer.id] = TextEditingController(
        text: suggested > 0 ? _formatEditable(suggested) : '0',
      );
      _selected[s.farmer.id] = suggested > 0;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    for (final c in _amountControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  static double _round2(double value) => (value * 100).roundToDouble() / 100;

  static String _formatEditable(double value) {
    final rounded = _round2(value);
    if ((rounded - rounded.roundToDouble()).abs() < 0.005) {
      return rounded.round().toString();
    }
    return rounded.toStringAsFixed(2);
  }

  double _parsedAmount(String farmerId) {
    final raw = (_amountControllers[farmerId]?.text ?? '').trim();
    if (raw.isEmpty) return 0.0;
    final parsed = double.tryParse(raw);
    if (parsed == null || parsed < 0) return -1.0;
    return parsed;
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final cycle = appState.selectedCycle;
    final allSummaries = appState.farmerMusterSummaries;

    final pendingSummaries = allSummaries
        .where((s) => s.netPendingBalance > 0.01 || (_selected[s.farmer.id] ?? false))
        .toList();
    final hasSettledMembers = pendingSummaries.length < allSummaries.length;

    final baseList = _showSettled ? allSummaries : pendingSummaries;
    final visibleList = _query.isEmpty
        ? baseList
        : baseList.where((s) {
            final q = _query.toLowerCase();
            return s.farmer.name.toLowerCase().contains(q) ||
                s.farmer.marathiName.toLowerCase().contains(q) ||
                s.farmer.cattleGroupCode.toLowerCase().contains(q) ||
                s.farmer.phone.toLowerCase().contains(q);
          }).toList();

    var selectedCount = 0;
    var totalCut = 0.0;
    var totalRemainingCf = 0.0;
    var hasInvalidInput = false;

    for (final s in allSummaries) {
      final isChecked = _selected[s.farmer.id] ?? false;
      final amt = _parsedAmount(s.farmer.id);
      if (isChecked && amt < 0) {
        hasInvalidInput = true;
      }
      final cut = (isChecked && amt > 0.009) ? amt : 0.0;
      if (cut > 0.009) {
        selectedCount++;
        totalCut += cut;
      }
      final fullDue = s.netPendingBalance;
      final rem = fullDue - cut;
      if (rem > 0.01) {
        totalRemainingCf += rem;
      }
    }

    final cycleRange = cycle != null
        ? AppFormatters.formatMusterRange(cycle, appState.language)
        : '';
    final canSubmit =
        !hasInvalidInput && (selectedCount > 0 || _closeCycleAndStartNext);
    final maxDialogHeight = MediaQuery.sizeOf(context).height * 0.88;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 540,
          maxHeight: maxDialogHeight,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.45),
                border: Border(
                  bottom: BorderSide(color: scheme.outlineVariant),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.done_all_rounded,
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
                          strings.bulkSettleTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (cycleRange.isNotEmpty)
                          Text(
                            cycleRange,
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
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                    tooltip: strings.cancel,
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    key: const Key('bulk_settle_search_field'),
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: strings.searchMemberOrIdHint,
                      prefixIcon: const Icon(Icons.search_rounded, size: 19),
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
                    onChanged: (v) => setState(() => _query = v.trim()),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ActionChip(
                          key: const Key('bulk_settle_select_all'),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(strings.selectAllLabel),
                          onPressed: () {
                            setState(() {
                              for (final s in visibleList) {
                                if (_parsedAmount(s.farmer.id) > 0 ||
                                    s.netPendingBalance > 0.01) {
                                  _selected[s.farmer.id] = true;
                                }
                              }
                              _error = null;
                            });
                          },
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          key: const Key('bulk_settle_clear_all'),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(strings.clearAllLabel),
                          onPressed: () {
                            setState(() {
                              for (final s in visibleList) {
                                _selected[s.farmer.id] = false;
                              }
                              _error = null;
                            });
                          },
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          key: const Key('bulk_settle_fill_full'),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(strings.fillFullDueLabel),
                          onPressed: () {
                            setState(() {
                              for (final s in visibleList) {
                                final full = s.netPendingBalance;
                                if (full > 0.01) {
                                  _amountControllers[s.farmer.id]?.text =
                                      _formatEditable(full);
                                  _selected[s.farmer.id] = true;
                                }
                              }
                              _error = null;
                            });
                          },
                        ),
                        const SizedBox(width: 6),
                        ActionChip(
                          key: const Key('bulk_settle_reset_zero'),
                          visualDensity: VisualDensity.compact,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          label: Text(strings.resetZeroLabel),
                          onPressed: () {
                            setState(() {
                              for (final s in visibleList) {
                                _amountControllers[s.farmer.id]?.text = '0';
                                _selected[s.farmer.id] = false;
                              }
                              _error = null;
                            });
                          },
                        ),
                        if (hasSettledMembers) ...[
                          const SizedBox(width: 6),
                          FilterChip(
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            label: Text(strings.showSettledMembersLabel),
                            selected: _showSettled,
                            onSelected: (v) =>
                                setState(() => _showSettled = v),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (var i = 0;
                            i < appState.allowedPaymentModes.length;
                            i++) ...[
                          if (i > 0) const SizedBox(width: 6),
                          ChoiceChip(
                            visualDensity: VisualDensity.compact,
                            materialTapTargetSize:
                                MaterialTapTargetSize.shrinkWrap,
                            label: Text(
                              strings.paymentModeLabelOf(
                                appState.allowedPaymentModes[i],
                              ),
                            ),
                            selected:
                                _mode == appState.allowedPaymentModes[i],
                            onSelected: (_) => setState(
                              () => _mode = appState.allowedPaymentModes[i],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: visibleList.isEmpty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _query.isNotEmpty
                              ? strings.noSearchResultsText
                              : strings.noPendingDuesToSettle,
                          textAlign: TextAlign.center,
                          style: TextStyle(color: scheme.onSurfaceVariant),
                        ),
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                      itemCount: visibleList.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final s = visibleList[index];
                        final id = s.farmer.id;
                        final name = appState.language == AppLanguage.marathi
                            ? s.farmer.marathiName
                            : s.farmer.name;
                        final controller = _amountControllers.putIfAbsent(
                          id,
                          () => TextEditingController(
                            text: _formatEditable(
                              _suggestedCutByFarmer[id] ?? 0,
                            ),
                          ),
                        );
                        final isChecked = _selected[id] ?? false;
                        final parsed = _parsedAmount(id);
                        final invalid = isChecked && parsed < 0;
                        final cut = (isChecked && parsed > 0.009) ? parsed : 0.0;
                        final fullDue = s.netPendingBalance;
                        final diff = fullDue - cut;
                        final deferred = _deferredByFarmer[id] ?? 0.0;

                        String statusText;
                        Color statusColor;
                        if (invalid) {
                          statusText = strings.invalidInputError;
                          statusColor = scheme.error;
                        } else if (!isChecked || cut <= 0.009) {
                          statusText =
                              '${strings.skippedCarryForwardLabel} ${AppFormatters.formatInr(fullDue)}';
                          statusColor = scheme.onSurfaceVariant;
                        } else if (diff.abs() <= 0.01) {
                          statusText = strings.fullCutSettledLabel;
                          statusColor = scheme.secondary;
                        } else if (diff > 0.01) {
                          statusText =
                              '${strings.partialCutRemainingLabel} ${AppFormatters.formatInr(diff)}';
                          statusColor = scheme.tertiary;
                        } else {
                          statusText =
                              '${strings.advanceCreditLabel} ${AppFormatters.formatInr(diff.abs())}';
                          statusColor = scheme.primary;
                        }

                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: isChecked
                                ? scheme.primaryContainer
                                    .withValues(alpha: 0.25)
                                : scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                              color: invalid
                                  ? scheme.error
                                  : (isChecked
                                      ? scheme.primary.withValues(alpha: 0.35)
                                      : scheme.outlineVariant),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  Checkbox(
                                    key: Key('bulk_settle_check_$id'),
                                    visualDensity: VisualDensity.compact,
                                    materialTapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                    value: isChecked,
                                    onChanged: (v) {
                                      setState(() {
                                        _selected[id] = v ?? false;
                                        _error = null;
                                      });
                                    },
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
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
                                          '${s.farmer.cattleGroupCode} • ${strings.dueLabelShort}: ${AppFormatters.formatInr(fullDue)}${deferred > 0.01 ? ' (${strings.deferredShortLabel}: ${AppFormatters.formatInr(deferred)})' : ''}',
                                          maxLines: 2,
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
                                  SizedBox(
                                    width: 102,
                                    child: TextField(
                                      key: Key('bulk_settle_amount_$id'),
                                      controller: controller,
                                      keyboardType:
                                          const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                      textAlign: TextAlign.right,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontFeatures: [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                      decoration: InputDecoration(
                                        isDense: true,
                                        labelText: strings.cutAmountLabel,
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 8,
                                        ),
                                        border: const OutlineInputBorder(),
                                      ),
                                      onChanged: (text) {
                                        final val =
                                            double.tryParse(text.trim()) ?? 0;
                                        setState(() {
                                          if (val > 0) {
                                            _selected[id] = true;
                                          }
                                          _error = null;
                                        });
                                      },
                                    ),
                                  ),
                                ],
                              ),
                              Padding(
                                padding: const EdgeInsets.only(left: 40, top: 2),
                                child: Text(
                                  statusText,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: statusColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
            const Divider(height: 1),
            Material(
              color: scheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: _FooterMetric(
                          label: strings.selectedMembersCountLabel,
                          value: '$selectedCount / ${allSummaries.length}',
                        ),
                      ),
                      Expanded(
                        child: _FooterMetric(
                          label: strings.totalCutLabel,
                          value: AppFormatters.formatInr(totalCut),
                          valueColor: scheme.secondary,
                        ),
                      ),
                      Expanded(
                        child: _FooterMetric(
                          label: strings.totalRemainingCfLabel,
                          value: AppFormatters.formatInr(totalRemainingCf),
                          valueColor: totalRemainingCf > 0.01
                              ? scheme.tertiary
                              : scheme.secondary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  CheckboxListTile(
                    key: const Key('bulk_settle_close_cycle_checkbox'),
                    value: _closeCycleAndStartNext,
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      strings.alsoCloseCycleLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onChanged: (v) =>
                        setState(() => _closeCycleAndStartNext = v ?? false),
                  ),
                  if (_error != null) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text(
                        _error!,
                        style: TextStyle(
                          color: scheme.error,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  FilledButton.icon(
                    key: const Key('bulk_settle_submit_btn'),
                    onPressed: canSubmit
                        ? () => _confirmAndSubmit(
                              context,
                              appState: appState,
                              summaries: allSummaries,
                              selectedCount: selectedCount,
                              totalCut: totalCut,
                              totalRemainingCf: totalRemainingCf,
                            )
                        : null,
                    icon: const Icon(Icons.done_all_rounded, size: 18),
                    label: Text(
                      selectedCount > 0
                          ? '${strings.settleAllPaymentsBtn} (${AppFormatters.formatInr(totalCut)})'
                          : strings.settleAllPaymentsBtn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmAndSubmit(
    BuildContext context, {
    required AppState appState,
    required List<FarmerMusterSummary> summaries,
    required int selectedCount,
    required double totalCut,
    required double totalRemainingCf,
  }) async {
    final strings = appState.strings;
    final entries = <BulkPaymentItem>[];
    for (final s in summaries) {
      if (!(_selected[s.farmer.id] ?? false)) continue;
      final amt = _parsedAmount(s.farmer.id);
      if (amt < 0) {
        setState(() => _error = strings.invalidInputError);
        return;
      }
      if (amt > 0.009) {
        entries.add(
          BulkPaymentItem(
            farmerId: s.farmer.id,
            amount: _round2(amt),
            note: strings.bulkSettlementNote,
          ),
        );
      }
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(strings.settleAllConfirmTitle),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${strings.selectedMembersCountLabel}: $selectedCount',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              '${strings.totalCutLabel}: ${AppFormatters.formatInr(totalCut)} (${strings.paymentModeLabelOf(_mode)})',
            ),
            const SizedBox(height: 4),
            Text(
              '${strings.totalRemainingCfLabel}: ${AppFormatters.formatInr(totalRemainingCf)}',
            ),
            if (_closeCycleAndStartNext) ...[
              const SizedBox(height: 8),
              Text(
                strings.alsoCloseCycleLabel,
                style: TextStyle(
                  color: Theme.of(dialogCtx).colorScheme.primary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key('bulk_settle_confirm_btn'),
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(strings.confirm),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final result = appState.recordBulkPayments(
      entries: entries,
      mode: _mode,
      closeCycleAndStartNext: _closeCycleAndStartNext,
    );
    if (result.ok) {
      Navigator.of(context).pop();
      final msg = result.count > 0
          ? '${strings.bulkSettleSuccessToast} (${result.count} • ${AppFormatters.formatInr(result.totalAmount)})'
          : strings.cycleSettledSuccessFor(appState.activeMusterFrequency);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    } else {
      setState(() => _error = strings.invalidInputError);
    }
  }
}

class _FooterMetric extends StatelessWidget {
  const _FooterMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            color: valueColor,
            fontWeight: FontWeight.w800,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}

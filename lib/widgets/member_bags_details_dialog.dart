import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../localization/formatters.dart';
import '../models/feed_models.dart';

/// Popup showing every unsettled bag a member took (oldest date & time first),
/// preserving each bag's original rate. Users can select exact bags to cut now
/// and leave the rest pending, then apply the exact selection back to Muster.
Future<Map<String, double>?> showMemberBagsDetailsDialog(
  BuildContext context, {
  required FarmerAccount farmer,
  required List<FeedIssueEntry> entries,
  required Map<String, double> initialSelectedCuts,
  required bool isMr,
}) {
  return showDialog<Map<String, double>>(
    context: context,
    builder: (_) => _MemberBagsDetailsDialog(
      farmer: farmer,
      entries: entries,
      initialSelectedCuts: initialSelectedCuts,
      isMr: isMr,
    ),
  );
}

class _MemberBagsDetailsDialog extends StatefulWidget {
  const _MemberBagsDetailsDialog({
    required this.farmer,
    required this.entries,
    required this.initialSelectedCuts,
    required this.isMr,
  });

  final FarmerAccount farmer;
  final List<FeedIssueEntry> entries;
  final Map<String, double> initialSelectedCuts;
  final bool isMr;

  @override
  State<_MemberBagsDetailsDialog> createState() =>
      _MemberBagsDetailsDialogState();
}

class _MemberBagsDetailsDialogState extends State<_MemberBagsDetailsDialog> {
  late final List<FeedIssueEntry> _sortedEntries;
  late final Map<String, double> _selectedById;

  @override
  void initState() {
    super.initState();
    _sortedEntries = List<FeedIssueEntry>.from(widget.entries)
      ..sort((a, b) {
        final cmp = a.issuedDate.compareTo(b.issuedDate);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    _selectedById = {};
    for (final e in _sortedEntries) {
      final qty = (widget.initialSelectedCuts[e.id] ?? 0.0)
          .clamp(0.0, e.remainingUnsettledQty);
      if (qty > 0.001) {
        _selectedById[e.id] = qty;
      }
    }
  }

  double _unitRate(FeedIssueEntry e) =>
      e.quantity > 0 ? e.totalCost / e.quantity : e.unitPrice;

  double _round2(double v) => (v * 100).roundToDouble() / 100;

  void _applyFifoForCurrentCount() {
    final currentTotalCut = _selectedById.values.fold<double>(
      0.0,
      (s, v) => s + v,
    );
    var remaining = currentTotalCut;
    setState(() {
      _selectedById.clear();
      for (final e in _sortedEntries) {
        if (remaining <= 0.001) break;
        final take = math.min(remaining, e.remainingUnsettledQty);
        if (take > 0.001) {
          _selectedById[e.id] = take;
          remaining -= take;
        }
      }
    });
  }

  void _selectAll() {
    setState(() {
      _selectedById.clear();
      for (final e in _sortedEntries) {
        _selectedById[e.id] = e.remainingUnsettledQty;
      }
    });
  }

  void _clearAll() {
    setState(() => _selectedById.clear());
  }

  @override
  Widget build(BuildContext context) {
    final isMr = widget.isMr;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bagsWord = isMr ? 'बॅग' : 'Bags';
    final dateFmt = DateFormat('dd MMM yyyy • hh:mm a');
    final memberName = isMr ? widget.farmer.marathiName : widget.farmer.name;

    var totalBags = 0.0;
    var totalAmt = 0.0;
    var cutBags = 0.0;
    var cutAmt = 0.0;
    for (final e in _sortedEntries) {
      final avail = e.remainingUnsettledQty;
      final rate = _unitRate(e);
      totalBags += avail;
      totalAmt += avail * rate;
      final sel = (_selectedById[e.id] ?? 0.0).clamp(0.0, avail);
      cutBags += sel;
      cutAmt += sel * rate;
    }
    totalAmt = _round2(totalAmt);
    cutAmt = _round2(cutAmt);
    final pendBags = (totalBags - cutBags).clamp(0.0, totalBags);
    final pendAmt = _round2((totalAmt - cutAmt).clamp(0.0, totalAmt));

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
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isMr
                              ? '$memberName — बॅग तपशील'
                              : '$memberName — Bag Details',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.farmer.cattleGroupCode} • ${isMr ? 'एकूण' : 'Total'}: ${AppFormatters.formatQty(totalBags)} $bagsWord (${AppFormatters.formatInr(totalAmt)})',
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
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                isMr
                    ? 'जुनी बॅग आधी कट होते आणि प्रत्येक बॅगचा मूळ दर कायम राहतो. कट करायच्या बॅग निवडा:'
                    : 'Oldest bags cut first at each bag\'s original rate. Select exact bags to cut now:',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  ActionChip(
                    key: const Key('bag_details_fifo_btn'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(
                      isMr ? 'जुनी आधी (FIFO)' : 'Oldest First',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: _applyFifoForCurrentCount,
                  ),
                  ActionChip(
                    key: const Key('bag_details_select_all_btn'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(
                      isMr ? 'सर्व निवडा' : 'Select All',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: _selectAll,
                  ),
                  ActionChip(
                    key: const Key('bag_details_clear_btn'),
                    visualDensity: VisualDensity.compact,
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    label: Text(
                      isMr ? 'सर्व बाकी' : 'All Pending',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    onPressed: _clearAll,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),

            // Bag list (oldest first)
            Flexible(
              child: ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.all(12),
                itemCount: _sortedEntries.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, idx) {
                  final e = _sortedEntries[idx];
                  final avail = e.remainingUnsettledQty;
                  final rate = _unitRate(e);
                  final selectedQty =
                      (_selectedById[e.id] ?? 0.0).clamp(0.0, avail);
                  final isChecked = selectedQty > 0.001;
                  final isPartial = isChecked && selectedQty < avail - 0.001;
                  final feedName = isMr ? e.feedNameMr : e.feedNameEn;
                  final lineAmt = _round2(avail * rate);
                  final selAmt = _round2(selectedQty * rate);

                  final badgeLabel = isPartial
                      ? (isMr ? 'अंशतः कपात' : 'Partial Cut')
                      : (isChecked
                          ? (isMr ? 'कपात' : 'Cut Now')
                          : (isMr ? 'बाकी' : 'Pending'));
                  final badgeBg = isChecked
                      ? scheme.secondaryContainer
                      : scheme.errorContainer;
                  final badgeFg = isChecked
                      ? scheme.onSecondaryContainer
                      : scheme.onErrorContainer;

                  return Material(
                    color: isChecked
                        ? scheme.secondaryContainer.withValues(alpha: 0.25)
                        : scheme.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: isChecked
                            ? scheme.secondary.withValues(alpha: 0.45)
                            : scheme.outlineVariant,
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          if (isChecked) {
                            _selectedById.remove(e.id);
                          } else {
                            _selectedById[e.id] = avail;
                          }
                        });
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(6, 8, 12, 8),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              key: Key('bag_select_${e.id}'),
                              value: isChecked,
                              visualDensity: VisualDensity.compact,
                              onChanged: (v) {
                                setState(() {
                                  if (v == true) {
                                    _selectedById[e.id] = avail;
                                  } else {
                                    _selectedById.remove(e.id);
                                  }
                                });
                              },
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          feedName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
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
                                          borderRadius:
                                              BorderRadius.circular(20),
                                        ),
                                        child: Text(
                                          badgeLabel,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: badgeFg,
                                            fontWeight: FontWeight.w700,
                                            fontSize: 10.5,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    dateFmt.format(e.issuedDate),
                                    style: theme.textTheme.labelSmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 2,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        '${isMr ? 'नग' : 'Qty'}: ${AppFormatters.formatQty(avail)} × ${AppFormatters.formatInr(rate)}',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        isPartial
                                            ? '${AppFormatters.formatInr(selAmt)} / ${AppFormatters.formatInr(lineAmt)}'
                                            : AppFormatters.formatInr(lineAmt),
                                        style: theme.textTheme.labelMedium
                                            ?.copyWith(
                                          color: isChecked
                                              ? scheme.secondary
                                              : scheme.error,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ],
                                  ),
                                  if (isChecked && avail > 1.001) ...[
                                    const SizedBox(height: 6),
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          isMr ? 'कपात नग:' : 'Cut qty:',
                                          style: theme.textTheme.labelSmall,
                                        ),
                                        const SizedBox(width: 6),
                                        IconButton.outlined(
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.remove_rounded,
                                            size: 14,
                                          ),
                                          onPressed: () {
                                            final next = selectedQty - 1;
                                            setState(() {
                                              if (next <= 0.001) {
                                                _selectedById.remove(e.id);
                                              } else {
                                                _selectedById[e.id] = next;
                                              }
                                            });
                                          },
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                          ),
                                          child: Text(
                                            AppFormatters.formatQty(selectedQty),
                                            style: theme.textTheme.labelMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        IconButton.outlined(
                                          visualDensity: VisualDensity.compact,
                                          constraints: const BoxConstraints(
                                            minWidth: 28,
                                            minHeight: 28,
                                          ),
                                          padding: EdgeInsets.zero,
                                          icon: const Icon(
                                            Icons.add_rounded,
                                            size: 14,
                                          ),
                                          onPressed: selectedQty >= avail - 0.001
                                              ? null
                                              : () {
                                                  setState(() {
                                                    _selectedById[e.id] =
                                                        (selectedQty + 1)
                                                            .clamp(0.0, avail);
                                                  });
                                                },
                                        ),
                                      ],
                                    ),
                                  ],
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

            // Summary footer
            const Divider(height: 1),
            Material(
              color: scheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${isMr ? 'कपात निवड' : 'Selected to Cut'}: ${AppFormatters.formatQty(cutBags)} $bagsWord',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: scheme.secondary,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Text(
                          AppFormatters.formatInr(cutAmt),
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: scheme.secondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(
                          child: Text(
                            '${isMr ? 'बाकी राहणाऱ्या बॅग' : 'Remaining Pending'}: ${AppFormatters.formatQty(pendBags)} $bagsWord',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: pendAmt > 0.01
                                  ? scheme.error
                                  : scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          AppFormatters.formatInr(pendAmt),
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: pendAmt > 0.01
                                ? scheme.error
                                : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: Text(isMr ? 'रद्द करा' : 'Cancel'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FilledButton(
                            key: const Key('bag_details_apply_btn'),
                            onPressed: () => Navigator.of(context).pop(
                              Map<String, double>.from(_selectedById),
                            ),
                            child: Text(isMr ? 'लागू करा' : 'Apply'),
                          ),
                        ),
                      ],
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
}

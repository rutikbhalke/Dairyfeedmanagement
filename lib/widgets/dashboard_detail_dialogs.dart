import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../state/app_state.dart';

class DashboardBagStatusItem {
  const DashboardBagStatusItem({
    required this.entry,
    required this.qty,
    required this.unitRate,
    required this.amount,
    this.isOldPending = false,
  });

  final FeedIssueEntry entry;
  final double qty;
  final double unitRate;
  final double amount;
  final bool isOldPending;
}

/// Shows either all **settled** bags OR all **pending** bags awaiting payment,
/// displaying member name & code, feed details, exact date & time, and pinned
/// totals at the bottom.
Future<void> showDashboardBagStatusDialog(
  BuildContext context, {
  required String periodLabel,
  required List<DashboardBagStatusItem> items,
  required bool isSettledMode,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DashboardBagStatusDialog(
      periodLabel: periodLabel,
      items: items,
      isSettledMode: isSettledMode,
    ),
  );
}

class _DashboardBagStatusDialog extends StatefulWidget {
  const _DashboardBagStatusDialog({
    required this.periodLabel,
    required this.items,
    required this.isSettledMode,
  });

  final String periodLabel;
  final List<DashboardBagStatusItem> items;
  final bool isSettledMode;

  @override
  State<_DashboardBagStatusDialog> createState() =>
      _DashboardBagStatusDialogState();
}

class _DashboardBagStatusDialogState extends State<_DashboardBagStatusDialog> {
  final _searchController = TextEditingController();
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final isSettled = widget.isSettledMode;
    final bagsWord = isMr ? 'बॅग' : 'Bags';
    final dateFmt = DateFormat('dd MMM yyyy • hh:mm a');
    final accent = isSettled ? scheme.secondary : scheme.error;
    final containerBg =
        isSettled ? scheme.secondaryContainer : scheme.errorContainer;
    final containerFg =
        isSettled ? scheme.onSecondaryContainer : scheme.onErrorContainer;

    final sorted = List<DashboardBagStatusItem>.from(widget.items)
      ..sort((a, b) {
        final cmp = isSettled
            ? b.entry.issuedDate.compareTo(a.entry.issuedDate)
            : a.entry.issuedDate.compareTo(b.entry.issuedDate);
        return cmp != 0 ? cmp : a.entry.id.compareTo(b.entry.id);
      });

    final filtered = sorted.where((item) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final farmer = appState.findFarmerById(item.entry.farmerId);
      final farmerText = farmer == null
          ? item.entry.farmerId
          : '${farmer.name} ${farmer.marathiName} ${farmer.cattleGroupCode}';
      return farmerText.toLowerCase().contains(q) ||
          item.entry.feedNameEn.toLowerCase().contains(q) ||
          item.entry.feedNameMr.toLowerCase().contains(q);
    }).toList();

    final totalBags = filtered.fold<double>(0.0, (s, i) => s + i.qty);
    final totalAmount = filtered.fold<double>(0.0, (s, i) => s + i.amount);
    final memberCount = filtered.map((i) => i.entry.farmerId).toSet().length;

    return Dialog(
      key: Key(
        isSettled
            ? 'dashboard_settled_bags_dialog'
            : 'dashboard_pending_bags_dialog',
      ),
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
                      color: containerBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      isSettled
                          ? Icons.task_alt_rounded
                          : Icons.pending_actions_rounded,
                      color: containerFg,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSettled
                              ? (isMr ? 'सेटल बॅग तपशील' : 'Settled Bags')
                              : (isMr
                                  ? 'बाकी बॅग (पेमेंटसाठी)'
                                  : 'Pending Bags for Payment'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.periodLabel} • $memberCount ${strings.membersCountLabel}',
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
            if (sorted.length > 5)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: strings.searchMemberOrIdHint,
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
            const Divider(height: 1),
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        isSettled
                            ? (isMr
                                ? 'निवडलेल्या कालावधीत सेटल झालेल्या बॅग नाहीत.'
                                : 'No settled bags in this period.')
                            : (isMr
                                ? 'पेमेंटसाठी कोणत्याही बाकी बॅग नाहीत.'
                                : 'No pending bags awaiting payment.'),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        final e = item.entry;
                        final farmer = appState.findFarmerById(e.farmerId);
                        final farmerName = farmer == null
                            ? e.farmerId
                            : (isMr ? farmer.marathiName : farmer.name);
                        final memberLabel = farmer == null
                            ? farmerName
                            : '${farmer.cattleGroupCode} • $farmerName';
                        final feedName = isMr ? e.feedNameMr : e.feedNameEn;
                        final badgeText = isSettled
                            ? (isMr ? 'सेटल' : 'Settled')
                            : (item.isOldPending
                                ? (isMr ? 'जुनी बाकी' : 'Old Pending')
                                : (isMr ? 'बाकी' : 'Pending'));

                        return Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  scheme.outlineVariant.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      memberLabel,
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
                                      color: containerBg,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      badgeText,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: containerFg,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10,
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
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '$feedName • ${AppFormatters.formatQty(item.qty)} $bagsWord × ${AppFormatters.formatInr(item.unitRate)}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppFormatters.formatInr(item.amount),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: accent,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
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
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isSettled
                                    ? (isMr ? 'एकूण सेटल बॅग' : 'Total Settled Bags')
                                    : (isMr ? 'एकूण बाकी बॅग' : 'Total Pending Bags'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                '${AppFormatters.formatQty(totalBags)} $bagsWord',
                                key: Key(
                                  isSettled
                                      ? 'settled_dialog_total_bags'
                                      : 'pending_dialog_total_bags',
                                ),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                isSettled
                                    ? (isMr ? 'सेटल रक्कम' : 'Settled Amount')
                                    : (isMr ? 'बाकी रक्कम' : 'Pending Amount'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                AppFormatters.formatInr(totalAmount),
                                key: Key(
                                  isSettled
                                      ? 'settled_dialog_total_amount'
                                      : 'pending_dialog_total_amount',
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: accent,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(isMr ? 'बंद करा' : 'Close'),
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
}

class PaidBagDetailItem {
  const PaidBagDetailItem({
    required this.feedName,
    required this.issuedDate,
    required this.qty,
    required this.unitRate,
    required this.amount,
  });

  final String feedName;
  final DateTime issuedDate;
  final double qty;
  final double unitRate;
  final double amount;
}

class DashboardPaymentRow {
  const DashboardPaymentRow({
    required this.payment,
    required this.bagsCount,
    required this.bagItems,
    required this.isMusterCut,
  });

  final PaymentRecord payment;
  final double bagsCount;
  final List<PaidBagDetailItem> bagItems;
  final bool isMusterCut;
}

/// Resolves exact paid-bag counts and feed-bag breakdowns for each
/// [PaymentRecord] inside [periodPayments] without double-counting.
({List<DashboardPaymentRow> rows, double totalBags, double totalAmount})
    buildDashboardPaymentBreakdown({
  required List<PaymentRecord> periodPayments,
  required List<MusterSettlementRecord> settlementRecords,
  required List<FeedIssueEntry> allTenantIssues,
  required bool isMr,
}) {
  final issuesById = {for (final i in allTenantIssues) i.id: i};
  final sortedPayments = List<PaymentRecord>.from(periodPayments)
    ..sort((a, b) {
      final cmp = b.paymentDate.compareTo(a.paymentDate);
      return cmp != 0 ? cmp : b.id.compareTo(a.id);
    });

  final usedSettlementLines = <String>{};
  final rows = <DashboardPaymentRow>[];
  var totalBags = 0.0;
  var totalAmount = 0.0;

  for (final payment in sortedPayments) {
    totalAmount += payment.amount;
    MusterSettlementRecord? matchedRec;
    MusterSettlementMemberLine? matchedLine;

    for (final rec in settlementRecords) {
      final expectedNote = 'Muster Cut (${rec.periodLabel})';
      final noteMatches = payment.note.trim() == expectedNote;
      final timeClose =
          payment.paymentDate.difference(rec.settledAt).inSeconds.abs() <= 5;
      if (!noteMatches && !timeClose) continue;

      for (var idx = 0; idx < rec.memberLines.length; idx++) {
        final key = '${rec.id}|$idx';
        if (usedSettlementLines.contains(key)) continue;
        final line = rec.memberLines[idx];
        if (line.farmerId == payment.farmerId &&
            (line.cutAmount - payment.amount).abs() < 0.02) {
          matchedRec = rec;
          matchedLine = line;
          usedSettlementLines.add(key);
          break;
        }
      }
      if (matchedLine != null) break;
    }

    if (matchedRec != null && matchedLine != null) {
      final bagItems = <PaidBagDetailItem>[];
      if (matchedLine.selectedIssueCuts.isNotEmpty) {
        matchedLine.selectedIssueCuts.forEach((issueId, qty) {
          if (qty <= 0.001) return;
          final issue = issuesById[issueId];
          if (issue == null) return;
          final rate =
              issue.quantity > 0 ? issue.totalCost / issue.quantity : issue.unitPrice;
          bagItems.add(
            PaidBagDetailItem(
              feedName: isMr ? issue.feedNameMr : issue.feedNameEn,
              issuedDate: issue.issuedDate,
              qty: qty,
              unitRate: rate,
              amount: qty * rate,
            ),
          );
        });
      } else {
        final linkedIssues = allTenantIssues.where(
          (i) =>
              i.farmerId == payment.farmerId &&
              i.settledInRecordId == matchedRec!.id &&
              i.settledQty > 0.001,
        );
        for (final issue in linkedIssues) {
          final rate =
              issue.quantity > 0 ? issue.totalCost / issue.quantity : issue.unitPrice;
          bagItems.add(
            PaidBagDetailItem(
              feedName: isMr ? issue.feedNameMr : issue.feedNameEn,
              issuedDate: issue.issuedDate,
              qty: issue.settledQty,
              unitRate: rate,
              amount: issue.settledQty * rate,
            ),
          );
        }
      }
      bagItems.sort((a, b) => a.issuedDate.compareTo(b.issuedDate));
      totalBags += matchedLine.cutBags;
      rows.add(
        DashboardPaymentRow(
          payment: payment,
          bagsCount: matchedLine.cutBags,
          bagItems: bagItems,
          isMusterCut: true,
        ),
      );
    } else {
      rows.add(
        DashboardPaymentRow(
          payment: payment,
          bagsCount: 0.0,
          bagItems: const [],
          isMusterCut: false,
        ),
      );
    }
  }

  return (rows: rows, totalBags: totalBags, totalAmount: totalAmount);
}

/// Shows every feed issue in the selected Home period (who, what, how many,
/// rate, total, and exact date & time) with totals pinned at the bottom.
Future<void> showDashboardFeedIssuedDialog(
  BuildContext context, {
  required String periodLabel,
  required List<FeedIssueEntry> issues,
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DashboardFeedIssuedDialog(
      periodLabel: periodLabel,
      issues: issues,
    ),
  );
}

class _DashboardFeedIssuedDialog extends StatefulWidget {
  const _DashboardFeedIssuedDialog({
    required this.periodLabel,
    required this.issues,
  });

  final String periodLabel;
  final List<FeedIssueEntry> issues;

  @override
  State<_DashboardFeedIssuedDialog> createState() =>
      _DashboardFeedIssuedDialogState();
}

class _DashboardFeedIssuedDialogState
    extends State<_DashboardFeedIssuedDialog> {
  final _searchController = TextEditingController();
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
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final bagsWord = isMr ? 'बॅग' : 'Bags';
    final dateFmt = DateFormat('dd MMM yyyy • hh:mm a');

    final sorted = List<FeedIssueEntry>.from(widget.issues)
      ..sort((a, b) {
        final cmp = b.issuedDate.compareTo(a.issuedDate);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });

    final filtered = sorted.where((entry) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final farmer = appState.findFarmerById(entry.farmerId);
      final farmerText = farmer == null
          ? entry.farmerId
          : '${farmer.name} ${farmer.marathiName} ${farmer.cattleGroupCode}';
      return farmerText.toLowerCase().contains(q) ||
          entry.feedNameEn.toLowerCase().contains(q) ||
          entry.feedNameMr.toLowerCase().contains(q);
    }).toList();

    final totalBags = filtered.fold<double>(0.0, (s, e) => s + e.quantity);
    final totalAmount = filtered.fold<double>(0.0, (s, e) => s + e.totalCost);
    final memberCount = filtered.map((e) => e.farmerId).toSet().length;

    return Dialog(
      key: const Key('dashboard_feed_issued_dialog'),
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
                      Icons.receipt_long_rounded,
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
                          isMr ? 'खाद्य वाटप तपशील' : 'Feed Issued Details',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.periodLabel} • $memberCount ${strings.membersCountLabel}',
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
            if (sorted.length > 5)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: strings.searchMemberOrIdHint,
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
            const Divider(height: 1),

            // Feed issued list (date & time wise)
            Flexible(
              child: filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        isMr
                            ? 'निवडलेल्या कालावधीत खाद्य वाटप नोंद नाही.'
                            : 'No feed issued entries in this period.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final entry = filtered[idx];
                        final farmer = appState.findFarmerById(entry.farmerId);
                        final farmerName = farmer == null
                            ? entry.farmerId
                            : (isMr ? farmer.marathiName : farmer.name);
                        final memberLabel = farmer == null
                            ? farmerName
                            : '${farmer.cattleGroupCode} • $farmerName';
                        final feedName = isMr ? entry.feedNameMr : entry.feedNameEn;
                        final unitLabel = strings.feedUnitDisplay(
                          entry.unit,
                          entry.unitWeightKg,
                        );
                        final rate = entry.quantity > 0
                            ? entry.totalCost / entry.quantity
                            : entry.unitPrice;
                        final statusText = entry.isFullySettled
                            ? (isMr ? 'सेटल' : 'Settled')
                            : (entry.isPartiallySettled
                                ? (isMr ? 'अंशतः' : 'Partial')
                                : (isMr ? 'बाकी' : 'Pending'));
                        final statusBg = entry.isFullySettled
                            ? scheme.secondaryContainer
                            : (entry.isPartiallySettled
                                ? scheme.tertiaryContainer
                                : scheme.errorContainer);
                        final statusFg = entry.isFullySettled
                            ? scheme.onSecondaryContainer
                            : (entry.isPartiallySettled
                                ? scheme.onTertiaryContainer
                                : scheme.onErrorContainer);

                        return Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  scheme.outlineVariant.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      memberLabel,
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
                                      color: statusBg,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      statusText,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: statusFg,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                dateFmt.format(entry.issuedDate),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      '$feedName • ${AppFormatters.formatQty(entry.quantity)} ($unitLabel) × ${AppFormatters.formatInr(rate)}',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppFormatters.formatInr(entry.totalCost),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: scheme.primary,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),

            // Pinned bottom totals + Close
            const Divider(height: 1),
            Material(
              color: scheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            '${isMr ? 'एकूण बॅग' : 'Total Bags'}: ${AppFormatters.formatQty(totalBags)} $bagsWord',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.primary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          AppFormatters.formatInr(totalAmount),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: scheme.primary,
                            fontFeatures: const [
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(isMr ? 'बंद करा' : 'Close'),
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
}

/// Shows every payment received in the selected Home period together with the
/// exact bags settled for each payment, and pins Total Bags + Total Money at
/// the bottom.
Future<void> showDashboardPaymentsDialog(
  BuildContext context, {
  required String periodLabel,
  required List<DashboardPaymentRow> rows,
  required double totalBags,
  required double totalAmount,
  List<FeedIssueEntry> issuedEntries = const [],
}) {
  return showDialog<void>(
    context: context,
    builder: (_) => _DashboardPaymentsDialog(
      periodLabel: periodLabel,
      rows: rows,
      totalBags: totalBags,
      totalAmount: totalAmount,
      issuedEntries: issuedEntries,
    ),
  );
}

class _DashboardPaymentsDialog extends StatefulWidget {
  const _DashboardPaymentsDialog({
    required this.periodLabel,
    required this.rows,
    required this.totalBags,
    required this.totalAmount,
    required this.issuedEntries,
  });

  final String periodLabel;
  final List<DashboardPaymentRow> rows;
  final double totalBags;
  final double totalAmount;
  final List<FeedIssueEntry> issuedEntries;

  @override
  State<_DashboardPaymentsDialog> createState() =>
      _DashboardPaymentsDialogState();
}

class _DashboardPaymentsDialogState extends State<_DashboardPaymentsDialog> {
  final _searchController = TextEditingController();
  late bool _showReceivedTab;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _showReceivedTab = widget.issuedEntries.isEmpty;
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
    final shortDateFmt = DateFormat('dd MMM');

    final sortedIssues = List<FeedIssueEntry>.from(widget.issuedEntries)
      ..sort((a, b) {
        final cmp = b.issuedDate.compareTo(a.issuedDate);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    final filteredIssues = sortedIssues.where((entry) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final farmer = appState.findFarmerById(entry.farmerId);
      final farmerText = farmer == null
          ? entry.farmerId
          : '${farmer.name} ${farmer.marathiName} ${farmer.cattleGroupCode}';
      return farmerText.toLowerCase().contains(q) ||
          entry.feedNameEn.toLowerCase().contains(q) ||
          entry.feedNameMr.toLowerCase().contains(q);
    }).toList();

    final filtered = widget.rows.where((row) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final farmer = appState.findFarmerById(row.payment.farmerId);
      final farmerText = farmer == null
          ? row.payment.farmerId
          : '${farmer.name} ${farmer.marathiName} ${farmer.cattleGroupCode}';
      final feedNames = row.bagItems.map((b) => b.feedName).join(' ');
      return farmerText.toLowerCase().contains(q) ||
          feedNames.toLowerCase().contains(q) ||
          row.payment.note.toLowerCase().contains(q);
    }).toList();

    final displayBags = _showReceivedTab
        ? (_query.isEmpty
            ? widget.totalBags
            : filtered.fold<double>(0.0, (s, r) => s + r.bagsCount))
        : filteredIssues.fold<double>(0.0, (s, e) => s + e.quantity);
    final displayAmount = _showReceivedTab
        ? (_query.isEmpty
            ? widget.totalAmount
            : filtered.fold<double>(0.0, (s, r) => s + r.payment.amount))
        : filteredIssues.fold<double>(0.0, (s, e) => s + e.totalCost);
    final activeCount =
        _showReceivedTab ? widget.rows.length : sortedIssues.length;

    return Dialog(
      key: const Key('dashboard_payments_dialog'),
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
            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.payments_rounded,
                      color: scheme.secondary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _showReceivedTab
                              ? (isMr
                                  ? 'जमा पेमेंट व बॅग तपशील'
                                  : 'Received Payments & Bags')
                              : (isMr
                                  ? 'एकूण खाद्य रक्कम तपशील'
                                  : 'Total Feed Payment Details'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${widget.periodLabel} • $activeCount ${isMr ? 'नोंदी' : 'entries'}',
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
            if (widget.issuedEntries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: SegmentedButton<bool>(
                  key: const Key('payments_dialog_tab_switcher'),
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(
                      value: false,
                      label: Text(
                        isMr ? 'सर्व बॅग रक्कम' : 'All Bags',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    ButtonSegment(
                      value: true,
                      label: Text(
                        isMr
                            ? 'जमा (${widget.rows.length})'
                            : 'Received (${widget.rows.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                  selected: {_showReceivedTab},
                  onSelectionChanged: (sel) =>
                      setState(() => _showReceivedTab = sel.first),
                ),
              ),
            if (activeCount > 5)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: strings.searchMemberOrIdHint,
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
            const Divider(height: 1),

            // All Bags Payment OR Received Payments list
            Flexible(
              child: !_showReceivedTab
                  ? (filteredIssues.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            isMr
                                ? 'निवडलेल्या कालावधीत खाद्य वाटप नोंद नाही.'
                                : 'No issued bags in this period.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.all(12),
                          itemCount: filteredIssues.length,
                          separatorBuilder: (_, _) => const SizedBox(height: 8),
                          itemBuilder: (context, idx) {
                            final entry = filteredIssues[idx];
                            final farmer =
                                appState.findFarmerById(entry.farmerId);
                            final farmerName = farmer == null
                                ? entry.farmerId
                                : (isMr ? farmer.marathiName : farmer.name);
                            final memberLabel = farmer == null
                                ? farmerName
                                : '${farmer.cattleGroupCode} • $farmerName';
                            final feedName =
                                isMr ? entry.feedNameMr : entry.feedNameEn;
                            final rate = entry.quantity > 0
                                ? entry.totalCost / entry.quantity
                                : entry.unitPrice;
                            return Container(
                              padding: const EdgeInsets.all(11),
                              decoration: BoxDecoration(
                                color: scheme.surfaceContainerLow,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: scheme.outlineVariant
                                      .withValues(alpha: 0.7),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          memberLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          dateFmt.format(entry.issuedDate),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          '$feedName • ${AppFormatters.formatQty(entry.quantity)} $bagsWord × ${AppFormatters.formatInr(rate)}',
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppFormatters.formatInr(entry.totalCost),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: scheme.secondary,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ))
                  : filtered.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        isMr
                            ? 'निवडलेल्या कालावधीत जमा पेमेंट नोंद नाही.'
                            : 'No payments received in this period.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      padding: const EdgeInsets.all(12),
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final row = filtered[idx];
                        final p = row.payment;
                        final farmer = appState.findFarmerById(p.farmerId);
                        final farmerName = farmer == null
                            ? p.farmerId
                            : (isMr ? farmer.marathiName : farmer.name);
                        final memberLabel = farmer == null
                            ? farmerName
                            : '${farmer.cattleGroupCode} • $farmerName';
                        final modeLabel = strings.paymentModeLabelOf(p.mode);

                        return Container(
                          padding: const EdgeInsets.all(11),
                          decoration: BoxDecoration(
                            color: scheme.surfaceContainerLow,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color:
                                  scheme.outlineVariant.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          memberLabel,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.bodyMedium
                                              ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          dateFmt.format(p.paymentDate),
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: scheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    AppFormatters.formatInr(p.amount),
                                    style: theme.textTheme.titleSmall?.copyWith(
                                      color: scheme.secondary,
                                      fontWeight: FontWeight.w800,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Wrap(
                                spacing: 6,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 7,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: scheme.secondaryContainer,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      modeLabel,
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: scheme.onSecondaryContainer,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                  if (row.bagsCount > 0.001)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 7,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: scheme.primaryContainer,
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '${AppFormatters.formatQty(row.bagsCount)} $bagsWord',
                                        style: theme.textTheme.labelSmall
                                            ?.copyWith(
                                          color: scheme.onPrimaryContainer,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 10,
                                        ),
                                      ),
                                    )
                                  else
                                    Text(
                                      isMr ? 'थेट पेमेंट' : 'Direct payment',
                                      style: theme.textTheme.labelSmall
                                          ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                        fontSize: 10.5,
                                      ),
                                    ),
                                ],
                              ),
                              if (row.bagItems.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: scheme.surfaceContainerHighest
                                        .withValues(alpha: 0.45),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: row.bagItems.map((b) {
                                      return Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 2),
                                        child: Text(
                                          '• ${b.feedName} (${shortDateFmt.format(b.issuedDate)}): ${AppFormatters.formatQty(b.qty)} × ${AppFormatters.formatInr(b.unitRate)} = ${AppFormatters.formatInr(b.amount)}',
                                          style: theme.textTheme.labelSmall
                                              ?.copyWith(
                                            color: scheme.onSurface,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                              ] else if (p.note.trim().isNotEmpty) ...[
                                const SizedBox(height: 4),
                                Text(
                                  p.note.trim(),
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
                    ),
            ),

            // Pinned bottom Total Bags + Total Money
            const Divider(height: 1),
            Material(
              color: scheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isMr ? 'एकूण बॅग' : 'Total Bags',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                '${AppFormatters.formatQty(displayBags)} $bagsWord',
                                key: const Key('payments_dialog_total_bags'),
                                style: theme.textTheme.titleSmall?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                isMr ? 'एकूण रक्कम' : 'Total Money',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                              Text(
                                AppFormatters.formatInr(displayAmount),
                                key: const Key('payments_dialog_total_money'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: scheme.secondary,
                                  fontWeight: FontWeight.w800,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: Text(isMr ? 'बंद करा' : 'Close'),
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
}

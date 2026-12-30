import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/muster_models.dart';
import '../services/pdf_report_service.dart';
import '../state/app_state.dart';

/// Clean preview & confirmation dialog for a Muster Settlement (both before
/// saving with mandatory confirmation tick, and when viewing a saved report
/// from Reports -> Previous Settled Reports).
Future<MusterSettlementRecord?> showMusterSettlementPreviewDialog(
  BuildContext context, {
  required MusterSettlementRecord previewRecord,
  bool readOnlySavedReport = false,
  Future<MusterSettlementRecord?> Function()? onConfirmSave,
}) {
  return showDialog<MusterSettlementRecord>(
    context: context,
    barrierDismissible: readOnlySavedReport,
    builder: (_) => _MusterSettlementPreviewDialog(
      previewRecord: previewRecord,
      readOnlySavedReport: readOnlySavedReport,
      onConfirmSave: onConfirmSave,
    ),
  );
}

class _MusterSettlementPreviewDialog extends StatefulWidget {
  const _MusterSettlementPreviewDialog({
    required this.previewRecord,
    required this.readOnlySavedReport,
    this.onConfirmSave,
  });

  final MusterSettlementRecord previewRecord;
  final bool readOnlySavedReport;
  final Future<MusterSettlementRecord?> Function()? onConfirmSave;

  @override
  State<_MusterSettlementPreviewDialog> createState() =>
      _MusterSettlementPreviewDialogState();
}

class _MusterSettlementPreviewDialogState
    extends State<_MusterSettlementPreviewDialog> {
  bool _confirmed = false;
  bool _saving = false;
  MusterSettlementRecord? _savedRecord;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final record = _savedRecord ?? widget.previewRecord;
    final isSaved = widget.readOnlySavedReport || _savedRecord != null;
    final modeText = record.cuttingMode == MusterCuttingMode.bagWise
        ? (isMr ? 'बॅगनुसार कपात' : 'Bag-wise Cutting')
        : (isMr ? 'रकमेनुसार कपात' : 'Money-wise Cutting');

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 520,
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 8, 12),
              color: isSaved
                  ? scheme.secondaryContainer.withValues(alpha: 0.6)
                  : scheme.primaryContainer.withValues(alpha: 0.55),
              child: Row(
                children: [
                  Icon(
                    isSaved
                        ? Icons.check_circle_rounded
                        : Icons.preview_rounded,
                    color: isSaved ? scheme.secondary : scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isSaved
                              ? (isMr ? 'जतन केलेला अहवाल' : 'Saved Settlement Report')
                              : (isMr ? 'कपात प्रीव्ह्यू व पुष्टी' : 'Settlement Preview'),
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${(appState.activeTenant?.dairyCode.trim().isNotEmpty ?? false) ? '${isMr ? 'कोड' : 'Code'}: ${appState.activeTenant!.dairyCode.trim()} • ' : ''}${record.periodLabel} • $modeText • ${DateFormat('dd MMM yyyy').format(record.settledAt.toLocal())}',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(_savedRecord),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
              child: Row(
                children: [
                  Expanded(
                    child: _SummaryBox(
                      label: isMr ? 'एकूण घेतलेले' : 'Total Taken',
                      bags: record.totalBags,
                      amount: record.totalAmount,
                      bagsUnit: isMr ? 'बॅग' : 'Bags',
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _SummaryBox(
                      label: isMr ? 'कपात' : 'Cutting',
                      bags: record.totalCutBags,
                      amount: record.totalCutAmount,
                      bagsUnit: isMr ? 'बॅग' : 'Bags',
                      color: scheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _SummaryBox(
                      label: isMr ? 'बाकी' : 'Pending',
                      bags: record.totalPendingBags,
                      amount: record.totalPendingAmount,
                      bagsUnit: isMr ? 'बॅग' : 'Bags',
                      color: record.totalPendingAmount > 0.01
                          ? scheme.error
                          : scheme.secondary,
                    ),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                itemCount: record.memberLines.length,
                separatorBuilder: (_, _) => const Divider(height: 1),
                itemBuilder: (_, idx) {
                  final line = record.memberLines[idx];
                  final name = isMr ? line.farmerNameMr : line.farmerNameEn;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${line.memberCode} • ${AppFormatters.formatQty(line.totalBags)} ${isMr ? 'बॅग' : 'Bags'}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${isMr ? 'कपात' : 'Cut'}: ${AppFormatters.formatQty(line.cutBags)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.secondary,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                AppFormatters.formatInr(line.cutAmount),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.secondary,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${isMr ? 'बाकी' : 'Pend'}: ${AppFormatters.formatQty(line.pendingBags)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: line.pendingAmount > 0.01
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                AppFormatters.formatInr(line.pendingAmount),
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: line.pendingAmount > 0.01
                                      ? scheme.error
                                      : scheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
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
                    if (!isSaved) ...[
                      CheckboxListTile(
                        key: const Key('settlement_confirm_checkbox'),
                        value: _confirmed,
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                        title: Text(
                          isMr
                              ? 'मी खात्री करतो की वरील कपात आणि बाकी तपशील बरोबर आहे.'
                              : 'I confirm these cutting and pending details are correct.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onChanged: _saving
                            ? null
                            : (v) => setState(() => _confirmed = v ?? false),
                      ),
                      const SizedBox(height: 6),
                      FilledButton.icon(
                        key: const Key('settlement_save_confirm_btn'),
                        onPressed: (!_confirmed || _saving)
                            ? null
                            : () async {
                                setState(() => _saving = true);
                                final saved = await widget.onConfirmSave?.call();
                                if (!mounted) return;
                                setState(() {
                                  _saving = false;
                                  _savedRecord = saved;
                                });
                              },
                        icon: const Icon(Icons.save_rounded, size: 18),
                        label: Text(
                          isMr ? 'जतन करा आणि सेटल करा' : 'Confirm & Save',
                        ),
                      ),
                    ] else ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const Key('settlement_print_a4_btn'),
                              onPressed: () => PdfReportService.printSettlementPdf(
                                tenant: appState.activeTenant,
                                record: record,
                              ),
                              icon: const Icon(Icons.print_rounded, size: 18),
                              label: Text(isMr ? 'प्रिंट (A4)' : 'Print A4'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton.icon(
                              key: const Key('settlement_share_pdf_btn'),
                              onPressed: () => PdfReportService.shareSettlementPdf(
                                tenant: appState.activeTenant,
                                record: record,
                              ),
                              icon: const Icon(
                                Icons.picture_as_pdf_rounded,
                                size: 18,
                              ),
                              label: Text(isMr ? 'PDF शेअर करा' : 'Share PDF'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      TextButton(
                        onPressed: () => Navigator.of(context).pop(_savedRecord),
                        child: Text(isMr ? 'पूर्ण' : 'Done'),
                      ),
                    ],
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

class _SummaryBox extends StatelessWidget {
  const _SummaryBox({
    required this.label,
    required this.bags,
    required this.amount,
    required this.bagsUnit,
    required this.color,
  });

  final String label;
  final double bags;
  final double amount;
  final String bagsUnit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${AppFormatters.formatQty(bags)} $bagsUnit',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            AppFormatters.formatInr(amount),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

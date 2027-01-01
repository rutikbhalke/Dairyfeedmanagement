import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/report_models.dart';
import '../services/pdf_report_service.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/muster_settlement_preview_dialog.dart';
import '../widgets/period_picker_dialog.dart';

/// Clean, uncluttered 2-mode Reports screen:
/// 1) All Reports (summary dashboard + member list + Print A4 / Share PDF +
///    Previous Settled Reports date-wise at bottom)
/// 2) Member Report (member picker + same Muster / Date-wise selector +
///    member dashboard + bag history with Settled / Pending status + Print/PDF)
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  bool _isMemberTab = false;
  bool _isCustomDateRange = false;
  String? _selectedCycleId;
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  String? _selectedFarmerId;

  DateTime _resolveStart(AppState appState) {
    final cycle = appState.reportAvailableMusterCycles
        .where((c) => c.id == _selectedCycleId)
        .firstOrNull ??
        appState.selectedCycle;
    if (cycle != null) {
      return DateTime(cycle.startDate.year, cycle.startDate.month, cycle.startDate.day);
    }
    return DateTime(appState.currentDate.year, appState.currentDate.month, 1);
  }

  DateTime _resolveEnd(AppState appState) {
    final cycle = appState.reportAvailableMusterCycles
        .where((c) => c.id == _selectedCycleId)
        .firstOrNull ??
        appState.selectedCycle;
    if (cycle != null) {
      return DateTime(cycle.endDate.year, cycle.endDate.month, cycle.endDate.day);
    }
    return appState.currentDate;
  }

  Future<void> _openPeriodPicker(BuildContext context, AppState appState) async {
    final selection = await showReportPeriodPicker(
      context: context,
      cycles: appState.reportAvailableMusterCycles,
      selectedCycleId: _selectedCycleId ?? appState.selectedCycle?.id,
      initialStartDate: _customStartDate ?? _resolveStart(appState),
      initialEndDate: _customEndDate ?? _resolveEnd(appState),
      today: appState.currentDate,
      language: appState.language,
      strings: appState.strings,
      startOnDateRange: _isCustomDateRange,
    );
    if (selection == null || !mounted) return;
    setState(() {
      switch (selection) {
        case MusterCycleSelection(:final cycleId):
          _isCustomDateRange = false;
          _selectedCycleId = cycleId;
        case CustomDateRangeSelection(:final startDate, :final endDate):
          _isCustomDateRange = true;
          _customStartDate = startDate;
          _customEndDate = endDate;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final bagsWord = isMr ? 'बॅग' : 'Bags';

    final cycles = appState.reportAvailableMusterCycles;
    final effectiveCycleId = (_selectedCycleId != null &&
            cycles.any((c) => c.id == _selectedCycleId))
        ? _selectedCycleId
        : (appState.selectedCycle?.id ?? cycles.firstOrNull?.id);
    final effectiveCycle =
        cycles.where((c) => c.id == effectiveCycleId).firstOrNull;
    final effectiveStart = _customStartDate ?? _resolveStart(appState);
    final effectiveEnd = _customEndDate ?? _resolveEnd(appState);

    final report = appState.buildPeriodReport(
      periodType: _isCustomDateRange
          ? ReportPeriodType.customRange
          : ReportPeriodType.muster,
      cycleId: effectiveCycleId,
      startDate: effectiveStart,
      endDate: effectiveEnd,
    );

    final periodLabel = _isCustomDateRange
        ? AppFormatters.formatDateRange(effectiveStart, effectiveEnd, appState.language)
        : (effectiveCycle != null
            ? AppFormatters.formatMusterRange(effectiveCycle, appState.language)
            : '-');

    final farmers = appState.tenantFarmers;
    final selectedFarmerId = (_selectedFarmerId != null &&
            farmers.any((f) => f.id == _selectedFarmerId))
        ? _selectedFarmerId
        : farmers.firstOrNull?.id;

    final dairyCode = appState.activeTenant?.dairyCode.trim() ?? '';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(
          title: strings.reportsTitle,
          trailing: dairyCode.isNotEmpty
              ? StatusPill(
                  key: const Key('reports_dairy_code_badge'),
                  text: isMr ? 'कोड: $dairyCode' : 'Code: $dairyCode',
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                )
              : null,
        ),
        const SizedBox(height: 10),

        // Clean 2-tab pill switcher: All Reports | Member Report
        SegmentedButton<bool>(
          key: const Key('reports_mode_switcher'),
          showSelectedIcon: false,
          segments: [
            ButtonSegment(
              value: false,
              icon: const Icon(Icons.groups_rounded, size: 17),
              label: Text(
                isMr ? 'सर्व अहवाल' : 'All Reports',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment(
              value: true,
              icon: const Icon(Icons.person_rounded, size: 17),
              label: Text(
                isMr ? 'सभासद अहवाल' : 'Member Report',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: {_isMemberTab},
          onSelectionChanged: (sel) => setState(() => _isMemberTab = sel.first),
        ),
        const SizedBox(height: 12),

        // Member selector when in Member Report mode
        if (_isMemberTab) ...[
          SearchableDropdownField<String>(
            key: const Key('reports_member_dropdown'),
            value: selectedFarmerId,
            labelText: isMr ? 'सभासद निवडा' : 'Select Member',
            prefixIcon: const Icon(Icons.person_search_rounded),
            searchHintText: strings.searchMemberOrIdHint,
            noResultsText: strings.noSearchResultsText,
            items: farmers.map((f) {
              final name = isMr ? f.marathiName : f.name;
              return SearchableDropdownItem(
                value: f.id,
                label: '${f.cattleGroupCode} • $name',
                subtitle: f.phone,
                searchText: '${f.cattleGroupCode} ${f.name} ${f.marathiName} ${f.phone}',
              );
            }).toList(),
            onChanged: (v) => setState(() => _selectedFarmerId = v),
          ),
          const SizedBox(height: 10),
        ],

        // Unified Muster / Date-wise selector
        InkWell(
          key: const Key('reports_unified_period_btn'),
          borderRadius: BorderRadius.circular(14),
          onTap: () => _openPeriodPicker(context, appState),
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: _isCustomDateRange
                  ? (isMr ? 'तारीख निवड' : 'Date Range')
                  : strings.selectMusterCycle,
              prefixIcon: Icon(
                _isCustomDateRange
                    ? Icons.date_range_rounded
                    : Icons.calendar_month_rounded,
                size: 20,
              ),
              suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
              isDense: true,
            ),
            child: Text(
              periodLabel,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),

        if (!_isMemberTab)
          ..._buildAllReportsBody(
            context,
            appState: appState,
            report: report,
            isMr: isMr,
            bagsWord: bagsWord,
            scheme: scheme,
            theme: theme,
          )
        else
          ..._buildMemberReportBody(
            context,
            appState: appState,
            report: report,
            farmerId: selectedFarmerId,
            periodLabel: periodLabel,
            isMr: isMr,
            bagsWord: bagsWord,
            scheme: scheme,
            theme: theme,
          ),
      ],
    );
  }

  List<Widget> _buildAllReportsBody(
    BuildContext context, {
    required AppState appState,
    required PeriodReportData report,
    required bool isMr,
    required String bagsWord,
    required ColorScheme scheme,
    required ThemeData theme,
  }) {
    final totalBags = report.memberRows.fold<double>(
      0.0,
      (s, r) => s + r.issueEntries.fold<double>(0.0, (a, e) => a + e.quantity),
    );
    final settledRecords = appState.tenantSettlementRecords;

    return [
      // Simple Summary Dashboard
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'एकूण बॅग' : 'Total Bags',
                      value: '${AppFormatters.formatQty(totalBags)} $bagsWord',
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'एकूण जमा' : 'Total Paid',
                      value: AppFormatters.formatInr(report.totalPaymentsAmount),
                      color: scheme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'एकूण खाद्य रक्कम' : 'Feed Amount',
                      value: AppFormatters.formatInr(report.totalFeedAmount),
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'बाकी रक्कम' : 'Remaining',
                      value: AppFormatters.formatInr(report.totalPendingBalance),
                      color: report.totalPendingBalance > 0.01
                          ? scheme.error
                          : scheme.secondary,
                    ),
                  ),
                ],
              ),
              if (report.totalOpeningBalance > 0.01) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${isMr ? 'मागील बाकी (Opening)' : 'Opening Carry Forward'}: ${AppFormatters.formatInr(report.totalOpeningBalance)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('reports_all_print_btn'),
              onPressed: () => PdfReportService.printGroupReport(
                tenant: appState.activeTenant,
                report: report,
                language: appState.language,
                strings: appState.strings,
                layout: ReportPrintLayout.a4Portrait,
              ),
              icon: const Icon(Icons.print_rounded, size: 18),
              label: Text(isMr ? 'प्रिंट (A4)' : 'Print A4'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              key: const Key('reports_all_share_pdf_btn'),
              onPressed: () => PdfReportService.shareGroupReportPdf(
                tenant: appState.activeTenant,
                report: report,
                language: appState.language,
                strings: appState.strings,
              ),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: Text(isMr ? 'PDF शेअर करा' : 'Share PDF'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      SectionHeader(
        title: isMr
            ? 'सभासद यादी (${report.memberRows.length})'
            : 'Members (${report.memberRows.length})',
      ),
      const SizedBox(height: 8),
      if (report.memberRows.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Text(
                isMr ? 'कोणतीही नोंद उपलब्ध नाही.' : 'No entries found.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        )
      else
        for (final row in report.memberRows) ...[
          Builder(
            builder: (_) {
              final memberBags = row.issueEntries.fold<double>(
                0.0,
                (s, e) => s + e.quantity,
              );
              final name = isMr ? row.farmer.marathiName : row.farmer.name;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${row.farmer.cattleGroupCode} • $name${row.farmer.isDeleted ? (isMr ? ' (हटवलेले)' : ' (Archived)') : ''}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                '${isMr ? 'बॅग' : 'Bags'}: ${AppFormatters.formatQty(memberBags)} • ${isMr ? 'जमा' : 'Paid'}: ${AppFormatters.formatInr(row.paymentsAmount)}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              isMr ? 'बाकी' : 'Remaining',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                            Text(
                              AppFormatters.formatInr(row.pendingBalance),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: row.pendingBalance > 0.01
                                    ? scheme.error
                                    : scheme.secondary,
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
        ],

      const SizedBox(height: 18),
      SectionHeader(
        title: isMr ? 'पूर्वीचे सेटल केलेले अहवाल' : 'Previous Settled Reports',
      ),
      const SizedBox(height: 8),
      if (settledRecords.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Center(
              child: Text(
                isMr
                    ? 'अजून कोणताही मस्टर अहवाल जतन केलेला नाही.'
                    : 'No settled muster reports saved yet.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        )
      else
        for (final rec in settledRecords) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              key: Key('previous_report_${rec.id}'),
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: ListTile(
                onTap: () => showMusterSettlementPreviewDialog(
                  context,
                  previewRecord: rec,
                  readOnlySavedReport: true,
                ),
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.secondaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    Icons.verified_rounded,
                    color: scheme.secondary,
                    size: 18,
                  ),
                ),
                title: Text(
                  rec.periodLabel,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  '${DateFormat('dd MMM yyyy, hh:mm a').format(rec.settledAt.toLocal())}\n${isMr ? 'कपात' : 'Cut'}: ${AppFormatters.formatQty(rec.totalCutBags)} $bagsWord (${AppFormatters.formatInr(rec.totalCutAmount)}) • ${isMr ? 'बाकी' : 'Pend'}: ${AppFormatters.formatInr(rec.totalPendingAmount)}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
              ),
            ),
          ),
        ],
    ];
  }

  List<Widget> _buildMemberReportBody(
    BuildContext context, {
    required AppState appState,
    required PeriodReportData report,
    required String? farmerId,
    required String periodLabel,
    required bool isMr,
    required String bagsWord,
    required ColorScheme scheme,
    required ThemeData theme,
  }) {
    if (farmerId == null) {
      return [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(22),
            child: Center(
              child: Text(
                isMr ? 'कृपया आधी सभासद जोडा.' : 'Add a member first.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        ),
      ];
    }

    final row = report.memberRows
        .where((r) => r.farmer.id == farmerId)
        .firstOrNull;
    if (row == null) return const [];

    final entries = row.issueEntries;
    final totalBags = entries.fold<double>(0.0, (s, e) => s + e.quantity);
    final settledBags = entries.fold<double>(0.0, (s, e) => s + e.settledQty);
    final pendingBags = (totalBags - settledBags).clamp(0.0, totalBags);

    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'एकूण बॅग' : 'Total Bags',
                      value: '${AppFormatters.formatQty(totalBags)} $bagsWord',
                      color: scheme.primary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'सेटल बॅग' : 'Settled',
                      value: '${AppFormatters.formatQty(settledBags)} $bagsWord',
                      color: scheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'बाकी बॅग' : 'Pending',
                      value: '${AppFormatters.formatQty(pendingBags)} $bagsWord',
                      color: pendingBags > 0.01
                          ? scheme.error
                          : scheme.secondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'जमा रक्कम' : 'Total Paid',
                      value: AppFormatters.formatInr(row.paymentsAmount),
                      color: scheme.secondary,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ReportMetric(
                      label: isMr ? 'बाकी रक्कम' : 'Remaining',
                      value: AppFormatters.formatInr(row.pendingBalance),
                      color: row.pendingBalance > 0.01
                          ? scheme.error
                          : scheme.secondary,
                    ),
                  ),
                ],
              ),
              if (row.openingBalance > 0.01) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    '${isMr ? 'मागील बाकी (Opening)' : 'Opening Carry Forward'}: ${AppFormatters.formatInr(row.openingBalance)}',
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              key: const Key('reports_member_print_btn'),
              onPressed: () => PdfReportService.printMemberReportPdf(
                tenant: appState.activeTenant,
                farmer: row.farmer,
                periodLabel: periodLabel,
                entries: entries,
                totalPaid: row.paymentsAmount,
                remainingBalance: row.pendingBalance,
              ),
              icon: const Icon(Icons.print_rounded, size: 18),
              label: Text(isMr ? 'प्रिंट (A4)' : 'Print A4'),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: FilledButton.icon(
              key: const Key('reports_member_share_pdf_btn'),
              onPressed: () => PdfReportService.shareMemberReportPdf(
                tenant: appState.activeTenant,
                farmer: row.farmer,
                periodLabel: periodLabel,
                entries: entries,
                totalPaid: row.paymentsAmount,
                remainingBalance: row.pendingBalance,
              ),
              icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
              label: Text(isMr ? 'PDF शेअर करा' : 'Share PDF'),
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      SectionHeader(
        title: isMr
            ? 'बॅग इतिहास (${entries.length})'
            : 'Bag History (${entries.length})',
      ),
      const SizedBox(height: 8),
      if (entries.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Center(
              child: Text(
                isMr ? 'या कालावधीत बॅग घेतलेल्या नाहीत.' : 'No bags taken in this period.',
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
        )
      else
        for (final entry in entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isMr ? entry.feedNameMr : entry.feedNameEn,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            '${AppFormatters.formatDate(entry.issuedDate, appState.language)} • ${AppFormatters.formatQty(entry.quantity)} $bagsWord × ${AppFormatters.formatInr(entry.unitPrice)}',
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          AppFormatters.formatInr(entry.totalCost),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        StatusPill(
                          text: entry.isFullySettled
                              ? (isMr ? 'सेटल' : 'Settled')
                              : (entry.isPartiallySettled
                                  ? '${AppFormatters.formatQty(entry.settledQty)}/${AppFormatters.formatQty(entry.quantity)} ${isMr ? 'सेटल' : 'Settled'}'
                                  : (isMr ? 'बाकी' : 'Pending')),
                          backgroundColor: entry.isFullySettled
                              ? scheme.secondaryContainer
                              : (entry.isPartiallySettled
                                  ? scheme.primaryContainer
                                  : scheme.errorContainer),
                          foregroundColor: entry.isFullySettled
                              ? scheme.onSecondaryContainer
                              : (entry.isPartiallySettled
                                  ? scheme.onPrimaryContainer
                                  : scheme.onErrorContainer),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
    ];
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.2)),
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
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: theme.textTheme.titleSmall?.copyWith(
                color: color,
                fontWeight: FontWeight.w800,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

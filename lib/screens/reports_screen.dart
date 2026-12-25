import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';
import '../services/pdf_report_service.dart';
import '../services/print_helper.dart';
import '../services/share_service.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  ReportPeriodType _periodType = ReportPeriodType.muster;
  String? _selectedCycleId;
  DateTime? _selectedMonth;
  int? _selectedYear;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;

    final cycles = appState.reportAvailableMusterCycles;
    final months = appState.reportAvailableMonths;
    final years = appState.reportAvailableYears;

    final effectiveCycleId = (_selectedCycleId != null &&
            cycles.any((c) => c.id == _selectedCycleId))
        ? _selectedCycleId
        : (appState.selectedCycle?.id ?? cycles.firstOrNull?.id);

    final effectiveMonth = (_selectedMonth != null
            ? months
                .where(
                  (m) =>
                      m.year == _selectedMonth!.year &&
                      m.month == _selectedMonth!.month,
                )
                .firstOrNull
            : null) ??
        months.firstOrNull;

    final effectiveYear =
        (_selectedYear != null && years.contains(_selectedYear))
            ? _selectedYear
            : years.firstOrNull;

    final report = appState.buildPeriodReport(
      periodType: _periodType,
      cycleId: effectiveCycleId,
      month: effectiveMonth,
      year: effectiveYear,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionHeader(title: strings.reportsTitle),
        const SizedBox(height: 10),
        SegmentedButton<ReportPeriodType>(
          showSelectedIcon: false,
          segments: [
            ButtonSegment<ReportPeriodType>(
              value: ReportPeriodType.muster,
              label: Text(
                strings.reportTypeMuster,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment<ReportPeriodType>(
              value: ReportPeriodType.month,
              label: Text(
                strings.reportTypeMonth,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            ButtonSegment<ReportPeriodType>(
              value: ReportPeriodType.year,
              label: Text(
                strings.reportTypeYear,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
          selected: {_periodType},
          onSelectionChanged: (sel) {
            final next = sel.first;
            setState(() => _periodType = next);
            if (next != ReportPeriodType.muster) {
              appState.loadMoreFeedIssues();
              appState.loadMorePayments();
              appState.loadMoreMusterCycles();
            }
          },
        ),
        const SizedBox(height: 12),
        if (_periodType == ReportPeriodType.muster && cycles.isNotEmpty)
          SearchableDropdownField<String>(
            value: effectiveCycleId,
            labelText: strings.selectMusterCycle,
            prefixIcon: const Icon(Icons.calendar_month_outlined),
            searchHintText: strings.searchDropdownHint,
            noResultsText: strings.noSearchResultsText,
            items: cycles.map((c) {
              final label = AppFormatters.formatMusterRange(c, appState.language);
              final status = strings.musterStatusLabel(c.status);
              return SearchableDropdownItem(
                value: c.id,
                label: '$label ($status)',
              );
            }).toList(),
            onChanged: (val) {
              setState(() => _selectedCycleId = val);
              appState.loadMoreFeedIssues();
              appState.loadMorePayments();
            },
          )
        else if (_periodType == ReportPeriodType.month && months.isNotEmpty)
          SearchableDropdownField<DateTime>(
            value: effectiveMonth,
            labelText: strings.selectMonthLabel,
            prefixIcon: const Icon(Icons.date_range_outlined),
            searchHintText: strings.searchDropdownHint,
            noResultsText: strings.noSearchResultsText,
            items: months.map((m) {
              return SearchableDropdownItem(
                value: m,
                label: AppFormatters.formatMonthYear(m, appState.language),
              );
            }).toList(),
            onChanged: (val) => setState(() => _selectedMonth = val),
          )
        else if (_periodType == ReportPeriodType.year && years.isNotEmpty)
          SearchableDropdownField<int>(
            value: effectiveYear,
            labelText: strings.selectYearLabel,
            prefixIcon: const Icon(Icons.calendar_today_outlined),
            searchHintText: strings.searchDropdownHint,
            noResultsText: strings.noSearchResultsText,
            items: years.map((y) {
              return SearchableDropdownItem(
                value: y,
                label: '$y',
              );
            }).toList(),
            onChanged: (val) => setState(() => _selectedYear = val),
          ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton.tonalIcon(
                key: const Key('view_print_report_btn'),
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ReportPreviewScreen(report: report),
                    ),
                  );
                },
                icon: const Icon(Icons.print_rounded, size: 18),
                label: Text(
                  strings.viewPrintReportBtn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton.icon(
                key: const Key('share_pdf_whatsapp_btn'),
                onPressed: () => _shareReportPdf(context, report),
                icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                label: Text(
                  strings.sharePdfWhatsAppBtn,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        if (report.memberRows.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                strings.noMembersYet,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          )
        else
          _GroupReportSheet(
            tenant: appState.activeTenant,
            report: report,
            language: appState.language,
            strings: strings,
          ),
      ],
    );
  }

  Future<void> _shareReportPdf(
    BuildContext context,
    PeriodReportData report,
  ) async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final ok = await PdfReportService.shareGroupReportPdf(
      tenant: appState.activeTenant,
      report: report,
      language: appState.language,
      strings: strings,
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.whatsappUnavailableToast)),
      );
    }
  }
}

class ReportPreviewScreen extends StatelessWidget {
  const ReportPreviewScreen({super.key, required this.report});

  final PeriodReportData report;

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final tenant = appState.activeTenant;
    final reportText = ShareService.buildPeriodReportText(
      tenant: tenant,
      report: report,
      language: appState.language,
      strings: strings,
    );

    Future<void> handlePrint() async {
      final printed = await PdfReportService.printGroupReport(
        tenant: tenant,
        report: report,
        language: appState.language,
        strings: strings,
      );
      if (!printed) {
        final browserPrinted = triggerBrowserPrint();
        if (!browserPrinted) {
          await Clipboard.setData(ClipboardData(text: reportText));
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(strings.reportCopiedToast)),
            );
          }
        }
      }
    }

    Future<void> handleSharePdf() async {
      final ok = await PdfReportService.shareGroupReportPdf(
        tenant: tenant,
        report: report,
        language: appState.language,
        strings: strings,
      );
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.whatsappUnavailableToast)),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.reportPreviewTitle),
        actions: [
          IconButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: reportText));
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(strings.reportCopiedToast)),
                );
              }
            },
            tooltip: strings.copyReportBtn,
            icon: const Icon(Icons.copy_rounded),
          ),
          IconButton(
            onPressed: handlePrint,
            tooltip: strings.printReportBtn,
            icon: const Icon(Icons.print_rounded),
          ),
          IconButton(
            onPressed: handleSharePdf,
            tooltip: strings.sharePdfWhatsAppBtn,
            icon: const Icon(Icons.picture_as_pdf_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _GroupReportSheet(
            tenant: tenant,
            report: report,
            language: appState.language,
            strings: strings,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: handlePrint,
                  icon: const Icon(Icons.print_rounded, size: 18),
                  label: Text(strings.printReportBtn),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.icon(
                  onPressed: handleSharePdf,
                  icon: const Icon(Icons.picture_as_pdf_rounded, size: 18),
                  label: Text(strings.sharePdfWhatsAppBtn),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GroupReportSheet extends StatelessWidget {
  const _GroupReportSheet({
    required this.tenant,
    required this.report,
    required this.language,
    required this.strings,
  });

  final DairyTenant? tenant;
  final PeriodReportData report;
  final AppLanguage language;
  final AppStrings strings;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dairyName = tenant == null
        ? strings.appTitle
        : (language == AppLanguage.marathi ? tenant!.marathiName : tenant!.name);
    final locationText = tenant != null && tenant!.location.isNotEmpty
        ? '${tenant!.location} • ${strings.reportHeaderSubtitle}'
        : strings.reportHeaderSubtitle;

    final totalMembers = report.memberRows.length;
    final isMilkBillOnly = tenant?.paymentCollectionMode ==
        DairyPaymentCollectionMode.milkBillDeduction;
    final paidMembers =
        report.memberRows.where((r) => r.pendingBalance <= 0).length;
    final pendingMembers = totalMembers - paidMembers;
    final totalBags = report.memberRows.fold<double>(
      0.0,
      (sum, row) =>
          sum + row.issueEntries.fold<double>(0.0, (s, e) => s + e.quantity),
    );

    final periodTypeHeading = switch (report.periodType) {
      ReportPeriodType.muster => strings.reportTypeMuster.toUpperCase(),
      ReportPeriodType.month => strings.reportTypeMonth.toUpperCase(),
      ReportPeriodType.year => strings.reportTypeYear.toUpperCase(),
    };

    const greenFg = Color(0xFF1B5E20);
    const greenBg = Color(0xFFE8F5E9);
    const redFg = Color(0xFFB71C1C);
    const redBg = Color(0xFFFFEBEE);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Top branded header matching reference format
            Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.currency_rupee_rounded,
                        color: scheme.onPrimary,
                        size: 16,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        dairyName,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  locationText,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    '$periodTypeHeading — ${report.periodLabel}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: scheme.onPrimaryContainer,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                const SizedBox(height: 12),
                Divider(height: 1, thickness: 1.5, color: scheme.primary),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              '${strings.financialPerformanceSummaryTitle} (${report.periodLabel})',
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth >= 600;
                final cards = [
                  _ReportKpiBox(
                    title: strings.colOpeningCf,
                    value: AppFormatters.formatInr(report.totalOpeningBalance),
                    valueColor: scheme.primary,
                  ),
                  _ReportKpiBox(
                    title: strings.totalFeedIssued.toUpperCase(),
                    value: AppFormatters.formatInr(report.totalFeedAmount),
                    subtitle:
                        '${strings.totalBagsLabel}: ${AppFormatters.formatQty(totalBags)}',
                    valueColor: scheme.onSurface,
                  ),
                  if (!isMilkBillOnly)
                    _ReportKpiBox(
                      title: strings.paymentsReceived.toUpperCase(),
                      value: AppFormatters.formatInr(report.totalPaymentsAmount),
                      valueColor: greenFg,
                    ),
                  _ReportKpiBox(
                    title: strings.colPendingCf,
                    value: AppFormatters.formatInr(report.totalPendingBalance),
                    valueColor:
                        report.totalPendingBalance > 0 ? redFg : greenFg,
                    background:
                        report.totalPendingBalance > 0 ? redBg : greenBg,
                  ),
                ];

                if (isWide || cards.length == 3) {
                  return Row(
                    children: [
                      for (var i = 0; i < cards.length; i++) ...[
                        Expanded(child: cards[i]),
                        if (i + 1 < cards.length) const SizedBox(width: 8),
                      ],
                    ],
                  );
                }
                return Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: cards[0]),
                        const SizedBox(width: 8),
                        Expanded(child: cards[1]),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(child: cards[2]),
                        const SizedBox(width: 8),
                        Expanded(child: cards[3]),
                      ],
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              child: Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text(
                    '${strings.navMembers}: $totalMembers',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  if (!isMilkBillOnly) ...[
                    Text(
                      '${strings.paidMembersLabel}: $paidMembers',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: greenFg,
                          ),
                    ),
                    Text(
                      '${strings.pendingMembersLabel}: $pendingMembers',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: redFg,
                          ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    '${strings.feedRegisterTitle} (${report.periodLabel})',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                Text(
                  '${strings.totalRecordsLabel}: $totalMembers',
                  style: Theme.of(context)
                      .textTheme
                      .bodySmall
                      ?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowColor: WidgetStatePropertyAll(
                  scheme.surfaceContainerLow,
                ),
                border: TableBorder.all(
                  color: scheme.outlineVariant.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(8),
                ),
                columnSpacing: 16,
                horizontalMargin: 12,
                columns: [
                  DataColumn(label: Text(strings.colSrNo)),
                  DataColumn(label: Text(strings.colMemberName)),
                  DataColumn(label: Text(strings.colOpeningCf), numeric: true),
                  DataColumn(label: Text(strings.colBagsQty), numeric: true),
                  DataColumn(label: Text(strings.colFeedAmount), numeric: true),
                  if (!isMilkBillOnly) ...[
                    DataColumn(label: Text(strings.colPaidAmount), numeric: true),
                    DataColumn(label: Text(strings.colPaymentDate)),
                  ],
                  DataColumn(label: Text(strings.colPendingCf), numeric: true),
                  if (!isMilkBillOnly)
                    DataColumn(label: Text(strings.colStatus)),
                ],
                rows: [
                  ...report.memberRows.asMap().entries.map((entry) {
                    final idx = entry.key + 1;
                    final row = entry.value;
                    final memberName = language == AppLanguage.marathi
                        ? row.farmer.marathiName
                        : row.farmer.name;
                    final qty = row.issueEntries.fold<double>(
                      0.0,
                      (s, e) => s + e.quantity,
                    );
                    final lastPaymentDate = row.paymentRecords.isEmpty
                        ? '-'
                        : AppFormatters.formatDate(
                            row.paymentRecords.first.paymentDate,
                            language,
                          );
                    final isPaid = row.pendingBalance <= 0;

                    return DataRow(
                      cells: [
                        DataCell(Text('$idx')),
                        DataCell(
                          Text(
                            '$memberName (${row.farmer.cattleGroupCode})',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        DataCell(
                          Text(AppFormatters.formatInr(row.openingBalance)),
                        ),
                        DataCell(
                          Text(qty > 0 ? AppFormatters.formatQty(qty) : '-'),
                        ),
                        DataCell(
                          Text(
                            AppFormatters.formatInr(row.feedAmount),
                            style: TextStyle(
                              color: scheme.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (!isMilkBillOnly) ...[
                          DataCell(
                            Text(
                              AppFormatters.formatInr(row.paymentsAmount),
                              style: const TextStyle(
                                color: greenFg,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          DataCell(Text(lastPaymentDate)),
                        ],
                        DataCell(
                          Text(
                            AppFormatters.formatInr(row.pendingBalance),
                            style: TextStyle(
                              color: isPaid ? greenFg : redFg,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        if (!isMilkBillOnly)
                          DataCell(
                            StatusPill(
                              text: isPaid
                                  ? strings.statusPaidBadge
                                  : strings.statusPendingBadge,
                              backgroundColor: isPaid ? greenBg : redBg,
                              foregroundColor: isPaid ? greenFg : redFg,
                            ),
                          ),
                      ],
                    );
                  }),
                  DataRow(
                    color: WidgetStatePropertyAll(
                      scheme.surfaceContainerHighest.withValues(alpha: 0.45),
                    ),
                    cells: [
                      const DataCell(Text('')),
                      DataCell(
                        Text(
                          '${strings.grandTotalLabel} ($totalMembers)',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataCell(
                        Text(
                          AppFormatters.formatInr(report.totalOpeningBalance),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataCell(
                        Text(
                          AppFormatters.formatQty(totalBags),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                      DataCell(
                        Text(
                          AppFormatters.formatInr(report.totalFeedAmount),
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                      if (!isMilkBillOnly) ...[
                        DataCell(
                          Text(
                            AppFormatters.formatInr(report.totalPaymentsAmount),
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: greenFg,
                            ),
                          ),
                        ),
                        const DataCell(Text('')),
                      ],
                      DataCell(
                        Text(
                          AppFormatters.formatInr(report.totalPendingBalance),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: redFg,
                          ),
                        ),
                      ),
                      if (!isMilkBillOnly)
                        DataCell(
                        Text(
                          '$paidMembers ${strings.paidMembersLabel}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReportKpiBox extends StatelessWidget {
  const _ReportKpiBox({
    required this.title,
    required this.value,
    required this.valueColor,
    this.subtitle,
    this.background,
  });

  final String title;
  final String value;
  final String? subtitle;
  final Color valueColor;
  final Color? background;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background ?? scheme.surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  color: valueColor,
                  fontWeight: FontWeight.bold,
                ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ],
      ),
    );
  }
}

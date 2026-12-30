import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';
import '../theme/app_theme.dart';
import 'pdf_share_helper.dart';

enum ReportPrintLayout { auto, thermal80mm, a4Landscape, a4Portrait }

class PdfReportService {
  static const double _thermalWidthThresholdPt = 105 * PdfPageFormat.mm;
  static const PdfPageFormat thermal80mmFormat = PdfPageFormat(
    72.1 * PdfPageFormat.mm,
    297 * PdfPageFormat.mm,
    marginAll: 4 * PdfPageFormat.mm,
  );

  /// Returns true when the given layout/page format should render a thermal receipt.
  static bool shouldUseThermalLayout({
    required ReportPrintLayout layout,
    PdfPageFormat? pageFormat,
  }) {
    if (layout == ReportPrintLayout.thermal80mm) return true;
    if (layout == ReportPrintLayout.auto &&
        pageFormat != null &&
        pageFormat.width <= _thermalWidthThresholdPt) {
      return true;
    }
    return false;
  }

  /// Resolves the target `PdfPageFormat` for printing or PDF export.
  static PdfPageFormat resolvePageFormat({
    required ReportPrintLayout layout,
    PdfPageFormat? printerFormat,
  }) {
    return switch (layout) {
      ReportPrintLayout.thermal80mm => thermal80mmFormat,
      ReportPrintLayout.a4Portrait => PdfPageFormat.a4,
      ReportPrintLayout.a4Landscape => PdfPageFormat.a4.landscape,
      ReportPrintLayout.auto => printerFormat ?? PdfPageFormat.a4.landscape,
    };
  }

  static String _pdfMoney(double amount) {
    final rounded = amount.round();
    return 'Rs. ${NumberFormat('#,##,##0', 'en_IN').format(rounded)}';
  }

  static String _pdfAscii(String text) =>
      text.replaceAll('–', '-').replaceAll('—', '-');

  static String _pdfReportBannerTitle(PeriodReportData report) {
    final prefix = switch (report.periodType) {
      ReportPeriodType.muster => 'MUSTER FEED REPORT',
      ReportPeriodType.month => 'MONTHLY FEED REPORT',
      ReportPeriodType.year => 'YEARLY FEED REPORT',
      ReportPeriodType.customRange => 'DATE RANGE FEED REPORT',
    };
    return '$prefix - ${_pdfAscii(report.periodLabel).toUpperCase()}';
  }

  static String _safeFilename(PeriodReportData report) {
    final slug = report.periodLabel
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return 'dairy_feed_report_${slug.isEmpty ? 'period' : slug}.pdf';
  }

  static Future<Uint8List> buildGroupReportPdf({
    required DairyTenant? tenant,
    required PeriodReportData report,
    required AppLanguage language,
    required AppStrings strings,
    PdfPageFormat? pageFormat,
    ReportPrintLayout layout = ReportPrintLayout.auto,
  }) async {
    final useThermal = shouldUseThermalLayout(
      layout: layout,
      pageFormat: pageFormat,
    );
    if (useThermal) {
      return _buildThermalReportPdf(
        tenant: tenant,
        report: report,
        strings: strings,
        pageFormat: pageFormat,
      );
    }

    final resolvedFormat = resolvePageFormat(
      layout: layout,
      printerFormat: pageFormat,
    );
    final isPortrait = resolvedFormat.height > resolvedFormat.width;

    final doc = pw.Document();
    final palette = AppTheme.palette();
    final accent = PdfColor.fromHex(palette.pdfHexPrimary);
    final accentSoft = PdfColor.fromHex(palette.pdfHexSoft);
    final greenBg = PdfColor.fromHex('#E8F5E9');
    final greenFg = PdfColor.fromHex('#1B5E20');
    final redBg = PdfColor.fromHex('#FFEBEE');
    final redFg = PdfColor.fromHex('#B71C1C');
    final border = PdfColor.fromHex('#E2E8F0');
    final muted = PdfColor.fromHex('#64748B');

    final dairyName = tenant?.name ?? strings.appTitle;
    final dairyCode = _pdfAscii(tenant?.dairyCode.trim() ?? '');
    final locationPart =
        tenant != null && tenant.location.isNotEmpty ? tenant.location : '';
    final subtitleParts = <String>[
      if (dairyCode.isNotEmpty) 'Code: $dairyCode',
      if (locationPart.isNotEmpty) locationPart,
      'Dairy Feed Management',
    ];
    final subtitle = subtitleParts.join(' | ');

    final totalMembers = report.memberRows.length;
    final isMilkBillOnly = tenant?.paymentCollectionMode ==
        DairyPaymentCollectionMode.milkBillDeduction;
    final paidMembers =
        report.memberRows.where((r) => r.pendingBalance <= 0.01).length;
    final pendingMembers = totalMembers - paidMembers;
    final totalBags = report.memberRows.fold<double>(
      0.0,
      (sum, row) =>
          sum + row.issueEntries.fold<double>(0.0, (s, e) => s + e.quantity),
    );

    doc.addPage(
      pw.MultiPage(
        pageFormat: resolvedFormat,
        margin: pw.EdgeInsets.all(isPortrait ? 18 : 24),
        build: (context) => [
          // Header matching reference style
          pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.center,
            children: [
              pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.center,
                children: [
                  pw.Container(
                    width: 24,
                    height: 24,
                    alignment: pw.Alignment.center,
                    decoration: pw.BoxDecoration(
                      color: accent,
                      borderRadius: pw.BorderRadius.circular(6),
                    ),
                    child: pw.Text(
                      'Rs',
                      style: pw.TextStyle(
                        color: PdfColors.white,
                        fontSize: 10,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                  ),
                  pw.SizedBox(width: 8),
                  pw.Text(
                    dairyName,
                    style: pw.TextStyle(
                      color: accent,
                      fontSize: 18,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                ],
              ),
              pw.SizedBox(height: 3),
              pw.Text(
                subtitle,
                style: pw.TextStyle(color: muted, fontSize: 9),
              ),
              pw.SizedBox(height: 6),
              pw.Container(
                padding: const pw.EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: pw.BoxDecoration(
                  color: accentSoft,
                  borderRadius: pw.BorderRadius.circular(12),
                ),
                child: pw.Text(
                  _pdfReportBannerTitle(report),
                  style: pw.TextStyle(
                    color: accent,
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(height: 10),
              pw.Container(height: 1.5, color: accent),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            '1. FINANCIAL PERFORMANCE SUMMARY (${_pdfAscii(report.periodLabel).toUpperCase()})',
            style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              _pdfKpiCard(
                title: 'OPENING C/F',
                value: _pdfMoney(report.totalOpeningBalance),
                subtitle: 'Carried forward balance',
                valueColor: accent,
                border: border,
                muted: muted,
              ),
              pw.SizedBox(width: 8),
              _pdfKpiCard(
                title: 'TOTAL FEED ISSUED',
                value: _pdfMoney(report.totalFeedAmount),
                subtitle: 'Total Bags: ${AppFormatters.formatQty(totalBags)}',
                valueColor: PdfColors.black,
                border: border,
                muted: muted,
              ),
              if (!isMilkBillOnly) ...[
                pw.SizedBox(width: 8),
                _pdfKpiCard(
                  title: 'PAYMENTS RECEIVED',
                  value: _pdfMoney(report.totalPaymentsAmount),
                  subtitle: 'Collected in period',
                  valueColor: greenFg,
                  border: border,
                  muted: muted,
                ),
              ],
              pw.SizedBox(width: 8),
              _pdfKpiCard(
                title: 'NET PENDING / C/F',
                value: _pdfMoney(report.totalPendingBalance),
                subtitle: 'Outstanding feed balance',
                valueColor:
                    report.totalPendingBalance > 0.01 ? redFg : greenFg,
                background:
                    report.totalPendingBalance > 0.01 ? redBg : greenBg,
                border: border,
                muted: muted,
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Container(
            padding: const pw.EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromHex('#F8FAFC'),
              border: pw.Border.all(color: border),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              children: [
                pw.Text(
                  'Active Members: $totalMembers',
                  style: pw.TextStyle(
                    fontSize: 9,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (!isMilkBillOnly) ...[
                  pw.SizedBox(width: 16),
                  pw.Text(
                    'Paid Members: $paidMembers',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: greenFg,
                    ),
                  ),
                  pw.SizedBox(width: 16),
                  pw.Text(
                    'Pending Members: $pendingMembers',
                    style: pw.TextStyle(
                      fontSize: 9,
                      fontWeight: pw.FontWeight.bold,
                      color: redFg,
                    ),
                  ),
                ],
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text(
                '2. FEED REGISTER (${_pdfAscii(report.periodLabel).toUpperCase()})',
                style: pw.TextStyle(
                  fontSize: 10,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.Text(
                'Total Records: $totalMembers',
                style: pw.TextStyle(fontSize: 9, color: muted),
              ),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.6),
            columnWidths: isMilkBillOnly
                ? const {
                    0: pw.FixedColumnWidth(26),
                    1: pw.FlexColumnWidth(2.6),
                    2: pw.FlexColumnWidth(1.4),
                    3: pw.FlexColumnWidth(1.1),
                    4: pw.FlexColumnWidth(1.4),
                    5: pw.FlexColumnWidth(1.4),
                  }
                : const {
                    0: pw.FixedColumnWidth(26),
                    1: pw.FlexColumnWidth(2.4),
                    2: pw.FlexColumnWidth(1.3),
                    3: pw.FlexColumnWidth(1.0),
                    4: pw.FlexColumnWidth(1.3),
                    5: pw.FlexColumnWidth(1.3),
                    6: pw.FlexColumnWidth(1.2),
                    7: pw.FlexColumnWidth(1.3),
                    8: pw.FixedColumnWidth(58),
                  },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F8FAFC')),
                children: [
                  _th('#', muted),
                  _th('MEMBER NAME', muted),
                  _th('OPENING C/F', muted, alignRight: true),
                  _th('BAGS / QTY', muted, alignRight: true),
                  _th('FEED AMOUNT', muted, alignRight: true),
                  if (!isMilkBillOnly) ...[
                    _th('PAID AMOUNT', muted, alignRight: true),
                    _th('PAYMENT DATE', muted, alignRight: true),
                  ],
                  _th('PENDING / C/F', muted, alignRight: true),
                  if (!isMilkBillOnly) _th('STATUS', muted, alignCenter: true),
                ],
              ),
              ...report.memberRows.asMap().entries.map((entry) {
                final idx = entry.key + 1;
                final row = entry.value;
                final qty = row.issueEntries.fold<double>(
                  0.0,
                  (s, e) => s + e.quantity,
                );
                final lastPay = row.paymentRecords.isEmpty
                    ? '-'
                    : DateFormat('dd MMM yyyy')
                        .format(row.paymentRecords.first.paymentDate);
                final isPaid = row.pendingBalance <= 0.01;
                return pw.TableRow(
                  children: [
                    _td('$idx'),
                    _td(
                      '${row.farmer.name} (${row.farmer.cattleGroupCode})',
                      bold: true,
                    ),
                    _td(_pdfMoney(row.openingBalance), alignRight: true),
                    _td(
                      qty > 0 ? AppFormatters.formatQty(qty) : '-',
                      alignRight: true,
                    ),
                    _td(_pdfMoney(row.feedAmount), alignRight: true),
                    if (!isMilkBillOnly) ...[
                      _td(
                        _pdfMoney(row.paymentsAmount),
                        alignRight: true,
                        color: greenFg,
                      ),
                      _td(lastPay, alignRight: true),
                    ],
                    _td(
                      _pdfMoney(row.pendingBalance),
                      alignRight: true,
                      bold: true,
                      color: isPaid ? greenFg : redFg,
                    ),
                    if (!isMilkBillOnly)
                      pw.Container(
                        padding: const pw.EdgeInsets.all(5),
                        alignment: pw.Alignment.center,
                        child: pw.Container(
                          padding: const pw.EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: pw.BoxDecoration(
                            color: isPaid ? greenBg : redBg,
                            borderRadius: pw.BorderRadius.circular(8),
                          ),
                          child: pw.Text(
                            isPaid ? 'PAID' : 'PENDING',
                            style: pw.TextStyle(
                              fontSize: 7,
                              fontWeight: pw.FontWeight.bold,
                              color: isPaid ? greenFg : redFg,
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              }),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: PdfColor.fromHex('#F1F5F9')),
                children: [
                  _td(''),
                  _td('Grand Total ($totalMembers Members)', bold: true),
                  _td(
                    _pdfMoney(report.totalOpeningBalance),
                    alignRight: true,
                    bold: true,
                  ),
                  _td(
                    AppFormatters.formatQty(totalBags),
                    alignRight: true,
                    bold: true,
                  ),
                  _td(
                    _pdfMoney(report.totalFeedAmount),
                    alignRight: true,
                    bold: true,
                    color: accent,
                  ),
                  if (!isMilkBillOnly) ...[
                    _td(
                      _pdfMoney(report.totalPaymentsAmount),
                      alignRight: true,
                      bold: true,
                      color: greenFg,
                    ),
                    _td(''),
                  ],
                  _td(
                    _pdfMoney(report.totalPendingBalance),
                    alignRight: true,
                    bold: true,
                    color: redFg,
                  ),
                  if (!isMilkBillOnly)
                    _td('$paidMembers Paid', alignCenter: true, bold: true),
                ],
              ),
            ],
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _pdfKpiCard({
    required String title,
    required String value,
    required String subtitle,
    required PdfColor valueColor,
    required PdfColor border,
    required PdfColor muted,
    PdfColor? background,
  }) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.all(10),
        decoration: pw.BoxDecoration(
          color: background ?? PdfColors.white,
          border: pw.Border.all(color: border),
          borderRadius: pw.BorderRadius.circular(6),
        ),
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              title,
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: muted,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
                color: valueColor,
              ),
            ),
            pw.SizedBox(height: 2),
            pw.Text(
              subtitle,
              style: pw.TextStyle(fontSize: 7.5, color: muted),
            ),
          ],
        ),
      ),
    );
  }

  static pw.Widget _th(
    String text,
    PdfColor muted, {
    bool alignRight = false,
    bool alignCenter = false,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: alignCenter
            ? pw.TextAlign.center
            : (alignRight ? pw.TextAlign.right : pw.TextAlign.left),
        style: pw.TextStyle(
          fontSize: 7.5,
          fontWeight: pw.FontWeight.bold,
          color: muted,
        ),
      ),
    );
  }

  static pw.Widget _td(
    String text, {
    bool bold = false,
    bool alignRight = false,
    bool alignCenter = false,
    PdfColor? color,
  }) {
    return pw.Padding(
      padding: const pw.EdgeInsets.all(6),
      child: pw.Text(
        text,
        textAlign: alignCenter
            ? pw.TextAlign.center
            : (alignRight ? pw.TextAlign.right : pw.TextAlign.left),
        style: pw.TextStyle(
          fontSize: 8.5,
          fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
          color: color ?? PdfColors.black,
        ),
      ),
    );
  }

  /// Builds a crisp black-and-white 80mm / 58mm thermal receipt PDF (e.g. RETSOL RTP82).
  static Future<Uint8List> _buildThermalReportPdf({
    required DairyTenant? tenant,
    required PeriodReportData report,
    required AppStrings strings,
    PdfPageFormat? pageFormat,
  }) async {
    final doc = pw.Document();
    final width = (pageFormat != null && pageFormat.width > 0)
        ? pageFormat.width.clamp(52 * PdfPageFormat.mm, 80 * PdfPageFormat.mm)
        : thermal80mmFormat.width;
    final height = (pageFormat != null &&
            pageFormat.height.isFinite &&
            pageFormat.height >= 120 * PdfPageFormat.mm)
        ? pageFormat.height
        : 297 * PdfPageFormat.mm;
    final format = PdfPageFormat(
      width,
      height,
      marginLeft: 3.5 * PdfPageFormat.mm,
      marginRight: 3.5 * PdfPageFormat.mm,
      marginTop: 5 * PdfPageFormat.mm,
      marginBottom: 6 * PdfPageFormat.mm,
    );

    final dairyName = _pdfAscii(tenant?.name ?? strings.appTitle);
    final dairyCode = _pdfAscii(tenant?.dairyCode.trim() ?? '');
    final location = _pdfAscii(tenant?.location ?? '');
    final totalMembers = report.memberRows.length;
    final isMilkBillOnly = tenant?.paymentCollectionMode ==
        DairyPaymentCollectionMode.milkBillDeduction;
    final paidMembers =
        report.memberRows.where((r) => r.pendingBalance <= 0.01).length;
    final pendingMembers = totalMembers - paidMembers;
    final totalBags = report.memberRows.fold<double>(
      0.0,
      (sum, row) =>
          sum + row.issueEntries.fold<double>(0.0, (s, e) => s + e.quantity),
    );
    final divider = pw.Container(
      margin: const pw.EdgeInsets.symmetric(vertical: 4),
      decoration: const pw.BoxDecoration(
        border: pw.Border(
          bottom: pw.BorderSide(
            color: PdfColors.black,
            width: 0.7,
            style: pw.BorderStyle.dashed,
          ),
        ),
      ),
    );

    pw.Widget kvRow(String label, String value, {bool bold = false, double size = 8}) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 1.2),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(
              child: pw.Text(
                label,
                style: pw.TextStyle(
                  fontSize: size,
                  fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                  color: PdfColors.black,
                ),
              ),
            ),
            pw.SizedBox(width: 4),
            pw.Text(
              value,
              style: pw.TextStyle(
                fontSize: size,
                fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
                color: PdfColors.black,
              ),
            ),
          ],
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: format,
        build: (context) => [
          pw.Center(
            child: pw.Text(
              dairyName.toUpperCase(),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 11,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
              ),
            ),
          ),
          if (dairyCode.isNotEmpty)
            pw.Center(
              child: pw.Text(
                'Code: $dairyCode',
                textAlign: pw.TextAlign.center,
                style: pw.TextStyle(
                  fontSize: 7.5,
                  fontWeight: pw.FontWeight.bold,
                  color: PdfColors.black,
                ),
              ),
            ),
          if (location.isNotEmpty)
            pw.Center(
              child: pw.Text(
                location,
                textAlign: pw.TextAlign.center,
                style: const pw.TextStyle(fontSize: 7.5, color: PdfColors.black),
              ),
            ),
          pw.SizedBox(height: 2),
          pw.Center(
            child: pw.Text(
              _pdfReportBannerTitle(report),
              textAlign: pw.TextAlign.center,
              style: pw.TextStyle(
                fontSize: 7.5,
                fontWeight: pw.FontWeight.bold,
                color: PdfColors.black,
              ),
            ),
          ),
          divider,
          pw.Text(
            'SUMMARY',
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
          ),
          kvRow('Opening C/F', _pdfMoney(report.totalOpeningBalance)),
          kvRow(
            'Total Feed (${AppFormatters.formatQty(totalBags)} Bags)',
            _pdfMoney(report.totalFeedAmount),
          ),
          if (!isMilkBillOnly)
            kvRow('Payments Received', _pdfMoney(report.totalPaymentsAmount)),
          kvRow(
            'NET PENDING',
            _pdfMoney(report.totalPendingBalance),
            bold: true,
            size: 9.5,
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            isMilkBillOnly
                ? 'Members: $totalMembers'
                : 'Members: $totalMembers | Paid: $paidMembers | Pending: $pendingMembers',
            style: const pw.TextStyle(fontSize: 7),
          ),
          divider,
          pw.Text(
            'MEMBER REGISTER ($totalMembers)',
            style: pw.TextStyle(fontSize: 8, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 2),
          ...report.memberRows.asMap().entries.map((entry) {
            final idx = entry.key + 1;
            final row = entry.value;
            final qty = row.issueEntries.fold<double>(
              0.0,
              (s, e) => s + e.quantity,
            );
            final isPaid = row.pendingBalance <= 0.01;
            final status = isPaid ? 'PAID' : 'PENDING';
            return pw.Container(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              decoration: const pw.BoxDecoration(
                border: pw.Border(
                  bottom: pw.BorderSide(
                    color: PdfColors.grey600,
                    width: 0.4,
                    style: pw.BorderStyle.dotted,
                  ),
                ),
              ),
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                children: [
                  pw.Row(
                    mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                    children: [
                      pw.Expanded(
                        child: pw.Text(
                          '$idx. ${_pdfAscii(row.farmer.name)} (${row.farmer.cattleGroupCode})',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                      ),
                      if (!isMilkBillOnly)
                        pw.Text(
                          '[$status]',
                          style: pw.TextStyle(
                            fontSize: 6.5,
                            fontWeight: pw.FontWeight.bold,
                          ),
                        ),
                    ],
                  ),
                  kvRow(
                    'Open: ${_pdfMoney(row.openingBalance)} | Qty: ${qty > 0 ? AppFormatters.formatQty(qty) : '-'}',
                    'Feed: ${_pdfMoney(row.feedAmount)}',
                    size: 7,
                  ),
                  if (!isMilkBillOnly)
                    kvRow(
                      'Paid: ${_pdfMoney(row.paymentsAmount)}',
                      'Bal: ${_pdfMoney(row.pendingBalance)}',
                      bold: true,
                      size: 7.5,
                    )
                  else
                    kvRow(
                      'Balance / C/F',
                      _pdfMoney(row.pendingBalance),
                      bold: true,
                      size: 7.5,
                    ),
                ],
              ),
            );
          }),
          divider,
          kvRow(
            'GRAND TOTAL (${AppFormatters.formatQty(totalBags)} Bags)',
            _pdfMoney(report.totalFeedAmount),
            bold: true,
            size: 8.5,
          ),
          kvRow(
            'TOTAL PENDING',
            _pdfMoney(report.totalPendingBalance),
            bold: true,
            size: 9,
          ),
          pw.SizedBox(height: 6),
          pw.Center(
            child: pw.Text(
              'Printed from DairyBook',
              style: const pw.TextStyle(fontSize: 7, color: PdfColors.grey700),
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static Future<bool> printGroupReport({
    required DairyTenant? tenant,
    required PeriodReportData report,
    required AppLanguage language,
    required AppStrings strings,
    ReportPrintLayout layout = ReportPrintLayout.auto,
  }) async {
    try {
      final preferredFormat = resolvePageFormat(layout: layout);
      return await Printing.layoutPdf(
        format: preferredFormat,
        name: _safeFilename(report),
        onLayout: (printerFormat) => buildGroupReportPdf(
          tenant: tenant,
          report: report,
          language: language,
          strings: strings,
          pageFormat: layout == ReportPrintLayout.auto
              ? printerFormat
              : preferredFormat,
          layout: layout,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareGroupReportPdf({
    required DairyTenant? tenant,
    required PeriodReportData report,
    required AppLanguage language,
    required AppStrings strings,
  }) async {
    try {
      final bytes = await buildGroupReportPdf(
        tenant: tenant,
        report: report,
        language: language,
        strings: strings,
      );
      final filename = _safeFilename(report);
      final sharedInBrowser = await sharePdfFileInBrowser(
        bytes: bytes,
        filename: filename,
        title: _pdfReportBannerTitle(report),
      );
      if (sharedInBrowser) return true;
      return await Printing.sharePdf(
        bytes: bytes,
        filename: filename,
      );
    } catch (_) {
      return false;
    }
  }

  /// Simple, uncluttered A4 PDF for a Muster Settlement (preview or saved report).
  static Future<Uint8List> buildSettlementPdfBytes({
    required DairyTenant? tenant,
    required MusterSettlementRecord record,
  }) async {
    final doc = pw.Document();
    final border = PdfColor.fromHex('#CBD5E1');
    final headerBg = PdfColor.fromHex('#F1F5F9');
    final muted = PdfColor.fromHex('#475569');
    final dairyName = tenant?.name ?? 'DairyBook';
    final dairyCode = _pdfAscii(tenant?.dairyCode.trim() ?? '');
    final location = tenant?.location ?? '';
    final modeLabel = record.cuttingMode == MusterCuttingMode.bagWise
        ? 'Bag-wise Cutting'
        : 'Money-wise Cutting';
    final settledDateStr =
        DateFormat('dd MMM yyyy, hh:mm a').format(record.settledAt.toLocal());

    String fmtQty(double q) =>
        (q - q.roundToDouble()).abs() < 0.01 ? '${q.round()}' : q.toStringAsFixed(1);

    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
      PdfColor? color,
    }) {
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
        child: pw.Text(
          _pdfAscii(text),
          textAlign: align,
          style: pw.TextStyle(
            fontSize: 8.5,
            fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            color: color ?? PdfColors.black,
          ),
        ),
      );
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    dairyName,
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  if (dairyCode.isNotEmpty)
                    pw.Text(
                      'Dairy Code: $dairyCode',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: muted,
                      ),
                    ),
                  if (location.isNotEmpty)
                    pw.Text(
                      location,
                      style: pw.TextStyle(fontSize: 9, color: muted),
                    ),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'MUSTER SETTLEMENT REPORT',
                    style: pw.TextStyle(
                      fontSize: 11,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text(
                    'Period: ${_pdfAscii(record.periodLabel)}',
                    style: pw.TextStyle(fontSize: 8.5, color: muted),
                  ),
                  pw.Text(
                    'Mode: $modeLabel | Saved: $settledDateStr',
                    style: pw.TextStyle(fontSize: 8, color: muted),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: headerBg,
              border: pw.Border.all(color: border, width: 0.7),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(
                  children: [
                    pw.Text('TOTAL TAKEN', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                    pw.Text(
                      '${fmtQty(record.totalBags)} Bags  |  ${_pdfMoney(record.totalAmount)}',
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('CUTTING', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                    pw.Text(
                      '${fmtQty(record.totalCutBags)} Bags  |  ${_pdfMoney(record.totalCutAmount)}',
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
                pw.Column(
                  children: [
                    pw.Text('PENDING', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                    pw.Text(
                      '${fmtQty(record.totalPendingBags)} Bags  |  ${_pdfMoney(record.totalPendingAmount)}',
                      style: pw.TextStyle(fontSize: 9.5, fontWeight: pw.FontWeight.bold),
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(2.6),
              1: pw.FlexColumnWidth(1.0),
              2: pw.FlexColumnWidth(1.0),
              3: pw.FlexColumnWidth(1.2),
              4: pw.FlexColumnWidth(1.0),
              5: pw.FlexColumnWidth(1.2),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell('Member', bold: true),
                  cell('Total Bags', bold: true, align: pw.TextAlign.right),
                  cell('Cut Bags', bold: true, align: pw.TextAlign.right),
                  cell('Cut Rs.', bold: true, align: pw.TextAlign.right),
                  cell('Pending Bags', bold: true, align: pw.TextAlign.right),
                  cell('Pending Rs.', bold: true, align: pw.TextAlign.right),
                ],
              ),
              for (final line in record.memberLines)
                pw.TableRow(
                  children: [
                    cell('${line.memberCode} - ${line.farmerNameEn}'),
                    cell(fmtQty(line.totalBags), align: pw.TextAlign.right),
                    cell(fmtQty(line.cutBags), align: pw.TextAlign.right),
                    cell(_pdfMoney(line.cutAmount), align: pw.TextAlign.right),
                    cell(fmtQty(line.pendingBags), align: pw.TextAlign.right),
                    cell(_pdfMoney(line.pendingAmount), align: pw.TextAlign.right),
                  ],
                ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell('TOTAL (${record.totalMembers})', bold: true),
                  cell(fmtQty(record.totalBags), bold: true, align: pw.TextAlign.right),
                  cell(fmtQty(record.totalCutBags), bold: true, align: pw.TextAlign.right),
                  cell(_pdfMoney(record.totalCutAmount), bold: true, align: pw.TextAlign.right),
                  cell(fmtQty(record.totalPendingBags), bold: true, align: pw.TextAlign.right),
                  cell(_pdfMoney(record.totalPendingAmount), bold: true, align: pw.TextAlign.right),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 28),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: [
              pw.Text('Checked By: ____________________', style: pw.TextStyle(fontSize: 8.5, color: muted)),
              pw.Text('Dairy Manager: ____________________', style: pw.TextStyle(fontSize: 8.5, color: muted)),
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<bool> printSettlementPdf({
    required DairyTenant? tenant,
    required MusterSettlementRecord record,
  }) async {
    try {
      final name =
          'muster_settlement_${DateFormat('yyyyMMdd').format(record.settledAt)}.pdf';
      return await Printing.layoutPdf(
        format: PdfPageFormat.a4,
        name: name,
        onLayout: (_) => buildSettlementPdfBytes(tenant: tenant, record: record),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareSettlementPdf({
    required DairyTenant? tenant,
    required MusterSettlementRecord record,
  }) async {
    try {
      final bytes = await buildSettlementPdfBytes(tenant: tenant, record: record);
      final name =
          'muster_settlement_${DateFormat('yyyyMMdd').format(record.settledAt)}.pdf';
      final sharedInBrowser = await sharePdfFileInBrowser(
        bytes: bytes,
        filename: name,
        title: 'Muster Settlement - ${record.periodLabel}',
      );
      if (sharedInBrowser) return true;
      return await Printing.sharePdf(bytes: bytes, filename: name);
    } catch (_) {
      return false;
    }
  }

  /// Simple, uncluttered A4 Member Feed Report PDF with Settled / Pending status.
  static Future<Uint8List> buildMemberReportPdfBytes({
    required DairyTenant? tenant,
    required FarmerAccount farmer,
    required String periodLabel,
    required List<FeedIssueEntry> entries,
    required double totalPaid,
    required double remainingBalance,
  }) async {
    final doc = pw.Document();
    final border = PdfColor.fromHex('#CBD5E1');
    final headerBg = PdfColor.fromHex('#F1F5F9');
    final muted = PdfColor.fromHex('#475569');
    final dairyName = tenant?.name ?? 'DairyBook';
    final dairyCode = _pdfAscii(tenant?.dairyCode.trim() ?? '');
    final totalBags = entries.fold<double>(0.0, (s, e) => s + e.quantity);
    final settledBags = entries.fold<double>(0.0, (s, e) => s + e.settledQty);
    final pendingBags = (totalBags - settledBags).clamp(0.0, totalBags);
    final totalFeedAmount = entries.fold<double>(0.0, (s, e) => s + e.totalCost);

    String fmtQty(double q) =>
        (q - q.roundToDouble()).abs() < 0.01 ? '${q.round()}' : q.toStringAsFixed(1);

    pw.Widget cell(
      String text, {
      bool bold = false,
      pw.TextAlign align = pw.TextAlign.left,
    }) =>
        pw.Padding(
          padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 5),
          child: pw.Text(
            _pdfAscii(text),
            textAlign: align,
            style: pw.TextStyle(
              fontSize: 8.5,
              fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
            ),
          ),
        );

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    dairyName,
                    style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
                  ),
                  if (dairyCode.isNotEmpty)
                    pw.Text(
                      'Dairy Code: $dairyCode',
                      style: pw.TextStyle(
                        fontSize: 9,
                        fontWeight: pw.FontWeight.bold,
                        color: muted,
                      ),
                    ),
                  pw.Text(
                    'Member: ${farmer.cattleGroupCode} - ${farmer.name}',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                  ),
                  if (farmer.phone.isNotEmpty)
                    pw.Text('Phone: ${farmer.phone}', style: pw.TextStyle(fontSize: 8.5, color: muted)),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'MEMBER FEED REPORT',
                    style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold),
                  ),
                  pw.Text(
                    'Period: ${_pdfAscii(periodLabel)}',
                    style: pw.TextStyle(fontSize: 8.5, color: muted),
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: headerBg,
              border: pw.Border.all(color: border, width: 0.7),
              borderRadius: pw.BorderRadius.circular(6),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceAround,
              children: [
                pw.Column(children: [
                  pw.Text('TOTAL BAGS', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                  pw.Text(fmtQty(totalBags), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ]),
                pw.Column(children: [
                  pw.Text('SETTLED BAGS', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                  pw.Text(fmtQty(settledBags), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ]),
                pw.Column(children: [
                  pw.Text('PENDING BAGS', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                  pw.Text(fmtQty(pendingBags), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ]),
                pw.Column(children: [
                  pw.Text('PAID', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                  pw.Text(_pdfMoney(totalPaid), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ]),
                pw.Column(children: [
                  pw.Text('REMAINING', style: pw.TextStyle(fontSize: 7.5, color: muted)),
                  pw.Text(_pdfMoney(remainingBalance), style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
                ]),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.Table(
            border: pw.TableBorder.all(color: border, width: 0.6),
            columnWidths: const {
              0: pw.FlexColumnWidth(1.3),
              1: pw.FlexColumnWidth(2.2),
              2: pw.FlexColumnWidth(0.9),
              3: pw.FlexColumnWidth(1.1),
              4: pw.FlexColumnWidth(1.2),
              5: pw.FlexColumnWidth(1.2),
            },
            children: [
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell('Date', bold: true),
                  cell('Feed Item', bold: true),
                  cell('Qty', bold: true, align: pw.TextAlign.right),
                  cell('Rate', bold: true, align: pw.TextAlign.right),
                  cell('Amount', bold: true, align: pw.TextAlign.right),
                  cell('Status', bold: true, align: pw.TextAlign.center),
                ],
              ),
              for (final e in entries)
                pw.TableRow(
                  children: [
                    cell(DateFormat('dd MMM yy').format(e.issuedDate)),
                    cell(e.feedNameEn),
                    cell(fmtQty(e.quantity), align: pw.TextAlign.right),
                    cell(_pdfMoney(e.unitPrice), align: pw.TextAlign.right),
                    cell(_pdfMoney(e.totalCost), align: pw.TextAlign.right),
                    cell(
                      e.isFullySettled
                          ? 'SETTLED'
                          : (e.isPartiallySettled ? 'PARTIAL' : 'PENDING'),
                      align: pw.TextAlign.center,
                    ),
                  ],
                ),
              pw.TableRow(
                decoration: pw.BoxDecoration(color: headerBg),
                children: [
                  cell('TOTAL', bold: true),
                  cell('${entries.length} Entries', bold: true),
                  cell(fmtQty(totalBags), bold: true, align: pw.TextAlign.right),
                  cell('', bold: true),
                  cell(_pdfMoney(totalFeedAmount), bold: true, align: pw.TextAlign.right),
                  cell('', bold: true),
                ],
              ),
            ],
          ),
        ],
      ),
    );
    return doc.save();
  }

  static Future<bool> printMemberReportPdf({
    required DairyTenant? tenant,
    required FarmerAccount farmer,
    required String periodLabel,
    required List<FeedIssueEntry> entries,
    required double totalPaid,
    required double remainingBalance,
  }) async {
    try {
      final name = 'member_${farmer.cattleGroupCode.toLowerCase()}_report.pdf';
      return await Printing.layoutPdf(
        format: PdfPageFormat.a4,
        name: name,
        onLayout: (_) => buildMemberReportPdfBytes(
          tenant: tenant,
          farmer: farmer,
          periodLabel: periodLabel,
          entries: entries,
          totalPaid: totalPaid,
          remainingBalance: remainingBalance,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  static Future<bool> shareMemberReportPdf({
    required DairyTenant? tenant,
    required FarmerAccount farmer,
    required String periodLabel,
    required List<FeedIssueEntry> entries,
    required double totalPaid,
    required double remainingBalance,
  }) async {
    try {
      final bytes = await buildMemberReportPdfBytes(
        tenant: tenant,
        farmer: farmer,
        periodLabel: periodLabel,
        entries: entries,
        totalPaid: totalPaid,
        remainingBalance: remainingBalance,
      );
      final name = 'member_${farmer.cattleGroupCode.toLowerCase()}_report.pdf';
      final sharedInBrowser = await sharePdfFileInBrowser(
        bytes: bytes,
        filename: name,
        title: '${farmer.name} Feed Report',
      );
      if (sharedInBrowser) return true;
      return await Printing.sharePdf(bytes: bytes, filename: name);
    } catch (_) {
      return false;
    }
  }
}

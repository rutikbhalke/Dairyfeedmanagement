import 'dart:typed_data';

import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';
import 'pdf_share_helper.dart';

class PdfReportService {
  static String _pdfMoney(double amount) {
    final rounded = amount.round();
    return 'Rs. ${NumberFormat('#,##,##0', 'en_IN').format(rounded)}';
  }

  static String _pdfReportBannerTitle(PeriodReportData report) {
    final prefix = switch (report.periodType) {
      ReportPeriodType.muster => 'MUSTER FEED REPORT',
      ReportPeriodType.month => 'MONTHLY FEED REPORT',
      ReportPeriodType.year => 'YEARLY FEED REPORT',
    };
    return '$prefix - ${report.periodLabel.toUpperCase()}';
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
  }) async {
    final doc = pw.Document();
    final accent = PdfColor.fromHex('#C2185B');
    final accentSoft = PdfColor.fromHex('#FCE4EC');
    final greenBg = PdfColor.fromHex('#E8F5E9');
    final greenFg = PdfColor.fromHex('#1B5E20');
    final redBg = PdfColor.fromHex('#FFEBEE');
    final redFg = PdfColor.fromHex('#B71C1C');
    final border = PdfColor.fromHex('#E2E8F0');
    final muted = PdfColor.fromHex('#64748B');

    final dairyName = tenant?.name ?? strings.appTitle;
    final subtitle = tenant != null && tenant.location.isNotEmpty
        ? '${tenant.location} | Dairy Feed Management'
        : 'Dairy Feed Management';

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

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4.landscape,
        margin: const pw.EdgeInsets.all(24),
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
            '1. FINANCIAL PERFORMANCE SUMMARY (${report.periodLabel.toUpperCase()})',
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
                    report.totalPendingBalance > 0 ? redFg : greenFg,
                background:
                    report.totalPendingBalance > 0 ? redBg : greenBg,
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
                '2. FEED REGISTER (${report.periodLabel.toUpperCase()})',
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
                final isPaid = row.pendingBalance <= 0;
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

  static Future<bool> printGroupReport({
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
      return await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: _safeFilename(report),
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
}

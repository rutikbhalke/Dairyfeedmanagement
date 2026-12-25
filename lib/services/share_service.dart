import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';

class ShareService {
  /// Normalizes a phone number for `wa.me/<digits>` links (defaults 10-digit numbers to +91).
  static String normalizeWhatsAppPhone(String rawPhone) {
    final digits = rawPhone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '';
    if (digits.length == 10) return '91$digits';
    if (digits.length == 11 && digits.startsWith('0')) {
      return '91${digits.substring(1)}';
    }
    return digits;
  }

  static Future<bool> shareOnWhatsApp({
    required String message,
    String? phoneNumber,
  }) async {
    final normalized =
        phoneNumber != null ? normalizeWhatsAppPhone(phoneNumber) : '';
    final path = normalized.isNotEmpty ? '/$normalized' : '/';
    final uri = Uri.https('wa.me', path, {'text': message});
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) {
        await Clipboard.setData(ClipboardData(text: message));
      }
      return launched;
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: message));
      return false;
    }
  }

  static String buildMemberHishobText({
    required DairyTenant? tenant,
    required FarmerAccount member,
    required MusterCycle? activeCycle,
    required FarmerMusterSummary? activeSummary,
    required List<FeedIssueEntry> allIssues,
    required List<PaymentRecord> allPayments,
    required AppLanguage language,
    required AppStrings strings,
    String? periodLabel,
    double? openingBalance,
    double? feedAmount,
    double? paymentsAmount,
    double? pendingBalance,
    List<FeedIssueEntry>? periodIssues,
  }) {
    final dairyName = tenant == null
        ? strings.appTitle
        : (language == AppLanguage.marathi ? tenant.marathiName : tenant.name);
    final memberName =
        language == AppLanguage.marathi ? member.marathiName : member.name;
    final cycleLabel = periodLabel ??
        (activeCycle != null
            ? AppFormatters.formatMusterRange(activeCycle, language)
            : '-');
    final effectiveIssues = periodIssues ?? allIssues;
    final effectiveOpening =
        openingBalance ?? activeSummary?.openingCarryForward ?? 0;
    final effectiveFeed = feedAmount ?? activeSummary?.feedTakenAmount ?? 0;
    final effectivePaid =
        paymentsAmount ?? activeSummary?.paymentsReceived ?? 0;
    final effectivePending =
        pendingBalance ?? activeSummary?.netPendingBalance ?? 0;

    final grouped = <String, ({String name, FeedUnit unit, double weightKg, double qty, double cost})>{};
    for (final issue in effectiveIssues) {
      final key = '${issue.feedItemId}_${issue.unit.name}_${issue.unitWeightKg}';
      final title =
          language == AppLanguage.marathi ? issue.feedNameMr : issue.feedNameEn;
      final existing = grouped[key];
      if (existing == null) {
        grouped[key] = (
          name: title,
          unit: issue.unit,
          weightKg: issue.unitWeightKg,
          qty: issue.quantity,
          cost: issue.totalCost,
        );
      } else {
        grouped[key] = (
          name: existing.name,
          unit: existing.unit,
          weightKg: existing.weightKg,
          qty: existing.qty + issue.quantity,
          cost: existing.cost + issue.totalCost,
        );
      }
    }

    final totalBagsInPeriod =
        effectiveIssues.fold<double>(0.0, (sum, e) => sum + e.quantity);
    final totalFeedAll =
        allIssues.fold<double>(0.0, (sum, e) => sum + e.totalCost);
    final totalPaidAll =
        allPayments.fold<double>(0.0, (sum, p) => sum + p.amount);

    final buf = StringBuffer()
      ..writeln('*$dairyName*${tenant != null ? ' (${tenant.location})' : ''}')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln('*${strings.memberProfileTitle}*')
      ..writeln('$memberName (${member.cattleGroupCode})')
      ..writeln('${strings.whatsappNoLabel}: ${member.phone}')
      ..writeln('${strings.selectMusterCycle}: $cycleLabel')
      ..writeln()
      ..writeln('*${strings.currentMusterStatusLabel}*')
      ..writeln(
        '• ${strings.openingCarryForward}: ${AppFormatters.formatInr(effectiveOpening)}',
      )
      ..writeln(
        '• ${strings.bagsTakenLabel}: ${AppFormatters.formatQty(totalBagsInPeriod)}',
      )
      ..writeln(
        '• ${strings.feedTakenInCycle}: ${AppFormatters.formatInr(effectiveFeed)}',
      )
      ..writeln(
        '• ${strings.paymentsReceived}: ${AppFormatters.formatInr(effectivePaid)}',
      )
      ..writeln(
        '• *${strings.netPendingCarryForward}: ${AppFormatters.formatInr(effectivePending)}*',
      )
      ..writeln()
      ..writeln(
        '${strings.totalFeedAllTimeLabel}: ${AppFormatters.formatInr(totalFeedAll)}',
      )
      ..writeln(
        '${strings.totalPaidAllTimeLabel}: ${AppFormatters.formatInr(totalPaidAll)}',
      );

    if (grouped.isNotEmpty) {
      buf.writeln();
      buf.writeln('*${strings.feedSummaryByItemTitle}*');
      for (final item in grouped.values) {
        buf.writeln(
          '• ${item.name}: ${strings.qtyShortLabel}: ${AppFormatters.formatQty(item.qty)} (${strings.feedUnitDisplay(item.unit, item.weightKg)}) (${AppFormatters.formatInr(item.cost)})',
        );
      }
    }

    if (effectiveIssues.isNotEmpty) {
      buf.writeln();
      buf.writeln('*${strings.allFeedEntriesTitle}*');
      for (final issue in effectiveIssues.take(10)) {
        final title =
            language == AppLanguage.marathi ? issue.feedNameMr : issue.feedNameEn;
        final details = issue.formatRateDetails(
          strings.feedUnitDisplay(issue.unit, issue.unitWeightKg),
          AppFormatters.formatQty,
          AppFormatters.formatInr,
          qtyLabel: strings.qtyShortLabel,
        );
        buf.writeln(
          '• $title (${AppFormatters.formatDate(issue.issuedDate, language)}): $details = ${AppFormatters.formatInr(issue.totalCost)}',
        );
      }
    }

    return buf.toString().trim();
  }

  static String buildPeriodReportText({
    required DairyTenant? tenant,
    required PeriodReportData report,
    required AppLanguage language,
    required AppStrings strings,
  }) {
    final dairyName = tenant == null
        ? strings.appTitle
        : (language == AppLanguage.marathi ? tenant.marathiName : tenant.name);
    final periodKind = switch (report.periodType) {
      ReportPeriodType.muster => strings.reportTypeMuster,
      ReportPeriodType.month => strings.reportTypeMonth,
      ReportPeriodType.year => strings.reportTypeYear,
    };

    final buf = StringBuffer()
      ..writeln('*$dairyName*${tenant != null ? ' (${tenant.location})' : ''}')
      ..writeln('${strings.reportsTitle} ($periodKind: ${report.periodLabel})')
      ..writeln('━━━━━━━━━━━━━━━━━━━━')
      ..writeln(
        '• ${strings.openingCarryForward}: ${AppFormatters.formatInr(report.totalOpeningBalance)}',
      )
      ..writeln(
        '• ${strings.totalFeedIssued}: ${AppFormatters.formatInr(report.totalFeedAmount)}',
      )
      ..writeln(
        '• ${strings.paymentsReceived}: ${AppFormatters.formatInr(report.totalPaymentsAmount)}',
      )
      ..writeln(
        '• *${strings.netPendingCarryForward}: ${AppFormatters.formatInr(report.totalPendingBalance)}*',
      )
      ..writeln()
      ..writeln('*${strings.memberBreakdownTitle}*');

    for (final row in report.memberRows) {
      final memberName = language == AppLanguage.marathi
          ? row.farmer.marathiName
          : row.farmer.name;
      buf.writeln(
        '• $memberName (${row.farmer.cattleGroupCode}) — '
        '${strings.feedShortLabel}: ${AppFormatters.formatInr(row.feedAmount)}, '
        '${strings.paidShortLabel}: ${AppFormatters.formatInr(row.paymentsAmount)}, '
        '${strings.pendingShortLabel}: ${AppFormatters.formatInr(row.pendingBalance)}',
      );
    }

    return buf.toString().trim();
  }
}

import 'feed_models.dart';
import 'muster_models.dart';

enum ReportPeriodType {
  muster,
  month,
  year,
  customRange,
}

class MemberReportRow {
  const MemberReportRow({
    required this.farmer,
    required this.openingBalance,
    required this.feedAmount,
    required this.paymentsAmount,
    required this.pendingBalance,
    required this.issueEntries,
    required this.paymentRecords,
  });

  final FarmerAccount farmer;
  final double openingBalance;
  final double feedAmount;
  final double paymentsAmount;
  final double pendingBalance;
  final List<FeedIssueEntry> issueEntries;
  final List<PaymentRecord> paymentRecords;
}

class PeriodReportData {
  const PeriodReportData({
    required this.periodType,
    required this.periodLabel,
    required this.totalOpeningBalance,
    required this.totalFeedAmount,
    required this.totalPaymentsAmount,
    required this.totalPendingBalance,
    required this.memberRows,
    this.startDate,
    this.endDate,
  });

  final ReportPeriodType periodType;
  final String periodLabel;
  final double totalOpeningBalance;
  final double totalFeedAmount;
  final double totalPaymentsAmount;
  final double totalPendingBalance;
  final List<MemberReportRow> memberRows;
  final DateTime? startDate;
  final DateTime? endDate;

  int? get daySpan {
    if (startDate == null || endDate == null) return null;
    final start = DateTime(startDate!.year, startDate!.month, startDate!.day);
    final end = DateTime(endDate!.year, endDate!.month, endDate!.day);
    return end.difference(start).inDays.abs() + 1;
  }
}

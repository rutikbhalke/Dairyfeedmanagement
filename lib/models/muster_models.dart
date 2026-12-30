import 'feed_models.dart';
import 'serialization_utils.dart';

enum MusterFrequency {
  days15, // 2 musters per month: 1-15, 16-28/29/30/31
  days10, // 3 musters per month: 1-10, 11-20, 21-28/29/30/31
}

enum MusterHalf {
  firstHalf,  // 1st to 15th
  secondHalf, // 16th to end of month
  firstTen,   // 1st to 10th
  secondTen,  // 11th to 20th
  thirdTen,   // 21st to end of month
}

enum MusterStatus {
  active,
  settled,
}

enum MusterCuttingMode {
  bagWise,
  moneyWise,
}

typedef MusterSlotBounds = ({DateTime start, DateTime end, MusterHalf half});

/// Calendar rules for month-wise musters handling 28, 29 (leap year), 30, and 31-day months.
class MusterCalendarHelper {
  static bool isLeapYear(int year) {
    return (year % 4 == 0 && year % 100 != 0) || (year % 400 == 0);
  }

  static int daysInMonth(int year, int month) {
    return DateTime(year, month + 1, 0).day;
  }

  static List<MusterSlotBounds> buildMonthSchedule(
    int year,
    int month,
    MusterFrequency frequency,
  ) {
    final lastDay = daysInMonth(year, month);
    if (frequency == MusterFrequency.days10) {
      return [
        (
          start: DateTime(year, month, 1),
          end: DateTime(year, month, 10),
          half: MusterHalf.firstTen,
        ),
        (
          start: DateTime(year, month, 11),
          end: DateTime(year, month, 20),
          half: MusterHalf.secondTen,
        ),
        (
          start: DateTime(year, month, 21),
          end: DateTime(year, month, lastDay),
          half: MusterHalf.thirdTen,
        ),
      ];
    }
    return [
      (
        start: DateTime(year, month, 1),
        end: DateTime(year, month, 15),
        half: MusterHalf.firstHalf,
      ),
      (
        start: DateTime(year, month, 16),
        end: DateTime(year, month, lastDay),
        half: MusterHalf.secondHalf,
      ),
    ];
  }

  static MusterSlotBounds boundsForDate(
    DateTime date,
    MusterFrequency frequency,
  ) {
    final schedule = buildMonthSchedule(date.year, date.month, frequency);
    for (final slot in schedule) {
      if (date.day >= slot.start.day && date.day <= slot.end.day) {
        return slot;
      }
    }
    return schedule.last;
  }
}

class MusterCycle {
  const MusterCycle({
    required this.id,
    required this.tenantId,
    required this.startDate,
    required this.endDate,
    required this.half,
    required this.status,
    this.totalOpeningCarryForward,
    this.totalFeedIssuedAmount,
    this.totalPaymentsReceived,
    this.totalNetPendingBalance,
    this.activeFarmerCount,
    this.closingCarryForwardByFarmer,
  });

  final String id;
  final String tenantId;
  final DateTime startDate;
  final DateTime endDate;
  final MusterHalf half;
  final MusterStatus status;
  final double? totalOpeningCarryForward;
  final double? totalFeedIssuedAmount;
  final double? totalPaymentsReceived;
  final double? totalNetPendingBalance;
  final int? activeFarmerCount;
  final Map<String, double>? closingCarryForwardByFarmer;

  bool get hasPrecomputedTotals =>
      totalOpeningCarryForward != null &&
      totalFeedIssuedAmount != null &&
      totalPaymentsReceived != null &&
      totalNetPendingBalance != null &&
      activeFarmerCount != null;

  MusterCycle copyWith({
    String? id,
    String? tenantId,
    DateTime? startDate,
    DateTime? endDate,
    MusterHalf? half,
    MusterStatus? status,
    double? totalOpeningCarryForward,
    double? totalFeedIssuedAmount,
    double? totalPaymentsReceived,
    double? totalNetPendingBalance,
    int? activeFarmerCount,
    Map<String, double>? closingCarryForwardByFarmer,
  }) {
    return MusterCycle(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      half: half ?? this.half,
      status: status ?? this.status,
      totalOpeningCarryForward:
          totalOpeningCarryForward ?? this.totalOpeningCarryForward,
      totalFeedIssuedAmount:
          totalFeedIssuedAmount ?? this.totalFeedIssuedAmount,
      totalPaymentsReceived:
          totalPaymentsReceived ?? this.totalPaymentsReceived,
      totalNetPendingBalance:
          totalNetPendingBalance ?? this.totalNetPendingBalance,
      activeFarmerCount: activeFarmerCount ?? this.activeFarmerCount,
      closingCarryForwardByFarmer:
          closingCarryForwardByFarmer ?? this.closingCarryForwardByFarmer,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tenantId': tenantId,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'half': half.name,
      'status': status.name,
      if (totalOpeningCarryForward != null)
        'totalOpeningCarryForward': totalOpeningCarryForward,
      if (totalFeedIssuedAmount != null)
        'totalFeedIssuedAmount': totalFeedIssuedAmount,
      if (totalPaymentsReceived != null)
        'totalPaymentsReceived': totalPaymentsReceived,
      if (totalNetPendingBalance != null)
        'totalNetPendingBalance': totalNetPendingBalance,
      if (activeFarmerCount != null) 'activeFarmerCount': activeFarmerCount,
      if (closingCarryForwardByFarmer != null)
        'closingCarryForwardByFarmer': closingCarryForwardByFarmer,
    };
  }

  factory MusterCycle.fromMap(Map<String, dynamic> map) {
    final rawClosing = map['closingCarryForwardByFarmer'];
    Map<String, double>? parsedClosing;
    if (rawClosing is Map) {
      parsedClosing = <String, double>{};
      for (final entry in rawClosing.entries) {
        final key = '${entry.key}';
        if (key.isNotEmpty) {
          parsedClosing[key] = parseModelDouble(entry.value);
        }
      }
    }
    return MusterCycle(
      id: (map['id'] ?? '') as String,
      tenantId: (map['tenantId'] ?? '') as String,
      startDate: parseModelDate(map['startDate']),
      endDate: parseModelDate(map['endDate']),
      half: parseModelEnum(
        MusterHalf.values,
        map['half'],
        MusterHalf.firstHalf,
      ),
      status: parseModelEnum(
        MusterStatus.values,
        map['status'],
        MusterStatus.active,
      ),
      totalOpeningCarryForward: map['totalOpeningCarryForward'] != null
          ? parseModelDouble(map['totalOpeningCarryForward'])
          : null,
      totalFeedIssuedAmount: map['totalFeedIssuedAmount'] != null
          ? parseModelDouble(map['totalFeedIssuedAmount'])
          : null,
      totalPaymentsReceived: map['totalPaymentsReceived'] != null
          ? parseModelDouble(map['totalPaymentsReceived'])
          : null,
      totalNetPendingBalance: map['totalNetPendingBalance'] != null
          ? parseModelDouble(map['totalNetPendingBalance'])
          : null,
      activeFarmerCount: map['activeFarmerCount'] != null
          ? (map['activeFarmerCount'] as num).toInt()
          : null,
      closingCarryForwardByFarmer: parsedClosing,
    );
  }
}

enum PaymentMode {
  cash,
  upi,
  bankTransfer,
  adjustment,
}

class PaymentRecord {
  const PaymentRecord({
    required this.id,
    required this.tenantId,
    required this.musterCycleId,
    required this.farmerId,
    required this.amount,
    required this.paymentDate,
    required this.mode,
    this.note = '',
  });

  final String id;
  final String tenantId;
  final String musterCycleId;
  final String farmerId;
  final double amount;
  final DateTime paymentDate;
  final PaymentMode mode;
  final String note;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tenantId': tenantId,
      'musterCycleId': musterCycleId,
      'farmerId': farmerId,
      'amount': amount,
      'paymentDate': paymentDate.toIso8601String(),
      'mode': mode.name,
      'note': note,
    };
  }

  factory PaymentRecord.fromMap(Map<String, dynamic> map) {
    return PaymentRecord(
      id: (map['id'] ?? '') as String,
      tenantId: (map['tenantId'] ?? '') as String,
      musterCycleId: (map['musterCycleId'] ?? '') as String,
      farmerId: (map['farmerId'] ?? '') as String,
      amount: parseModelDouble(map['amount']),
      paymentDate: parseModelDate(map['paymentDate']),
      mode: parseModelEnum(PaymentMode.values, map['mode'], PaymentMode.cash),
      note: (map['note'] ?? '') as String,
    );
  }
}

class FarmerMusterSummary {
  const FarmerMusterSummary({
    required this.farmer,
    required this.musterCycleId,
    required this.openingCarryForward,
    required this.feedTakenAmount,
    required this.paymentsReceived,
    required this.netPendingBalance,
    required this.issueEntries,
    required this.paymentRecords,
  });

  final FarmerAccount farmer;
  final String musterCycleId;
  final double openingCarryForward;
  final double feedTakenAmount;
  final double paymentsReceived;
  final double netPendingBalance;
  final List<FeedIssueEntry> issueEntries;
  final List<PaymentRecord> paymentRecords;
}

class MusterCycleTotals {
  const MusterCycleTotals({
    required this.cycle,
    required this.totalOpeningCarryForward,
    required this.totalFeedIssuedAmount,
    required this.totalPaymentsReceived,
    required this.totalNetPendingBalance,
    required this.activeFarmerCount,
  });

  final MusterCycle cycle;
  final double totalOpeningCarryForward;
  final double totalFeedIssuedAmount;
  final double totalPaymentsReceived;
  final double totalNetPendingBalance;
  final int activeFarmerCount;
}

class MusterSettlementMemberLine {
  const MusterSettlementMemberLine({
    required this.farmerId,
    required this.farmerNameEn,
    required this.farmerNameMr,
    required this.memberCode,
    required this.totalBags,
    required this.totalAmount,
    required this.cutBags,
    required this.cutAmount,
    required this.pendingBags,
    required this.pendingAmount,
    this.selectedIssueCuts = const {},
  });

  final String farmerId;
  final String farmerNameEn;
  final String farmerNameMr;
  final String memberCode;
  final double totalBags;
  final double totalAmount;
  final double cutBags;
  final double cutAmount;
  final double pendingBags;
  final double pendingAmount;

  /// Optional exact per-issue bag quantities selected by the user in the
  /// Details popup (`issueId -> cutQty`). When empty, oldest-first FIFO is used.
  final Map<String, double> selectedIssueCuts;

  Map<String, dynamic> toMap() => {
        'farmerId': farmerId,
        'farmerNameEn': farmerNameEn,
        'farmerNameMr': farmerNameMr,
        'memberCode': memberCode,
        'totalBags': totalBags,
        'totalAmount': totalAmount,
        'cutBags': cutBags,
        'cutAmount': cutAmount,
        'pendingBags': pendingBags,
        'pendingAmount': pendingAmount,
        if (selectedIssueCuts.isNotEmpty)
          'selectedIssueCuts': selectedIssueCuts,
      };

  factory MusterSettlementMemberLine.fromMap(Map<String, dynamic> map) {
    final rawSel = map['selectedIssueCuts'];
    final parsedSel = <String, double>{};
    if (rawSel is Map) {
      rawSel.forEach((k, v) {
        final qty = parseModelDouble(v);
        if (qty > 0.001) parsedSel[k.toString()] = qty;
      });
    }
    return MusterSettlementMemberLine(
      farmerId: (map['farmerId'] ?? '').toString(),
      farmerNameEn: (map['farmerNameEn'] ?? '').toString(),
      farmerNameMr: (map['farmerNameMr'] ?? '').toString(),
      memberCode: (map['memberCode'] ?? '').toString(),
      totalBags: parseModelDouble(map['totalBags']),
      totalAmount: parseModelDouble(map['totalAmount']),
      cutBags: parseModelDouble(map['cutBags']),
      cutAmount: parseModelDouble(map['cutAmount']),
      pendingBags: parseModelDouble(map['pendingBags']),
      pendingAmount: parseModelDouble(map['pendingAmount']),
      selectedIssueCuts: parsedSel,
    );
  }
}

class MusterSettlementRecord {
  const MusterSettlementRecord({
    required this.id,
    required this.tenantId,
    required this.musterCycleId,
    required this.periodLabel,
    required this.startDate,
    required this.endDate,
    required this.settledAt,
    required this.cuttingMode,
    required this.paymentMode,
    required this.totalMembers,
    required this.totalBags,
    required this.totalAmount,
    required this.totalCutBags,
    required this.totalCutAmount,
    required this.totalPendingBags,
    required this.totalPendingAmount,
    required this.memberLines,
  });

  final String id;
  final String tenantId;
  final String musterCycleId;
  final String periodLabel;
  final DateTime startDate;
  final DateTime endDate;
  final DateTime settledAt;
  final MusterCuttingMode cuttingMode;
  final PaymentMode paymentMode;
  final int totalMembers;
  final double totalBags;
  final double totalAmount;
  final double totalCutBags;
  final double totalCutAmount;
  final double totalPendingBags;
  final double totalPendingAmount;
  final List<MusterSettlementMemberLine> memberLines;

  Map<String, dynamic> toMap() => {
        'id': id,
        'tenantId': tenantId,
        'musterCycleId': musterCycleId,
        'periodLabel': periodLabel,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'settledAt': settledAt.toIso8601String(),
        'cuttingMode': cuttingMode.name,
        'paymentMode': paymentMode.name,
        'totalMembers': totalMembers,
        'totalBags': totalBags,
        'totalAmount': totalAmount,
        'totalCutBags': totalCutBags,
        'totalCutAmount': totalCutAmount,
        'totalPendingBags': totalPendingBags,
        'totalPendingAmount': totalPendingAmount,
        'memberLines': memberLines.map((l) => l.toMap()).toList(),
      };

  factory MusterSettlementRecord.fromMap(Map<String, dynamic> map) {
    final rawLines = map['memberLines'];
    final lines = rawLines is List
        ? rawLines
            .whereType<Map>()
            .map(
              (e) => MusterSettlementMemberLine.fromMap(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : const <MusterSettlementMemberLine>[];
    return MusterSettlementRecord(
      id: (map['id'] ?? '').toString(),
      tenantId: (map['tenantId'] ?? '').toString(),
      musterCycleId: (map['musterCycleId'] ?? '').toString(),
      periodLabel: (map['periodLabel'] ?? '').toString(),
      startDate: parseModelDate(map['startDate']),
      endDate: parseModelDate(map['endDate']),
      settledAt: parseModelDate(map['settledAt']),
      cuttingMode: parseModelEnum(
        MusterCuttingMode.values,
        map['cuttingMode'],
        MusterCuttingMode.bagWise,
      ),
      paymentMode: parseModelEnum(
        PaymentMode.values,
        map['paymentMode'],
        PaymentMode.adjustment,
      ),
      totalMembers: (map['totalMembers'] as num?)?.toInt() ?? lines.length,
      totalBags: parseModelDouble(map['totalBags']),
      totalAmount: parseModelDouble(map['totalAmount']),
      totalCutBags: parseModelDouble(map['totalCutBags']),
      totalCutAmount: parseModelDouble(map['totalCutAmount']),
      totalPendingBags: parseModelDouble(map['totalPendingBags']),
      totalPendingAmount: parseModelDouble(map['totalPendingAmount']),
      memberLines: lines,
    );
  }
}

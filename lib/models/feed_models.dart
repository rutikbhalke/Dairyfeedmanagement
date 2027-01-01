import 'dart:math' as math;

import 'serialization_utils.dart';

enum FeedType {
  pellets,
  mineralMixture,
  bypassFat,
  cottonseedCake,
  fodderSilage,
}

enum FeedUnit {
  bag50Kg,
  bag25Kg,
  kg,
  ton,
}

class FeedCategory {
  const FeedCategory({
    required this.id,
    required this.name,
    this.legacyType,
  });

  final String id;
  final String name;
  final FeedType? legacyType;

  static const List<FeedCategory> defaults = [
    FeedCategory(
      id: 'pellets',
      name: 'Feed Pellets',
      legacyType: FeedType.pellets,
    ),
    FeedCategory(
      id: 'mineralMixture',
      name: 'Mineral Mix',
      legacyType: FeedType.mineralMixture,
    ),
    FeedCategory(
      id: 'bypassFat',
      name: 'Bypass Fat',
      legacyType: FeedType.bypassFat,
    ),
    FeedCategory(
      id: 'cottonseedCake',
      name: 'Saraki / Cake',
      legacyType: FeedType.cottonseedCake,
    ),
    FeedCategory(
      id: 'fodderSilage',
      name: 'Fodder / Silage',
      legacyType: FeedType.fodderSilage,
    ),
  ];

  FeedCategory copyWith({
    String? id,
    String? name,
    FeedType? legacyType,
  }) {
    return FeedCategory(
      id: id ?? this.id,
      name: name ?? this.name,
      legacyType: legacyType ?? this.legacyType,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      if (legacyType != null) 'legacyType': legacyType!.name,
    };
  }

  factory FeedCategory.fromMap(Map<String, dynamic> map) {
    final rawLegacy = map['legacyType'];
    FeedType? parsedLegacy;
    if (rawLegacy is String && rawLegacy.isNotEmpty) {
      for (final t in FeedType.values) {
        if (t.name == rawLegacy) {
          parsedLegacy = t;
          break;
        }
      }
    }
    return FeedCategory(
      id: (map['id'] ?? '') as String,
      name: (map['name'] ?? '') as String,
      legacyType: parsedLegacy,
    );
  }
}

class FeedStockLot {
  const FeedStockLot({
    required this.id,
    required this.unitPrice,
    required this.initialQty,
    required this.remainingQty,
    required this.receivedDate,
    this.note = '',
  });

  final String id;
  final double unitPrice;
  final double initialQty;
  final double remainingQty;
  final DateTime receivedDate;
  final String note;

  FeedStockLot copyWith({
    String? id,
    double? unitPrice,
    double? initialQty,
    double? remainingQty,
    DateTime? receivedDate,
    String? note,
  }) {
    return FeedStockLot(
      id: id ?? this.id,
      unitPrice: unitPrice ?? this.unitPrice,
      initialQty: initialQty ?? this.initialQty,
      remainingQty: remainingQty ?? this.remainingQty,
      receivedDate: receivedDate ?? this.receivedDate,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'unitPrice': unitPrice,
      'initialQty': initialQty,
      'remainingQty': remainingQty,
      'receivedDate': receivedDate.toIso8601String(),
      'note': note,
    };
  }

  factory FeedStockLot.fromMap(Map<String, dynamic> map) {
    return FeedStockLot(
      id: (map['id'] ?? '') as String,
      unitPrice: parseModelDouble(map['unitPrice']),
      initialQty: parseModelDouble(map['initialQty']),
      remainingQty: parseModelDouble(map['remainingQty']),
      receivedDate: parseModelDate(map['receivedDate']),
      note: (map['note'] ?? '') as String,
    );
  }
}

class FeedLotCharge {
  const FeedLotCharge({
    required this.lotId,
    required this.quantity,
    required this.unitPrice,
  });

  final String lotId;
  final double quantity;
  final double unitPrice;

  double get subtotal => quantity * unitPrice;

  Map<String, dynamic> toMap() {
    return {
      'lotId': lotId,
      'quantity': quantity,
      'unitPrice': unitPrice,
    };
  }

  factory FeedLotCharge.fromMap(Map<String, dynamic> map) {
    return FeedLotCharge(
      lotId: (map['lotId'] ?? '') as String,
      quantity: parseModelDouble(map['quantity']),
      unitPrice: parseModelDouble(map['unitPrice']),
    );
  }
}

class FeedItem {
  const FeedItem({
    required this.id,
    required this.tenantId,
    required this.type,
    this.categoryId = '',
    this.categoryName = '',
    required this.nameEn,
    required this.nameMr,
    required this.unit,
    this.unitWeightKg = 0,
    required this.unitPrice,
    required this.stockQty,
    required this.lowStockThreshold,
    this.maxStockQty = 0,
    required this.updatedAt,
    this.stockLots = const [],
    this.isDeleted = false,
    this.deletedAt,
  });

  final String id;
  final String tenantId;
  final FeedType type;
  final String categoryId;
  final String categoryName;
  final String nameEn;
  final String nameMr;
  final FeedUnit unit;
  final double unitWeightKg;
  final double unitPrice;
  final double stockQty;
  final double lowStockThreshold;
  final double maxStockQty;
  final DateTime updatedAt;
  final List<FeedStockLot> stockLots;
  final bool isDeleted;
  final DateTime? deletedAt;

  String get effectiveCategoryId =>
      categoryId.isNotEmpty ? categoryId : type.name;

  bool get isLowStock => stockQty <= lowStockThreshold;

  /// Sum of initial quantities across currently active FIFO lots.
  double get lotInitialTotal => effectiveStockLots.fold<double>(
        0.0,
        (sum, lot) => sum + lot.initialQty,
      );

  /// Reference peak stock capacity used to render a shrinking stock bar.
  /// Uses persisted [maxStockQty] once tracked, falling back to [lotInitialTotal]
  /// for legacy items created before peak capacity tracking was added.
  double get effectiveStockCapacity {
    final base = maxStockQty > 0 ? maxStockQty : lotInitialTotal;
    final candidate = math.max(stockQty, base);
    return candidate > 0 ? candidate : 1.0;
  }

  /// Ratio (0.0 .. 1.0) of remaining stock vs peak capacity.
  double get stockFillRatio {
    if (stockQty <= 0) return 0.0;
    return (stockQty / effectiveStockCapacity).clamp(0.0, 1.0);
  }

  /// Active FIFO stock batches ordered oldest-first. Synthesizes a fallback lot
  /// when legacy feed items have positive `stockQty` without explicit `stockLots`.
  List<FeedStockLot> get effectiveStockLots {
    final active = stockLots.where((l) => l.remainingQty > 1e-6).toList();
    if (active.isNotEmpty) return active;
    if (stockQty > 1e-6) {
      return [
        FeedStockLot(
          id: '${id}_lot_0',
          unitPrice: unitPrice,
          initialQty: stockQty,
          remainingQty: stockQty,
          receivedDate: updatedAt,
        ),
      ];
    }
    return const [];
  }

  /// Selling rate of the oldest active FIFO stock lot (remains on old rate
  /// until all units from that lot are sold).
  double get activeUnitPrice =>
      effectiveStockLots.isNotEmpty ? effectiveStockLots.first.unitPrice : unitPrice;

  double get stockValue {
    final lots = effectiveStockLots;
    if (lots.isNotEmpty) {
      return lots.fold<double>(
        0.0,
        (sum, lot) => sum + (lot.remainingQty * lot.unitPrice),
      );
    }
    return stockQty * unitPrice;
  }

  /// Previews FIFO lot consumption and exact total cost for [quantity].
  ({double totalCost, double effectiveUnitPrice, List<FeedLotCharge> charges})
      previewFifoIssue(double quantity) {
    if (quantity <= 0) {
      return (
        totalCost: 0.0,
        effectiveUnitPrice: activeUnitPrice,
        charges: const [],
      );
    }
    final lots = effectiveStockLots;
    if (lots.isEmpty) {
      return (
        totalCost: quantity * unitPrice,
        effectiveUnitPrice: unitPrice,
        charges: [
          FeedLotCharge(
            lotId: '${id}_lot_0',
            quantity: quantity,
            unitPrice: unitPrice,
          ),
        ],
      );
    }

    var remaining = quantity;
    final charges = <FeedLotCharge>[];
    for (final lot in lots) {
      if (remaining <= 1e-6) break;
      final take = math.min(remaining, lot.remainingQty);
      if (take > 1e-6) {
        charges.add(
          FeedLotCharge(
            lotId: lot.id,
            quantity: take,
            unitPrice: lot.unitPrice,
          ),
        );
        remaining -= take;
      }
    }
    if (remaining > 1e-6) {
      final fallbackRate = lots.last.unitPrice;
      charges.add(
        FeedLotCharge(
          lotId: lots.last.id,
          quantity: remaining,
          unitPrice: fallbackRate,
        ),
      );
    }
    final total = charges.fold<double>(0.0, (sum, c) => sum + c.subtotal);
    return (
      totalCost: total,
      effectiveUnitPrice: total / quantity,
      charges: charges,
    );
  }

  FeedItem copyWith({
    String? id,
    String? tenantId,
    FeedType? type,
    String? categoryId,
    String? categoryName,
    String? nameEn,
    String? nameMr,
    FeedUnit? unit,
    double? unitWeightKg,
    double? unitPrice,
    double? stockQty,
    double? lowStockThreshold,
    double? maxStockQty,
    DateTime? updatedAt,
    List<FeedStockLot>? stockLots,
    bool? isDeleted,
    DateTime? deletedAt,
  }) {
    return FeedItem(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      type: type ?? this.type,
      categoryId: categoryId ?? this.categoryId,
      categoryName: categoryName ?? this.categoryName,
      nameEn: nameEn ?? this.nameEn,
      nameMr: nameMr ?? this.nameMr,
      unit: unit ?? this.unit,
      unitWeightKg: unitWeightKg ?? this.unitWeightKg,
      unitPrice: unitPrice ?? this.unitPrice,
      stockQty: stockQty ?? this.stockQty,
      lowStockThreshold: lowStockThreshold ?? this.lowStockThreshold,
      maxStockQty: maxStockQty ?? this.maxStockQty,
      updatedAt: updatedAt ?? this.updatedAt,
      stockLots: stockLots ?? this.stockLots,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tenantId': tenantId,
      'type': type.name,
      if (categoryId.isNotEmpty) 'categoryId': categoryId,
      if (categoryName.isNotEmpty) 'categoryName': categoryName,
      'nameEn': nameEn,
      'nameMr': nameMr,
      'unit': unit.name,
      'unitWeightKg': unitWeightKg,
      'unitPrice': unitPrice,
      'stockQty': stockQty,
      'lowStockThreshold': lowStockThreshold,
      if (maxStockQty > 0) 'maxStockQty': maxStockQty,
      'updatedAt': updatedAt.toIso8601String(),
      'stockLots': stockLots.map((l) => l.toMap()).toList(),
      if (isDeleted) 'isDeleted': true,
      if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
    };
  }

  factory FeedItem.fromMap(Map<String, dynamic> map) {
    final rawLots = map['stockLots'];
    final parsedLots = rawLots is List
        ? rawLots
            .whereType<Map>()
            .map((e) => FeedStockLot.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : const <FeedStockLot>[];
    return FeedItem(
      id: (map['id'] ?? '') as String,
      tenantId: (map['tenantId'] ?? '') as String,
      type: parseModelEnum(FeedType.values, map['type'], FeedType.pellets),
      categoryId: (map['categoryId'] ?? '') as String,
      categoryName: (map['categoryName'] ?? '') as String,
      nameEn: (map['nameEn'] ?? '') as String,
      nameMr: (map['nameMr'] ?? '') as String,
      unit: parseModelEnum(FeedUnit.values, map['unit'], FeedUnit.bag50Kg),
      unitWeightKg: parseModelDouble(map['unitWeightKg']),
      unitPrice: parseModelDouble(map['unitPrice']),
      stockQty: parseModelDouble(map['stockQty']),
      lowStockThreshold: parseModelDouble(map['lowStockThreshold']),
      maxStockQty: parseModelDouble(map['maxStockQty']),
      updatedAt: parseModelDate(map['updatedAt']),
      stockLots: parsedLots,
      isDeleted: map['isDeleted'] == true,
      deletedAt: map['deletedAt'] != null
          ? parseModelDate(map['deletedAt'])
          : null,
    );
  }
}

class FarmerAccount {
  const FarmerAccount({
    required this.id,
    required this.tenantId,
    required this.name,
    required this.marathiName,
    required this.cattleGroupCode,
    required this.phone,
    this.isDeleted = false,
    this.deletedAt,
  });

  final String id;
  final String tenantId;
  final String name;
  final String marathiName;
  final String cattleGroupCode;
  final String phone;
  final bool isDeleted;
  final DateTime? deletedAt;

  FarmerAccount copyWith({
    String? id,
    String? tenantId,
    String? name,
    String? marathiName,
    String? cattleGroupCode,
    String? phone,
    bool? isDeleted,
    DateTime? deletedAt,
  }) {
    return FarmerAccount(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      name: name ?? this.name,
      marathiName: marathiName ?? this.marathiName,
      cattleGroupCode: cattleGroupCode ?? this.cattleGroupCode,
      phone: phone ?? this.phone,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tenantId': tenantId,
      'name': name,
      'marathiName': marathiName,
      'cattleGroupCode': cattleGroupCode,
      'phone': phone,
      if (isDeleted) 'isDeleted': true,
      if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
    };
  }

  factory FarmerAccount.fromMap(Map<String, dynamic> map) {
    return FarmerAccount(
      id: (map['id'] ?? '') as String,
      tenantId: (map['tenantId'] ?? '') as String,
      name: (map['name'] ?? '') as String,
      marathiName: (map['marathiName'] ?? '') as String,
      cattleGroupCode: (map['cattleGroupCode'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      isDeleted: map['isDeleted'] == true,
      deletedAt: map['deletedAt'] != null
          ? parseModelDate(map['deletedAt'])
          : null,
    );
  }
}

class FeedIssueEntry {
  const FeedIssueEntry({
    required this.id,
    required this.tenantId,
    required this.musterCycleId,
    required this.farmerId,
    required this.feedItemId,
    required this.feedType,
    this.categoryId = '',
    this.categoryName = '',
    required this.feedNameEn,
    required this.feedNameMr,
    required this.unit,
    this.unitWeightKg = 0,
    required this.quantity,
    required this.unitPrice,
    required this.totalCost,
    required this.issuedDate,
    this.notes = '',
    this.rateBreakdown = const [],
    this.deferToNextMuster = false,
    this.settledQty = 0.0,
    this.settledInRecordId,
    this.whatsappSent = false,
    this.smsSent = false,
  });

  final String id;
  final String tenantId;
  final String musterCycleId;
  final String farmerId;
  final String feedItemId;
  final FeedType feedType;
  final String categoryId;
  final String categoryName;
  final String feedNameEn;
  final String feedNameMr;
  final FeedUnit unit;
  final double unitWeightKg;
  final double quantity;
  final double unitPrice;
  final double totalCost;
  final DateTime issuedDate;
  final String notes;
  final List<FeedLotCharge> rateBreakdown;
  final bool deferToNextMuster;
  final double settledQty;
  final String? settledInRecordId;
  final bool whatsappSent;
  final bool smsSent;

  bool get anyMessageSent => whatsappSent || smsSent;

  double get remainingUnsettledQty =>
      (quantity - settledQty).clamp(0.0, quantity);

  bool get isFullySettled => remainingUnsettledQty <= 0.001;

  bool get isPartiallySettled => settledQty > 0.001 && !isFullySettled;

  double get remainingUnsettledAmount => quantity > 0
      ? totalCost * (remainingUnsettledQty / quantity)
      : 0.0;

  FeedIssueEntry copyWith({
    bool? deferToNextMuster,
    double? settledQty,
    String? settledInRecordId,
    bool? whatsappSent,
    bool? smsSent,
  }) {
    return FeedIssueEntry(
      id: id,
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      farmerId: farmerId,
      feedItemId: feedItemId,
      feedType: feedType,
      categoryId: categoryId,
      categoryName: categoryName,
      feedNameEn: feedNameEn,
      feedNameMr: feedNameMr,
      unit: unit,
      unitWeightKg: unitWeightKg,
      quantity: quantity,
      unitPrice: unitPrice,
      totalCost: totalCost,
      issuedDate: issuedDate,
      notes: notes,
      rateBreakdown: rateBreakdown,
      deferToNextMuster: deferToNextMuster ?? this.deferToNextMuster,
      settledQty: settledQty ?? this.settledQty,
      settledInRecordId: settledInRecordId ?? this.settledInRecordId,
      whatsappSent: whatsappSent ?? this.whatsappSent,
      smsSent: smsSent ?? this.smsSent,
    );
  }

  String get effectiveCategoryId =>
      categoryId.isNotEmpty ? categoryId : feedType.name;

  String formatRateDetails(
    String unitLabel,
    String Function(double) formatQty,
    String Function(double) formatInr, {
    String qtyLabel = 'Qty',
  }) {
    if (rateBreakdown.length > 1) {
      return rateBreakdown
          .map(
            (c) =>
                '$qtyLabel: ${formatQty(c.quantity)} ($unitLabel) × ${formatInr(c.unitPrice)}',
          )
          .join(' + ');
    }
    final rate = rateBreakdown.length == 1 ? rateBreakdown.first.unitPrice : unitPrice;
    return '$qtyLabel: ${formatQty(quantity)} ($unitLabel) × ${formatInr(rate)}';
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tenantId': tenantId,
      'musterCycleId': musterCycleId,
      'farmerId': farmerId,
      'feedItemId': feedItemId,
      'feedType': feedType.name,
      if (categoryId.isNotEmpty) 'categoryId': categoryId,
      if (categoryName.isNotEmpty) 'categoryName': categoryName,
      'feedNameEn': feedNameEn,
      'feedNameMr': feedNameMr,
      'unit': unit.name,
      'unitWeightKg': unitWeightKg,
      'quantity': quantity,
      'unitPrice': unitPrice,
      'totalCost': totalCost,
      'issuedDate': issuedDate.toIso8601String(),
      'notes': notes,
      'rateBreakdown': rateBreakdown.map((c) => c.toMap()).toList(),
      if (deferToNextMuster) 'deferToNextMuster': true,
      if (settledQty > 0.0001) 'settledQty': settledQty,
      if (settledInRecordId != null && settledInRecordId!.isNotEmpty)
        'settledInRecordId': settledInRecordId,
      if (whatsappSent) 'whatsappSent': true,
      if (smsSent) 'smsSent': true,
    };
  }

  factory FeedIssueEntry.fromMap(Map<String, dynamic> map) {
    final rawBreakdown = map['rateBreakdown'];
    final parsedBreakdown = rawBreakdown is List
        ? rawBreakdown
            .whereType<Map>()
            .map((e) => FeedLotCharge.fromMap(Map<String, dynamic>.from(e)))
            .toList()
        : const <FeedLotCharge>[];
    return FeedIssueEntry(
      id: (map['id'] ?? '') as String,
      tenantId: (map['tenantId'] ?? '') as String,
      musterCycleId: (map['musterCycleId'] ?? '') as String,
      farmerId: (map['farmerId'] ?? '') as String,
      feedItemId: (map['feedItemId'] ?? '') as String,
      feedType: parseModelEnum(
        FeedType.values,
        map['feedType'],
        FeedType.pellets,
      ),
      categoryId: (map['categoryId'] ?? '') as String,
      categoryName: (map['categoryName'] ?? '') as String,
      feedNameEn: (map['feedNameEn'] ?? '') as String,
      feedNameMr: (map['feedNameMr'] ?? '') as String,
      unit: parseModelEnum(FeedUnit.values, map['unit'], FeedUnit.bag50Kg),
      unitWeightKg: parseModelDouble(map['unitWeightKg']),
      quantity: parseModelDouble(map['quantity']),
      unitPrice: parseModelDouble(map['unitPrice']),
      totalCost: parseModelDouble(map['totalCost']),
      issuedDate: parseModelDate(map['issuedDate']),
      notes: (map['notes'] ?? '') as String,
      rateBreakdown: parsedBreakdown,
      deferToNextMuster: map['deferToNextMuster'] == true,
      settledQty: parseModelDouble(map['settledQty']),
      settledInRecordId: map['settledInRecordId']?.toString(),
      whatsappSent: map['whatsappSent'] == true,
      smsSent: map['smsSent'] == true,
    );
  }
}

class StockRestockEntry {
  const StockRestockEntry({
    required this.id,
    required this.tenantId,
    required this.feedItemId,
    required this.quantityAdded,
    required this.restockDate,
    this.unitPrice = 0,
    this.note = '',
  });

  final String id;
  final String tenantId;
  final String feedItemId;
  final double quantityAdded;
  final DateTime restockDate;
  final double unitPrice;
  final String note;

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tenantId': tenantId,
      'feedItemId': feedItemId,
      'quantityAdded': quantityAdded,
      'restockDate': restockDate.toIso8601String(),
      'unitPrice': unitPrice,
      'note': note,
    };
  }

  factory StockRestockEntry.fromMap(Map<String, dynamic> map) {
    return StockRestockEntry(
      id: (map['id'] ?? '') as String,
      tenantId: (map['tenantId'] ?? '') as String,
      feedItemId: (map['feedItemId'] ?? '') as String,
      quantityAdded: parseModelDouble(map['quantityAdded']),
      restockDate: parseModelDate(map['restockDate']),
      unitPrice: parseModelDouble(map['unitPrice']),
      note: (map['note'] ?? '') as String,
    );
  }
}

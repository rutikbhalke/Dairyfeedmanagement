import 'dart:math' as math;

import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';
import 'dairy_repository.dart';

class InMemoryDairyRepository implements DairyRepository {
  InMemoryDairyRepository({
    DairyStateSnapshot? initialSnapshot,
    DateTime Function()? clockProvider,
    this.useTimestampIds = false,
  })  : _snapshot = initialSnapshot ?? const DairyStateSnapshot(),
        _clockProvider = clockProvider ?? DateTime.now;

  static final RegExp _licenseKeyPattern =
      RegExp(r'^[A-Z0-9]{4,}-[A-Z0-9]{4,}(-[A-Z0-9]{2,})?$');
  static const String _licenseKeyChars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static final math.Random _secureRandom = math.Random.secure();

  DairyStateSnapshot _snapshot;
  final DateTime Function() _clockProvider;
  final bool useTimestampIds;
  int _idCounter = 1000;

  @override
  DairyStateSnapshot get snapshot => _snapshot;

  void replaceSnapshot(DairyStateSnapshot snapshot) {
    _snapshot = snapshot;
  }

  String _nextId(String prefix) {
    _idCounter += 1;
    if (useTimestampIds) {
      return '${prefix}_${DateTime.now().microsecondsSinceEpoch}_$_idCounter';
    }
    return '${prefix}_$_idCounter';
  }

  DateTime _addOneYear(DateTime date) {
    return DateTime(date.year + 1, date.month, date.day);
  }

  @override
  void saveAdminName({
    required String email,
    required String name,
  }) {
    final key = email.trim().toLowerCase();
    final cleanName = name.trim();
    if (key.isEmpty || cleanName.isEmpty) return;
    _snapshot = _snapshot.copyWith(
      adminNames: {
        ..._snapshot.adminNames,
        key: cleanName,
      },
    );
  }

  @override
  DairyTenant createTenant({
    required String name,
    required String marathiName,
    required String location,
    required String phone,
    required String initialManagerName,
    required String initialManagerPhone,
    String initialManagerEmail = '',
    String initialManagerPassword = '',
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Dairy name is required');
    }
    final cleanEmail = initialManagerEmail.trim().toLowerCase();
    if (cleanEmail.isNotEmpty &&
        _snapshot.managers.any(
          (m) => !m.isDeleted && m.email.toLowerCase() == cleanEmail,
        )) {
      throw ArgumentError('Manager email already in use');
    }
    final today = _clockProvider();
    final tenantId = _nextId('dairy');

    final tenant = DairyTenant(
      id: tenantId,
      name: cleanName,
      marathiName: marathiName.trim().isEmpty ? cleanName : marathiName.trim(),
      location: location.trim().isEmpty ? 'Maharashtra' : location.trim(),
      phone: phone.trim().isEmpty ? '+91 98000 00000' : phone.trim(),
      ownerName: initialManagerName.trim(),
      license: DairyLicense(
        tenantId: tenantId,
        licenseKey: generateUniqueLicenseKey(today),
        issueDate: today,
        expiryDate: _addOneYear(today),
        status: LicenseStatus.active,
      ),
      createdAt: today,
    );

    final updatedManagers = List<ManagerProfile>.from(_snapshot.managers);
    if (initialManagerName.trim().isNotEmpty || cleanEmail.isNotEmpty) {
      updatedManagers.add(
        ManagerProfile(
          id: _nextId('mgr'),
          tenantId: tenantId,
          fullName: initialManagerName.trim().isEmpty
              ? cleanName
              : initialManagerName.trim(),
          phone: initialManagerPhone.trim().isEmpty
              ? tenant.phone
              : initialManagerPhone.trim(),
          email: cleanEmail,
          password: initialManagerPassword,
          isActive: true,
        ),
      );
    }

    final initialCycle = _buildCycleForDate(
      tenantId,
      today,
      MusterStatus.active,
      frequency: tenant.musterFrequency,
    );

    _snapshot = _snapshot.copyWith(
      tenants: [..._snapshot.tenants, tenant],
      managers: updatedManagers,
      musterCycles: [..._snapshot.musterCycles, initialCycle],
    );

    return tenant;
  }

  @override
  ManagerProfile addManager({
    required String tenantId,
    required String fullName,
    required String phone,
    String email = '',
    String password = '',
  }) {
    final cleanName = fullName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Manager name is required');
    }
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isNotEmpty &&
        _snapshot.managers.any(
          (m) => !m.isDeleted && m.email.toLowerCase() == cleanEmail,
        )) {
      throw ArgumentError('Manager email already in use');
    }
    final profile = ManagerProfile(
      id: _nextId('mgr'),
      tenantId: tenantId,
      fullName: cleanName,
      phone: phone.trim().isEmpty ? '+91 90000 00000' : phone.trim(),
      email: cleanEmail,
      password: password,
      isActive: true,
    );
    _snapshot = _snapshot.copyWith(
      managers: [..._snapshot.managers, profile],
    );
    return profile;
  }

  @override
  void updateManager({
    required String managerId,
    required String fullName,
    required String phone,
    required String email,
    required String password,
  }) {
    final cleanName = fullName.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Manager name is required');
    }
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isNotEmpty &&
        _snapshot.managers.any(
          (m) =>
              !m.isDeleted &&
              m.id != managerId &&
              m.email.toLowerCase() == cleanEmail,
        )) {
      throw ArgumentError('Manager email already in use');
    }
    _snapshot = _snapshot.copyWith(
      managers: _snapshot.managers
          .map(
            (m) => m.id == managerId
                ? m.copyWith(
                    fullName: cleanName,
                    phone: phone.trim().isEmpty ? m.phone : phone.trim(),
                    email: cleanEmail,
                    password: password,
                    passwordVersion: password != m.password
                        ? m.passwordVersion + 1
                        : m.passwordVersion,
                  )
                : m,
          )
          .toList(),
    );
  }

  @override
  void toggleManagerActive(String managerId) {
    _snapshot = _snapshot.copyWith(
      managers: _snapshot.managers
          .map((m) => m.id == managerId ? m.copyWith(isActive: !m.isActive) : m)
          .toList(),
    );
  }

  @override
  void deleteTenant(String tenantId) {
    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants.where((t) => t.id != tenantId).toList(),
      managers:
          _snapshot.managers.where((m) => m.tenantId != tenantId).toList(),
      feedItems:
          _snapshot.feedItems.where((f) => f.tenantId != tenantId).toList(),
      farmers: _snapshot.farmers.where((f) => f.tenantId != tenantId).toList(),
      musterCycles:
          _snapshot.musterCycles.where((c) => c.tenantId != tenantId).toList(),
      feedIssues:
          _snapshot.feedIssues.where((i) => i.tenantId != tenantId).toList(),
      restockEntries: _snapshot.restockEntries
          .where((r) => r.tenantId != tenantId)
          .toList(),
      payments:
          _snapshot.payments.where((p) => p.tenantId != tenantId).toList(),
      settlementRecords: _snapshot.settlementRecords
          .where((s) => s.tenantId != tenantId)
          .toList(),
    );
  }

  @override
  void deleteManager(String managerId) {
    _snapshot = _snapshot.copyWith(
      managers: _snapshot.managers.where((m) => m.id != managerId).toList(),
    );
  }

  @override
  String generateUniqueLicenseKey([DateTime? referenceDate]) {
    final year = (referenceDate ?? _clockProvider()).year;
    final existingKeys = _snapshot.tenants
        .map((t) => t.license.licenseKey.trim().toUpperCase())
        .toSet();
    while (true) {
      final buffer = StringBuffer();
      for (var i = 0; i < 5; i++) {
        buffer.write(
          _licenseKeyChars[_secureRandom.nextInt(_licenseKeyChars.length)],
        );
      }
      final candidate = 'DAIRY-$year-${buffer.toString()}';
      if (!existingKeys.contains(candidate)) {
        return candidate;
      }
    }
  }

  @override
  bool updateTenantLicense({
    required String tenantId,
    required String licenseKey,
    required DateTime issueDate,
    required DateTime expiryDate,
    required LicenseStatus status,
  }) {
    final cleanKey = licenseKey.trim().toUpperCase();
    if (!_licenseKeyPattern.hasMatch(cleanKey)) return false;
    final normalizedIssue = DateTime(
      issueDate.year,
      issueDate.month,
      issueDate.day,
    );
    final normalizedExpiry = DateTime(
      expiryDate.year,
      expiryDate.month,
      expiryDate.day,
    );
    if (normalizedExpiry.isBefore(normalizedIssue)) return false;

    var updated = false;
    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants.map((tenant) {
        if (tenant.id != tenantId) return tenant;
        updated = true;
        return tenant.copyWith(
          license: tenant.license.copyWith(
            licenseKey: cleanKey,
            issueDate: normalizedIssue,
            expiryDate: normalizedExpiry,
            status: status,
          ),
        );
      }).toList(),
    );
    return updated;
  }

  @override
  void setLicenseExpiredSimulation(String tenantId, {required bool expired}) {
    final today = _clockProvider();
    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants.map((tenant) {
        if (tenant.id != tenantId) return tenant;
        final updatedLicense = expired
            ? tenant.license.copyWith(
                issueDate: DateTime(today.year - 1, today.month, today.day),
                expiryDate: today.subtract(const Duration(days: 1)),
                status: LicenseStatus.expired,
              )
            : tenant.license.copyWith(
                issueDate: today,
                expiryDate: _addOneYear(today),
                status: LicenseStatus.active,
              );
        return tenant.copyWith(license: updatedLicense);
      }).toList(),
    );
  }

  @override
  LicenseActivationResult activateLicense(String tenantId, String licenseKey) {
    final normalized = licenseKey.trim().toUpperCase();
    if (normalized.isEmpty) {
      return const LicenseActivationFailure(LicenseKeyError.empty);
    }

    final isValid = _licenseKeyPattern.hasMatch(normalized);
    if (!isValid) {
      return const LicenseActivationFailure(LicenseKeyError.invalidFormat);
    }

    final today = _clockProvider();
    DairyLicense? updated;

    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants.map((tenant) {
        if (tenant.id != tenantId) return tenant;
        updated = tenant.license.copyWith(
          licenseKey: normalized,
          issueDate: today,
          expiryDate: _addOneYear(today),
          status: LicenseStatus.active,
        );
        return tenant.copyWith(license: updated);
      }).toList(),
    );

    if (updated == null) {
      return const LicenseActivationFailure(LicenseKeyError.invalidFormat);
    }
    return LicenseActivationSuccess(updated!);
  }

  @override
  FeedCategory addFeedCategory({
    required String tenantId,
    required String name,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Feed category name is required');
    }
    final tenant = _snapshot.tenants.firstWhere((t) => t.id == tenantId);
    final current = List<FeedCategory>.from(tenant.effectiveFeedCategories);
    final duplicate = current.any(
      (c) => c.name.trim().toLowerCase() == cleanName.toLowerCase(),
    );
    if (duplicate) {
      throw ArgumentError('Feed category already exists');
    }
    final created = FeedCategory(
      id: _nextId('cat'),
      name: cleanName,
    );
    final updatedList = [...current, created];
    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants
          .map((t) => t.id == tenantId
              ? t.copyWith(feedCategories: updatedList)
              : t)
          .toList(),
    );
    return created;
  }

  @override
  FeedCategory updateFeedCategory({
    required String tenantId,
    required String categoryId,
    required String name,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw ArgumentError('Feed category name is required');
    }
    final tenant = _snapshot.tenants.firstWhere((t) => t.id == tenantId);
    final current = tenant.effectiveFeedCategories;
    final duplicate = current.any(
      (c) =>
          c.id != categoryId &&
          c.name.trim().toLowerCase() == cleanName.toLowerCase(),
    );
    if (duplicate) {
      throw ArgumentError('Feed category already exists');
    }
    FeedCategory? updatedCat;
    final updatedList = current.map((c) {
      if (c.id == categoryId) {
        updatedCat = c.copyWith(name: cleanName);
        return updatedCat!;
      }
      return c;
    }).toList();
    if (updatedCat == null) {
      throw StateError('Feed category not found');
    }
    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants
          .map((t) => t.id == tenantId
              ? t.copyWith(feedCategories: updatedList)
              : t)
          .toList(),
      feedItems: _snapshot.feedItems
          .map(
            (f) => (f.tenantId == tenantId && f.effectiveCategoryId == categoryId)
                ? f.copyWith(categoryId: categoryId, categoryName: cleanName)
                : f,
          )
          .toList(),
    );
    return updatedCat!;
  }

  @override
  void deleteFeedCategory({
    required String tenantId,
    required String categoryId,
  }) {
    final tenant = _snapshot.tenants.firstWhere((t) => t.id == tenantId);
    final updatedList = tenant.effectiveFeedCategories
        .where((c) => c.id != categoryId)
        .toList();
    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants
          .map((t) => t.id == tenantId
              ? t.copyWith(feedCategories: updatedList)
              : t)
          .toList(),
    );
  }

  @override
  FeedItem addFeedItem({
    required String tenantId,
    required FeedType type,
    String? categoryId,
    String? categoryName,
    required String nameEn,
    required String nameMr,
    required FeedUnit unit,
    double unitWeightKg = 0,
    required double unitPrice,
    required double initialStock,
    required double lowStockThreshold,
  }) {
    if (nameEn.trim().isEmpty || unitPrice <= 0 || initialStock < 0) {
      throw ArgumentError('Invalid feed details');
    }
    final today = _clockProvider();
    final initialLots = initialStock > 1e-6
        ? [
            FeedStockLot(
              id: _nextId('lot'),
              unitPrice: unitPrice,
              initialQty: initialStock,
              remainingQty: initialStock,
              receivedDate: today,
            ),
          ]
        : const <FeedStockLot>[];
    final item = FeedItem(
      id: _nextId('feed'),
      tenantId: tenantId,
      type: type,
      categoryId: (categoryId ?? '').trim().isNotEmpty
          ? categoryId!.trim()
          : type.name,
      categoryName: (categoryName ?? '').trim(),
      nameEn: nameEn.trim(),
      nameMr: nameMr.trim().isEmpty ? nameEn.trim() : nameMr.trim(),
      unit: unit,
      unitWeightKg: unitWeightKg < 0 ? 0 : unitWeightKg,
      unitPrice: unitPrice,
      stockQty: initialStock,
      lowStockThreshold: lowStockThreshold < 0 ? 0 : lowStockThreshold,
      maxStockQty: initialStock > 0 ? initialStock : 0,
      updatedAt: today,
      stockLots: initialLots,
    );
    final openingRestock = initialStock > 1e-6
        ? StockRestockEntry(
            id: _nextId('rst'),
            tenantId: tenantId,
            feedItemId: item.id,
            quantityAdded: initialStock,
            restockDate: today,
            unitPrice: unitPrice,
            note: 'Opening stock',
          )
        : null;
    _snapshot = _snapshot.copyWith(
      feedItems: [..._snapshot.feedItems, item],
      restockEntries: openingRestock != null
          ? [openingRestock, ..._snapshot.restockEntries]
          : _snapshot.restockEntries,
    );
    return item;
  }

  @override
  void restockFeed({
    required String tenantId,
    required String feedItemId,
    required double quantityToAdd,
    double? newUnitPrice,
    String note = '',
  }) {
    if (quantityToAdd <= 0) {
      throw ArgumentError('Restock quantity must be positive');
    }
    final target = _snapshot.feedItems.cast<FeedItem?>().firstWhere(
          (item) => item?.id == feedItemId && item?.tenantId == tenantId,
          orElse: () => null,
        );
    if (target == null) {
      throw ArgumentError('Feed item not found for tenant');
    }

    final today = _clockProvider();
    final currentLots = List<FeedStockLot>.from(target.effectiveStockLots);
    final addedRate = (newUnitPrice != null && newUnitPrice > 0)
        ? newUnitPrice
        : (currentLots.isNotEmpty
            ? currentLots.last.unitPrice
            : target.unitPrice);

    if (currentLots.isNotEmpty &&
        (currentLots.last.unitPrice - addedRate).abs() < 0.001) {
      final last = currentLots.last;
      currentLots[currentLots.length - 1] = last.copyWith(
        initialQty: last.initialQty + quantityToAdd,
        remainingQty: last.remainingQty + quantityToAdd,
      );
    } else {
      currentLots.add(
        FeedStockLot(
          id: _nextId('lot'),
          unitPrice: addedRate,
          initialQty: quantityToAdd,
          remainingQty: quantityToAdd,
          receivedDate: today,
          note: note.trim(),
        ),
      );
    }

    final totalStock = currentLots.fold<double>(
      0.0,
      (sum, lot) => sum + lot.remainingQty,
    );
    final activeRate =
        currentLots.isNotEmpty ? currentLots.first.unitPrice : addedRate;

    final logEntry = StockRestockEntry(
      id: _nextId('rst'),
      tenantId: tenantId,
      feedItemId: feedItemId,
      quantityAdded: quantityToAdd,
      restockDate: today,
      unitPrice: addedRate,
      note: note.trim(),
    );

    _snapshot = _snapshot.copyWith(
      feedItems: _snapshot.feedItems.map((item) {
        if (item.id == feedItemId && item.tenantId == tenantId) {
          return item.copyWith(
            stockQty: totalStock,
            unitPrice: activeRate,
            stockLots: currentLots,
            maxStockQty: math.max(item.effectiveStockCapacity, totalStock),
            updatedAt: today,
          );
        }
        return item;
      }).toList(),
      restockEntries: [logEntry, ..._snapshot.restockEntries],
    );
  }

  @override
  void updateLowStockThreshold({
    required String tenantId,
    required String feedItemId,
    required double lowStockThreshold,
  }) {
    if (lowStockThreshold < 0) {
      throw ArgumentError('Low stock threshold cannot be negative');
    }
    final exists = _snapshot.feedItems.any(
      (item) => item.id == feedItemId && item.tenantId == tenantId && !item.isDeleted,
    );
    if (!exists) {
      throw ArgumentError('Feed item not found for tenant');
    }
    final today = _clockProvider();
    _snapshot = _snapshot.copyWith(
      feedItems: _snapshot.feedItems.map((item) {
        if (item.id == feedItemId && item.tenantId == tenantId) {
          return item.copyWith(
            lowStockThreshold: lowStockThreshold,
            updatedAt: today,
          );
        }
        return item;
      }).toList(),
    );
  }

  @override
  FeedIssueEntry issueFeed({
    required String tenantId,
    required String musterCycleId,
    required String farmerId,
    required String feedItemId,
    required double quantity,
    required DateTime issuedDate,
    String notes = '',
    bool deferToNextMuster = false,
  }) {
    if (quantity <= 0) {
      throw ArgumentError('Quantity must be greater than zero');
    }

    final feedItem = _snapshot.feedItems.cast<FeedItem?>().firstWhere(
          (item) =>
              item?.id == feedItemId &&
              item?.tenantId == tenantId &&
              !(item?.isDeleted ?? false),
          orElse: () => null,
        );
    if (feedItem == null) {
      throw ArgumentError('Feed item not found for tenant');
    }
    if (quantity > feedItem.stockQty + 1e-6) {
      throw StateError('Insufficient stock (${feedItem.stockQty} available)');
    }

    final farmerExists = _snapshot.farmers.any(
      (f) => !f.isDeleted && f.id == farmerId && f.tenantId == tenantId,
    );
    final cycleExists = _snapshot.musterCycles
        .any((c) => c.id == musterCycleId && c.tenantId == tenantId);
    if (!farmerExists || !cycleExists) {
      throw ArgumentError('Farmer or muster cycle not found for tenant');
    }

    // Consume stock lots in strict FIFO order (oldest rate first).
    var remainingToIssue = quantity;
    final charges = <FeedLotCharge>[];
    final remainingLots = <FeedStockLot>[];
    for (final lot in feedItem.effectiveStockLots) {
      if (remainingToIssue <= 1e-6) {
        remainingLots.add(lot);
        continue;
      }
      final take = math.min(remainingToIssue, lot.remainingQty);
      if (take > 1e-6) {
        charges.add(
          FeedLotCharge(
            lotId: lot.id,
            quantity: take,
            unitPrice: lot.unitPrice,
          ),
        );
      }
      final lotLeft = lot.remainingQty - take;
      if (lotLeft > 1e-6) {
        remainingLots.add(lot.copyWith(remainingQty: lotLeft));
      }
      remainingToIssue -= take;
    }

    final totalCost = charges.fold<double>(0.0, (sum, c) => sum + c.subtotal);
    final effectiveRate = totalCost / quantity;
    final newStock = remainingLots.fold<double>(
      0.0,
      (sum, lot) => sum + lot.remainingQty,
    );
    final nextActiveRate = remainingLots.isNotEmpty
        ? remainingLots.first.unitPrice
        : (charges.isNotEmpty ? charges.last.unitPrice : feedItem.unitPrice);

    final entry = FeedIssueEntry(
      id: _nextId('iss'),
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      farmerId: farmerId,
      feedItemId: feedItem.id,
      feedType: feedItem.type,
      categoryId: feedItem.effectiveCategoryId,
      categoryName: feedItem.categoryName,
      feedNameEn: feedItem.nameEn,
      feedNameMr: feedItem.nameMr,
      unit: feedItem.unit,
      unitWeightKg: feedItem.unitWeightKg,
      quantity: quantity,
      unitPrice: effectiveRate,
      totalCost: totalCost,
      issuedDate: issuedDate,
      notes: notes.trim(),
      rateBreakdown: charges,
      deferToNextMuster: deferToNextMuster,
    );

    _snapshot = _snapshot.copyWith(
      feedItems: _snapshot.feedItems.map((item) {
        if (item.id == feedItem.id && item.tenantId == tenantId) {
          return item.copyWith(
            stockQty: newStock < 1e-6 ? 0.0 : newStock,
            unitPrice: nextActiveRate,
            stockLots: remainingLots,
            maxStockQty: math.max(item.maxStockQty, item.effectiveStockCapacity),
            updatedAt: issuedDate,
          );
        }
        return item;
      }).toList(),
      feedIssues: [entry, ..._snapshot.feedIssues],
    );

    return entry;
  }

  @override
  void toggleFeedIssueDeferToNextMuster({
    required String tenantId,
    required String issueId,
  }) {
    _snapshot = _snapshot.copyWith(
      feedIssues: _snapshot.feedIssues.map((entry) {
        if (entry.tenantId == tenantId && entry.id == issueId) {
          return entry.copyWith(deferToNextMuster: !entry.deferToNextMuster);
        }
        return entry;
      }).toList(),
    );
  }

  @override
  void markFeedIssueMessageSent({
    required String tenantId,
    required String issueId,
    bool? whatsappSent,
    bool? smsSent,
  }) {
    _snapshot = _snapshot.copyWith(
      feedIssues: _snapshot.feedIssues.map((entry) {
        if (entry.tenantId == tenantId && entry.id == issueId) {
          return entry.copyWith(
            whatsappSent:
                whatsappSent == true ? true : entry.whatsappSent,
            smsSent: smsSent == true ? true : entry.smsSent,
          );
        }
        return entry;
      }).toList(),
    );
  }

  @override
  FeedIssueEntry deleteFeedIssue({
    required String tenantId,
    required String issueId,
  }) {
    final target = _snapshot.feedIssues.cast<FeedIssueEntry?>().firstWhere(
          (e) => e?.tenantId == tenantId && e?.id == issueId,
          orElse: () => null,
        );
    if (target == null) {
      throw ArgumentError('Feed issue entry not found for tenant');
    }

    final charges = target.rateBreakdown.isNotEmpty
        ? target.rateBreakdown
        : <FeedLotCharge>[
            FeedLotCharge(
              lotId: '${target.feedItemId}_restored_${target.id}',
              quantity: target.quantity,
              unitPrice: target.unitPrice,
            ),
          ];

    final now = _clockProvider();
    final updatedFeeds = _snapshot.feedItems.map((item) {
      if (item.id != target.feedItemId ||
          item.tenantId != tenantId ||
          item.isDeleted) {
        return item;
      }

      // Restore exact FIFO lots (re-inserting depleted lots strictly ahead
      // of surviving newer lots so oldest-rate stock is consumed first again).
      final restoredLots = List<FeedStockLot>.from(item.effectiveStockLots);
      final survivingFirstDate = restoredLots.isNotEmpty
          ? restoredLots
              .map((l) => l.receivedDate)
              .reduce((a, b) => a.isBefore(b) ? a : b)
          : target.issuedDate;
      var depletedIdx = 0;
      final missingLots = <FeedStockLot>[];
      for (final charge in charges) {
        if (charge.quantity <= 1e-6) continue;
        final existingIdx = restoredLots.indexWhere(
          (l) =>
              l.id == charge.lotId &&
              (l.unitPrice - charge.unitPrice).abs() < 0.001,
        );
        if (existingIdx >= 0) {
          final existing = restoredLots[existingIdx];
          final nextRem = existing.remainingQty + charge.quantity;
          restoredLots[existingIdx] = existing.copyWith(
            initialQty: math.max(existing.initialQty, nextRem),
            remainingQty: nextRem,
          );
        } else {
          // Strict FIFO guarantee: any lot fully depleted by this issue must
          // be older than (or equal to) surviving lots. Offset backward in
          // original breakdown order so multi-lot order is preserved too.
          final offsetMs = charges.length - depletedIdx;
          depletedIdx += 1;
          missingLots.add(
            FeedStockLot(
              id: charge.lotId,
              unitPrice: charge.unitPrice,
              initialQty: charge.quantity,
              remainingQty: charge.quantity,
              receivedDate: survivingFirstDate.subtract(
                Duration(milliseconds: offsetMs),
              ),
              note: 'Restored',
            ),
          );
        }
      }
      restoredLots
        ..insertAll(0, missingLots)
        ..sort((a, b) {
          final cmp = a.receivedDate.compareTo(b.receivedDate);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });

      final newStock = restoredLots.fold<double>(
        0.0,
        (sum, lot) => sum + lot.remainingQty,
      );
      final nextActiveRate = restoredLots.isNotEmpty
          ? restoredLots.first.unitPrice
          : target.unitPrice;
      final nextMax = math.max(item.effectiveStockCapacity, newStock);

      return item.copyWith(
        stockQty: newStock < 1e-6 ? 0.0 : newStock,
        unitPrice: nextActiveRate,
        stockLots: restoredLots,
        maxStockQty: nextMax,
        updatedAt: now,
      );
    }).toList();

    _snapshot = _snapshot.copyWith(
      feedItems: updatedFeeds,
      feedIssues: _snapshot.feedIssues
          .where((e) => !(e.tenantId == tenantId && e.id == issueId))
          .toList(),
    );
    return target;
  }

  @override
  FarmerAccount addFarmer({
    required String tenantId,
    required String name,
    required String marathiName,
    required String cattleGroupCode,
    required String phone,
  }) {
    final cleanName = name.trim();
    final cleanCode = cattleGroupCode.trim();
    if (cleanName.isEmpty || cleanCode.isEmpty) {
      throw ArgumentError('Farmer name and member ID are required');
    }
    final duplicate = _snapshot.farmers.any(
      (f) =>
          !f.isDeleted &&
          f.tenantId == tenantId &&
          f.cattleGroupCode.trim().toLowerCase() == cleanCode.toLowerCase(),
    );
    if (duplicate) {
      throw ArgumentError('Member ID $cleanCode already exists');
    }
    final farmer = FarmerAccount(
      id: _nextId('frm'),
      tenantId: tenantId,
      name: cleanName,
      marathiName: marathiName.trim().isEmpty ? cleanName : marathiName.trim(),
      cattleGroupCode: cleanCode,
      phone: phone.trim().isEmpty ? '9800000000' : phone.trim(),
    );
    _snapshot = _snapshot.copyWith(
      farmers: [..._snapshot.farmers, farmer],
    );
    return farmer;
  }

  @override
  FarmerAccount updateFarmer({
    required String tenantId,
    required String farmerId,
    required String name,
    required String marathiName,
    required String cattleGroupCode,
    required String phone,
  }) {
    final cleanName = name.trim();
    final cleanCode = cattleGroupCode.trim();
    if (cleanName.isEmpty || cleanCode.isEmpty) {
      throw ArgumentError('Farmer name and member ID are required');
    }
    final duplicate = _snapshot.farmers.any(
      (f) =>
          !f.isDeleted &&
          f.tenantId == tenantId &&
          f.id != farmerId &&
          f.cattleGroupCode.trim().toLowerCase() == cleanCode.toLowerCase(),
    );
    if (duplicate) {
      throw ArgumentError('Member ID $cleanCode already exists');
    }
    late FarmerAccount updated;
    var found = false;
    _snapshot = _snapshot.copyWith(
      farmers: _snapshot.farmers.map((f) {
        if (f.id == farmerId && f.tenantId == tenantId) {
          found = true;
          updated = f.copyWith(
            name: cleanName,
            marathiName:
                marathiName.trim().isEmpty ? cleanName : marathiName.trim(),
            cattleGroupCode: cleanCode,
            phone: phone.trim().isEmpty ? f.phone : phone.trim(),
          );
          return updated;
        }
        return f;
      }).toList(),
    );
    if (!found) {
      throw StateError('Member not found');
    }
    return updated;
  }

  @override
  MemberDeleteEligibility checkFarmerDeleteEligibility({
    required String tenantId,
    required String farmerId,
  }) {
    final memberIssues = _snapshot.feedIssues
        .where((i) => i.tenantId == tenantId && i.farmerId == farmerId)
        .toList();
    final memberPayments = _snapshot.payments
        .where((p) => p.tenantId == tenantId && p.farmerId == farmerId)
        .toList();
    final totalFeed =
        memberIssues.fold<double>(0.0, (sum, i) => sum + i.totalCost);
    final totalPaid =
        memberPayments.fold<double>(0.0, (sum, p) => sum + p.amount);
    final rawPending = totalFeed - totalPaid;
    final pendingBalance = rawPending > 0.01 ? rawPending : 0.0;
    final unsettledBags = memberIssues.fold<double>(
      0.0,
      (sum, i) => sum + i.remainingUnsettledQty,
    );
    return (
      canDelete: pendingBalance <= 0.01,
      pendingBalance: pendingBalance,
      unsettledBags: unsettledBags > 0.001 ? unsettledBags : 0.0,
      totalFeed: totalFeed,
      totalPaid: totalPaid,
    );
  }

  @override
  void deleteFarmer({
    required String tenantId,
    required String farmerId,
  }) {
    final exists = _snapshot.farmers.any(
      (f) => !f.isDeleted && f.id == farmerId && f.tenantId == tenantId,
    );
    if (!exists) {
      throw StateError('Member not found');
    }
    final eligibility = checkFarmerDeleteEligibility(
      tenantId: tenantId,
      farmerId: farmerId,
    );
    if (!eligibility.canDelete) {
      throw StateError(
        'Cannot delete member with pending balance (${eligibility.pendingBalance.toStringAsFixed(2)})',
      );
    }
    // Soft-delete ONLY: preserve the member record (marked isDeleted) and keep
    // all feed issues, payments, and settlement history intact for audits.
    final now = _clockProvider();
    _snapshot = _snapshot.copyWith(
      farmers: _snapshot.farmers.map((f) {
        if (f.id == farmerId && f.tenantId == tenantId) {
          return f.copyWith(isDeleted: true, deletedAt: now);
        }
        return f;
      }).toList(),
    );
  }

  @override
  PaymentRecord recordPayment({
    required String tenantId,
    required String musterCycleId,
    required String farmerId,
    required double amount,
    required DateTime paymentDate,
    required PaymentMode mode,
    String note = '',
  }) {
    if (amount <= 0) {
      throw ArgumentError('Payment amount must be greater than zero');
    }
    final validFarmer = _snapshot.farmers.any(
      (f) => !f.isDeleted && f.id == farmerId && f.tenantId == tenantId,
    );
    final validCycle = _snapshot.musterCycles
        .any((c) => c.id == musterCycleId && c.tenantId == tenantId);
    if (!validFarmer || !validCycle) {
      throw ArgumentError('Invalid tenant farmer or muster cycle');
    }

    final payment = PaymentRecord(
      id: _nextId('pay'),
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      farmerId: farmerId,
      amount: amount,
      paymentDate: paymentDate,
      mode: mode,
      note: note.trim(),
    );
    _snapshot = _snapshot.copyWith(
      payments: [payment, ..._snapshot.payments],
    );
    return payment;
  }

  @override
  List<PaymentRecord> recordBulkPayments({
    required String tenantId,
    required String musterCycleId,
    required List<BulkPaymentItem> entries,
    required DateTime paymentDate,
    required PaymentMode mode,
  }) {
    final cycleExists = _snapshot.musterCycles
        .any((c) => c.id == musterCycleId && c.tenantId == tenantId);
    if (!cycleExists) {
      throw ArgumentError('Muster cycle not found for tenant');
    }
    if (entries.isEmpty) return const [];

    // Validate all entries before mutating state so bulk settlement is atomic.
    for (final entry in entries) {
      if (entry.amount <= 0) {
        throw ArgumentError('Payment amount must be positive');
      }
      final farmerExists = _snapshot.farmers.any(
        (f) => !f.isDeleted && f.id == entry.farmerId && f.tenantId == tenantId,
      );
      if (!farmerExists) {
        throw ArgumentError('Farmer not found for tenant: ${entry.farmerId}');
      }
    }

    final created = <PaymentRecord>[
      for (final entry in entries)
        PaymentRecord(
          id: _nextId('pay'),
          tenantId: tenantId,
          musterCycleId: musterCycleId,
          farmerId: entry.farmerId,
          amount: entry.amount,
          paymentDate: paymentDate,
          mode: mode,
          note: entry.note.trim(),
        ),
    ];
    _snapshot = _snapshot.copyWith(
      payments: [...created.reversed, ..._snapshot.payments],
    );
    return created;
  }

  @override
  MusterCycle settleAndStartNextMusterCycle({
    required String tenantId,
    required String currentCycleId,
  }) {
    final tenantCycles = _snapshot.musterCycles
        .where((c) => c.tenantId == tenantId)
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

    final hasTarget = tenantCycles.any((c) => c.id == currentCycleId);
    if (!hasTarget) {
      throw ArgumentError('Muster cycle not found');
    }

    final tenant = _snapshot.tenants.cast<DairyTenant?>().firstWhere(
          (t) => t?.id == tenantId,
          orElse: () => null,
        );
    final frequency = tenant?.musterFrequency ?? MusterFrequency.days15;

    final isMilkBillOnly =
        tenant?.paymentCollectionMode == DairyPaymentCollectionMode.milkBillDeduction;
    final summaries = computeFarmerMusterSummaries(tenantId, currentCycleId);
    final closingByFarmer = <String, double>{};
    for (final s in summaries) {
      final deferredFeed = s.issueEntries
          .where((e) => e.deferToNextMuster)
          .fold<double>(0.0, (sum, e) => sum + e.totalCost);
      // In milkBillDeduction mode, skip non-deferred feed only when no explicit
      // payment was recorded for this member, avoiding double deduction when
      // settling via Bulk Settle.
      final cycleFeedForCarry = isMilkBillOnly
          ? (s.paymentsReceived > 0.01 ? s.feedTakenAmount : deferredFeed)
          : s.feedTakenAmount;
      final rawClosing =
          s.openingCarryForward + cycleFeedForCarry - s.paymentsReceived;
      closingByFarmer[s.farmer.id] = rawClosing.abs() < 0.01 ? 0.0 : rawClosing;
    }
    final totalOpening =
        summaries.fold(0.0, (sum, s) => sum + s.openingCarryForward);
    final totalFeed =
        summaries.fold(0.0, (sum, s) => sum + s.feedTakenAmount);
    final totalPaid =
        summaries.fold(0.0, (sum, s) => sum + s.paymentsReceived);
    final totalPending =
        summaries.fold(0.0, (sum, s) => sum + s.netPendingBalance);
    final activeCount = summaries
        .where((s) =>
            s.openingCarryForward != 0 ||
            s.feedTakenAmount > 0 ||
            s.paymentsReceived > 0)
        .length;

    final latest = tenantCycles.last;
    final nextStart = latest.endDate.add(const Duration(days: 1));
    final nextCycle = _buildCycleForDate(
      tenantId,
      nextStart,
      MusterStatus.active,
      frequency: frequency,
    );

    final updatedCycles = _snapshot.musterCycles.map((cycle) {
      if (cycle.tenantId == tenantId && cycle.id == currentCycleId) {
        return cycle.copyWith(
          status: MusterStatus.settled,
          totalOpeningCarryForward: totalOpening,
          totalFeedIssuedAmount: totalFeed,
          totalPaymentsReceived: totalPaid,
          totalNetPendingBalance: totalPending,
          activeFarmerCount: activeCount,
          closingCarryForwardByFarmer: closingByFarmer,
        );
      }
      if (cycle.tenantId == tenantId && cycle.status == MusterStatus.active) {
        return cycle.copyWith(status: MusterStatus.settled);
      }
      return cycle;
    }).toList()
      ..add(nextCycle);

    _snapshot = _snapshot.copyWith(musterCycles: updatedCycles);
    return nextCycle;
  }

  @override
  MusterSettlementRecord recordMusterSettlement({
    required String tenantId,
    required String musterCycleId,
    required String periodLabel,
    required DateTime startDate,
    required DateTime endDate,
    required MusterCuttingMode cuttingMode,
    required PaymentMode paymentMode,
    required List<MusterSettlementMemberLine> memberLines,
  }) {
    for (final line in memberLines) {
      if (line.cutBags < -0.001 || line.cutAmount < -0.01) {
        throw ArgumentError('Cut bags/amount cannot be negative');
      }
      if (line.cutBags > line.totalBags + 0.001) {
        throw ArgumentError(
          'Cut bags (${line.cutBags}) exceed available bags (${line.totalBags}) for ${line.farmerNameEn}',
        );
      }
      if (line.cutAmount > line.totalAmount + 0.01) {
        throw ArgumentError(
          'Cut amount exceeds available pending amount for ${line.farmerNameEn}',
        );
      }
    }

    final now = _clockProvider();
    final recordId = _nextId('stl');
    final startDay = DateTime(startDate.year, startDate.month, startDate.day);
    final endDay = DateTime(endDate.year, endDate.month, endDate.day, 23, 59, 59, 999);

    final updatedIssues = List<FeedIssueEntry>.from(_snapshot.feedIssues);
    final createdPayments = <PaymentRecord>[];

    for (final line in memberLines) {
      if (line.cutAmount > 0.009) {
        createdPayments.add(
          PaymentRecord(
            id: _nextId('pay'),
            tenantId: tenantId,
            musterCycleId: musterCycleId,
            farmerId: line.farmerId,
            amount: line.cutAmount,
            paymentDate: now,
            mode: paymentMode,
            note: 'Muster Cut ($periodLabel)',
          ),
        );
      }

      if (line.cutBags <= 0.001 && line.cutAmount <= 0.009) continue;

      // Explicit bag selection from the Details popup (preserves exact chosen
      // dates and each bag's original rate).
      if (line.selectedIssueCuts.isNotEmpty) {
        final byId = <String, int>{};
        for (var i = 0; i < updatedIssues.length; i++) {
          final issue = updatedIssues[i];
          if (issue.tenantId == tenantId &&
              issue.farmerId == line.farmerId &&
              !issue.isFullySettled) {
            byId[issue.id] = i;
          }
        }
        line.selectedIssueCuts.forEach((issueId, cutQty) {
          if (cutQty <= 0.001) return;
          final idx = byId[issueId];
          if (idx == null) return;
          final issue = updatedIssues[idx];
          final avail = issue.remainingUnsettledQty;
          final take = math.min(cutQty, avail);
          if (take > 0.001) {
            updatedIssues[idx] = issue.copyWith(
              settledQty: (issue.settledQty + take).clamp(0.0, issue.quantity),
              settledInRecordId: recordId,
            );
          }
        });
        continue;
      }

      // Default: mark unsettled issues oldest-first (FIFO) within the period,
      // breaking same-timestamp ties deterministically by ID.
      final candidateIndices = <int>[];
      for (var i = 0; i < updatedIssues.length; i++) {
        final issue = updatedIssues[i];
        if (issue.tenantId != tenantId ||
            issue.farmerId != line.farmerId ||
            issue.isFullySettled) {
          continue;
        }
        final inRange = !issue.issuedDate.isBefore(startDay) &&
            !issue.issuedDate.isAfter(endDay);
        final inCycle =
            musterCycleId.isNotEmpty && issue.musterCycleId == musterCycleId;
        if (inRange || inCycle) {
          candidateIndices.add(i);
        }
      }
      candidateIndices.sort((a, b) {
        final cmp = updatedIssues[a].issuedDate.compareTo(
              updatedIssues[b].issuedDate,
            );
        return cmp != 0
            ? cmp
            : updatedIssues[a].id.compareTo(updatedIssues[b].id);
      });

      if (cuttingMode == MusterCuttingMode.bagWise) {
        var remainingBags = line.cutBags;
        for (final idx in candidateIndices) {
          if (remainingBags <= 0.001) break;
          final issue = updatedIssues[idx];
          final avail = issue.remainingUnsettledQty;
          final take = math.min(remainingBags, avail);
          if (take > 0.001) {
            updatedIssues[idx] = issue.copyWith(
              settledQty: (issue.settledQty + take).clamp(0.0, issue.quantity),
              settledInRecordId: recordId,
            );
            remainingBags -= take;
          }
        }
      } else {
        var remainingAmount = line.cutAmount;
        for (final idx in candidateIndices) {
          if (remainingAmount <= 0.01) break;
          final issue = updatedIssues[idx];
          final availAmt = issue.remainingUnsettledAmount;
          if (availAmt <= 0.001 || issue.unitPrice <= 0) continue;
          final takeAmt = math.min(remainingAmount, availAmt);
          final takeQty = availAmt > 0
              ? issue.remainingUnsettledQty * (takeAmt / availAmt)
              : 0.0;
          updatedIssues[idx] = issue.copyWith(
            settledQty: (issue.settledQty + takeQty).clamp(0.0, issue.quantity),
            settledInRecordId: recordId,
          );
          remainingAmount -= takeAmt;
        }
      }
    }

    final totalBags =
        memberLines.fold<double>(0.0, (s, l) => s + l.totalBags);
    final totalAmount =
        memberLines.fold<double>(0.0, (s, l) => s + l.totalAmount);
    final totalCutBags =
        memberLines.fold<double>(0.0, (s, l) => s + l.cutBags);
    final totalCutAmount =
        memberLines.fold<double>(0.0, (s, l) => s + l.cutAmount);
    final totalPendingBags =
        memberLines.fold<double>(0.0, (s, l) => s + l.pendingBags);
    final totalPendingAmount =
        memberLines.fold<double>(0.0, (s, l) => s + l.pendingAmount);

    final record = MusterSettlementRecord(
      id: recordId,
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      periodLabel: periodLabel,
      startDate: startDate,
      endDate: endDate,
      settledAt: now,
      cuttingMode: cuttingMode,
      paymentMode: paymentMode,
      totalMembers: memberLines.length,
      totalBags: totalBags,
      totalAmount: totalAmount,
      totalCutBags: totalCutBags,
      totalCutAmount: totalCutAmount,
      totalPendingBags: totalPendingBags,
      totalPendingAmount: totalPendingAmount,
      memberLines: memberLines,
    );

    _snapshot = _snapshot.copyWith(
      feedIssues: updatedIssues,
      payments: [...createdPayments.reversed, ..._snapshot.payments],
      settlementRecords: [record, ..._snapshot.settlementRecords],
    );
    return record;
  }

  @override
  void updateTenantSettings({
    required String tenantId,
    String? dairyNameEn,
    String? dairyNameMr,
    String? location,
    String? dairyCode,
    required String ownerOrManagerName,
    required String contactNo,
    required MusterFrequency musterFrequency,
    MusterCuttingMode? cuttingMode,
    DairyPaymentCollectionMode? paymentCollectionMode,
    List<int>? musterPaymentDays,
    WhatsAppSendMode? whatsappSendMode,
    String? whatsappWebhookUrl,
    String? whatsappFestivalMessage,
    bool? whatsappFestivalEnabled,
    int? whatsappFestivalDelaySeconds,
    SmsSendMode? smsSendMode,
    String? smsWebhookUrl,
    String? smsFestivalMessage,
    bool? smsFestivalEnabled,
    int? smsFestivalDelaySeconds,
    String? activeManagerId,
  }) {
    final cleanOwner = ownerOrManagerName.trim();
    final cleanPhone = contactNo.trim();
    if (cleanOwner.isEmpty || cleanPhone.isEmpty) {
      throw ArgumentError('Owner/Manager name and contact number are required');
    }

    final cleanNameEn = dairyNameEn?.trim();
    final cleanNameMr = dairyNameMr?.trim();
    final cleanLocation = location?.trim();
    final cleanDairyCode = dairyCode?.trim();
    if ((cleanNameEn != null && cleanNameEn.isEmpty) ||
        (cleanLocation != null && cleanLocation.isEmpty)) {
      throw ArgumentError('Dairy name and location cannot be empty');
    }

    final existingTenant = _snapshot.tenants.cast<DairyTenant?>().firstWhere(
          (t) => t?.id == tenantId,
          orElse: () => null,
        );
    if (existingTenant == null) {
      throw ArgumentError('Tenant not found');
    }

    final updatedTenants = _snapshot.tenants.map((t) {
      if (t.id != tenantId) return t;
      final resolvedNameEn = cleanNameEn ?? t.name;
      final resolvedNameMr = cleanNameMr == null
          ? t.marathiName
          : (cleanNameMr.isEmpty ? resolvedNameEn : cleanNameMr);
      return t.copyWith(
        name: resolvedNameEn,
        marathiName: resolvedNameMr,
        location: cleanLocation ?? t.location,
        dairyCode: cleanDairyCode ?? t.dairyCode,
        ownerName: cleanOwner,
        phone: cleanPhone,
        musterFrequency: musterFrequency,
        cuttingMode: cuttingMode ?? t.cuttingMode,
        paymentCollectionMode: paymentCollectionMode ?? t.paymentCollectionMode,
        musterPaymentDays: musterPaymentDays ?? t.musterPaymentDays,
        whatsappSendMode: whatsappSendMode ?? t.whatsappSendMode,
        whatsappWebhookUrl: whatsappWebhookUrl != null
            ? whatsappWebhookUrl.trim()
            : t.whatsappWebhookUrl,
        whatsappFestivalMessage: whatsappFestivalMessage != null
            ? whatsappFestivalMessage.trim()
            : t.whatsappFestivalMessage,
        whatsappFestivalEnabled:
            whatsappFestivalEnabled ?? t.whatsappFestivalEnabled,
        whatsappFestivalDelaySeconds: whatsappFestivalDelaySeconds != null
            ? whatsappFestivalDelaySeconds.clamp(4, 120)
            : t.whatsappFestivalDelaySeconds,
        smsSendMode: smsSendMode ?? t.smsSendMode,
        smsWebhookUrl:
            smsWebhookUrl != null ? smsWebhookUrl.trim() : t.smsWebhookUrl,
        smsFestivalMessage: smsFestivalMessage != null
            ? smsFestivalMessage.trim()
            : t.smsFestivalMessage,
        smsFestivalEnabled: smsFestivalEnabled ?? t.smsFestivalEnabled,
        smsFestivalDelaySeconds: smsFestivalDelaySeconds != null
            ? smsFestivalDelaySeconds.clamp(2, 120)
            : t.smsFestivalDelaySeconds,
      );
    }).toList();

    final targetManagerId = activeManagerId ??
        _snapshot.managers
            .where((m) => m.tenantId == tenantId && m.isActive)
            .map((m) => m.id)
            .firstOrNull;

    final updatedManagers = _snapshot.managers.map((m) {
      if (m.id == targetManagerId) {
        return m.copyWith(fullName: cleanOwner, phone: cleanPhone);
      }
      return m;
    }).toList();

    var updatedCycles = _snapshot.musterCycles;
    if (existingTenant.musterFrequency != musterFrequency) {
      updatedCycles = _snapshot.musterCycles.map((cycle) {
        if (cycle.tenantId == tenantId && cycle.status == MusterStatus.active) {
          final bounds =
              _computeCycleBounds(cycle.startDate, musterFrequency);
          return cycle.copyWith(
            startDate: bounds.start,
            endDate: bounds.end,
            half: bounds.half,
          );
        }
        return cycle;
      }).toList();
    }

    _snapshot = _snapshot.copyWith(
      tenants: updatedTenants,
      managers: updatedManagers,
      musterCycles: updatedCycles,
    );
  }

  @override
  List<FarmerMusterSummary> computeFarmerMusterSummaries(
    String tenantId,
    String musterCycleId,
  ) {
    final orderedCycles = _snapshot.musterCycles
        .where((c) => c.tenantId == tenantId)
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

    final targetIndex = orderedCycles.indexWhere((c) => c.id == musterCycleId);
    if (targetIndex < 0) return const [];

    final tenant = _snapshot.tenants.cast<DairyTenant?>().firstWhere(
          (t) => t?.id == tenantId,
          orElse: () => null,
        );
    final isMilkBillOnly =
        tenant?.paymentCollectionMode == DairyPaymentCollectionMode.milkBillDeduction;

    final issuesByCycleFarmer = <String, List<FeedIssueEntry>>{};
    for (final issue in _snapshot.feedIssues) {
      if (issue.tenantId != tenantId) continue;
      final key = '${issue.musterCycleId}::${issue.farmerId}';
      (issuesByCycleFarmer[key] ??= []).add(issue);
    }
    final paymentsByCycleFarmer = <String, List<PaymentRecord>>{};
    for (final payment in _snapshot.payments) {
      if (payment.tenantId != tenantId) continue;
      final key = '${payment.musterCycleId}::${payment.farmerId}';
      (paymentsByCycleFarmer[key] ??= []).add(payment);
    }

    final prevClosingMap = targetIndex > 0
        ? orderedCycles[targetIndex - 1].closingCarryForwardByFarmer
        : null;
    final activeOrWithHistory = _snapshot.farmers.where((f) {
      if (f.tenantId != tenantId) return false;
      if (!f.isDeleted) return true;
      final key = '$musterCycleId::${f.id}';
      final hasCycleIssues = (issuesByCycleFarmer[key] ?? const []).isNotEmpty;
      final hasCyclePayments =
          (paymentsByCycleFarmer[key] ?? const []).isNotEmpty;
      final hasPrevClosing =
          prevClosingMap != null && (prevClosingMap[f.id] ?? 0.0).abs() > 0.01;
      return hasCycleIssues || hasCyclePayments || hasPrevClosing;
    }).toList();

    return activeOrWithHistory.map((farmer) {
      var carryForward = 0.0;
      if (prevClosingMap != null) {
        carryForward = prevClosingMap[farmer.id] ?? 0.0;
      } else {
        for (var i = 0; i < targetIndex; i++) {
          final prevCycleId = orderedCycles[i].id;
          final key = '$prevCycleId::${farmer.id}';
          final prevIssues = issuesByCycleFarmer[key] ?? const [];
          final prevPaid = (paymentsByCycleFarmer[key] ?? const [])
              .fold<double>(0.0, (sum, p) => sum + p.amount);
          final allPrevFeed =
              prevIssues.fold<double>(0.0, (sum, e) => sum + e.totalCost);
          final deferredPrevFeed = prevIssues
              .where((e) => e.deferToNextMuster)
              .fold<double>(0.0, (sum, e) => sum + e.totalCost);
          final prevFeed = isMilkBillOnly
              ? (prevPaid > 0.01 ? allPrevFeed : deferredPrevFeed)
              : allPrevFeed;
          carryForward = carryForward + prevFeed - prevPaid;
        }
      }

      final targetKey = '$musterCycleId::${farmer.id}';
      final cycleIssues = List<FeedIssueEntry>.from(
        issuesByCycleFarmer[targetKey] ?? const [],
      )..sort((a, b) => b.issuedDate.compareTo(a.issuedDate));

      final cyclePayments = List<PaymentRecord>.from(
        paymentsByCycleFarmer[targetKey] ?? const [],
      )..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

      final feedTaken =
          cycleIssues.fold<double>(0.0, (sum, e) => sum + e.totalCost);
      final paid =
          cyclePayments.fold<double>(0.0, (sum, p) => sum + p.amount);
      final cleanedCarry = carryForward.abs() < 0.01 ? 0.0 : carryForward;
      final rawPending = cleanedCarry + feedTaken - paid;
      final netPending = rawPending <= 0.01 ? 0.0 : rawPending;

      return FarmerMusterSummary(
        farmer: farmer,
        musterCycleId: musterCycleId,
        openingCarryForward: cleanedCarry,
        feedTakenAmount: feedTaken,
        paymentsReceived: paid,
        netPendingBalance: netPending,
        issueEntries: cycleIssues,
        paymentRecords: cyclePayments,
      );
    }).toList();
  }

  @override
  MusterCycleTotals? computeMusterCycleTotals(
    String tenantId,
    String musterCycleId,
  ) {
    final cycle = _snapshot.musterCycles.cast<MusterCycle?>().firstWhere(
          (c) => c?.id == musterCycleId && c?.tenantId == tenantId,
          orElse: () => null,
        );
    if (cycle == null) return null;
    if (cycle.status == MusterStatus.settled && cycle.hasPrecomputedTotals) {
      return MusterCycleTotals(
        cycle: cycle,
        totalOpeningCarryForward: cycle.totalOpeningCarryForward!,
        totalFeedIssuedAmount: cycle.totalFeedIssuedAmount!,
        totalPaymentsReceived: cycle.totalPaymentsReceived!,
        totalNetPendingBalance: cycle.totalNetPendingBalance!,
        activeFarmerCount: cycle.activeFarmerCount!,
      );
    }

    final summaries = computeFarmerMusterSummaries(tenantId, musterCycleId);
    return MusterCycleTotals(
      cycle: cycle,
      totalOpeningCarryForward:
          summaries.fold(0.0, (sum, s) => sum + s.openingCarryForward),
      totalFeedIssuedAmount:
          summaries.fold(0.0, (sum, s) => sum + s.feedTakenAmount),
      totalPaymentsReceived:
          summaries.fold(0.0, (sum, s) => sum + s.paymentsReceived),
      totalNetPendingBalance:
          summaries.fold(0.0, (sum, s) => sum + s.netPendingBalance),
      activeFarmerCount: summaries
          .where((s) =>
              s.openingCarryForward != 0 ||
              s.feedTakenAmount > 0 ||
              s.paymentsReceived > 0)
          .length,
    );
  }

  MusterSlotBounds _computeCycleBounds(
    DateTime date,
    MusterFrequency frequency,
  ) {
    return MusterCalendarHelper.boundsForDate(date, frequency);
  }

  MusterCycle _buildCycleForDate(
    String tenantId,
    DateTime date,
    MusterStatus status, {
    MusterFrequency frequency = MusterFrequency.days15,
  }) {
    final bounds = _computeCycleBounds(date, frequency);
    return MusterCycle(
      id: _nextId('mus'),
      tenantId: tenantId,
      startDate: bounds.start,
      endDate: bounds.end,
      half: bounds.half,
      status: status,
    );
  }

  @override
  void updateBackupSettings({
    required String tenantId,
    required BackupFrequency backupFrequency,
    required String backupEmail,
    DateTime? lastBackupAt,
  }) {
    final cleanEmail = backupEmail.trim();
    _snapshot = _snapshot.copyWith(
      tenants: _snapshot.tenants.map((t) {
        if (t.id != tenantId) return t;
        return t.copyWith(
          backupFrequency: backupFrequency,
          backupEmail: cleanEmail,
          lastBackupAt: lastBackupAt ?? t.lastBackupAt,
        );
      }).toList(),
    );
  }

  @override
  Map<String, dynamic> exportTenantBackupData(String tenantId) {
    final tenant = _snapshot.tenants.cast<DairyTenant?>().firstWhere(
          (t) => t?.id == tenantId,
          orElse: () => null,
        );
    if (tenant == null) {
      throw ArgumentError('Tenant not found');
    }
    final since = tenant.lastBackupAt;
    final isFirstBackup = since == null;

    final managers = isFirstBackup
        ? _snapshot.managers
            .where((m) => !m.isDeleted && m.tenantId == tenantId)
            .map((m) => m.toMap())
            .toList()
        : <Map<String, dynamic>>[];
    final farmers = isFirstBackup
        ? _snapshot.farmers
            .where((f) => !f.isDeleted && f.tenantId == tenantId)
            .map((f) => f.toMap())
            .toList()
        : <Map<String, dynamic>>[];
    final feedItems = _snapshot.feedItems
        .where(
          (f) =>
              !f.isDeleted &&
              f.tenantId == tenantId &&
              (since == null || f.updatedAt.isAfter(since)),
        )
        .map((f) => f.toMap())
        .toList();
    final musterCycles = _snapshot.musterCycles
        .where(
          (c) =>
              c.tenantId == tenantId &&
              (since == null || c.startDate.isAfter(since)),
        )
        .map((c) => c.toMap())
        .toList();
    final feedIssues = _snapshot.feedIssues
        .where(
          (e) =>
              e.tenantId == tenantId &&
              (since == null || e.issuedDate.isAfter(since)),
        )
        .map((e) => e.toMap())
        .toList();
    final restockEntries = _snapshot.restockEntries
        .where(
          (r) =>
              r.tenantId == tenantId &&
              (since == null || r.restockDate.isAfter(since)),
        )
        .map((r) => r.toMap())
        .toList();
    final payments = _snapshot.payments
        .where(
          (p) =>
              p.tenantId == tenantId &&
              (since == null || p.paymentDate.isAfter(since)),
        )
        .map((p) => p.toMap())
        .toList();

    return {
      'backupVersion': 2,
      'app': 'DairyBook',
      'incremental': !isFirstBackup,
      if (since != null) 'since': since.toIso8601String(),
      'exportedAt': _clockProvider().toIso8601String(),
      'schedule': tenant.backupFrequency.name,
      'musterFrequency': tenant.musterFrequency.name,
      'backupEmail': tenant.backupEmail,
      'tenantId': tenant.id,
      'tenant': tenant.toMap(),
      'managers': managers,
      'farmers': farmers,
      'feedItems': feedItems,
      'musterCycles': musterCycles,
      'feedIssues': feedIssues,
      'restockEntries': restockEntries,
      'payments': payments,
      'counts': {
        'managers': managers.length,
        'farmers': farmers.length,
        'feedItems': feedItems.length,
        'musterCycles': musterCycles.length,
        'feedIssues': feedIssues.length,
        'restockEntries': restockEntries.length,
        'payments': payments.length,
      },
    };
  }

  @override
  Map<String, dynamic> exportFullTenantBackupData(String tenantId) {
    final tenant = _snapshot.tenants.cast<DairyTenant?>().firstWhere(
          (t) => t?.id == tenantId,
          orElse: () => null,
        );
    if (tenant == null) {
      throw ArgumentError('Tenant not found');
    }
    // Full database export for the tenant (all non-deleted records, no secrets).
    final managers = _snapshot.managers
        .where((m) => !m.isDeleted && m.tenantId == tenantId)
        .map((m) {
          final map = m.toMap();
          map.remove('password');
          return map;
        })
        .toList();
    final farmers = _snapshot.farmers
        .where((f) => f.tenantId == tenantId)
        .map((f) => f.toMap())
        .toList();
    final feedItems = _snapshot.feedItems
        .where((f) => !f.isDeleted && f.tenantId == tenantId)
        .map((f) => f.toMap())
        .toList();
    final musterCycles = _snapshot.musterCycles
        .where((c) => c.tenantId == tenantId)
        .map((c) => c.toMap())
        .toList();
    final feedIssues = _snapshot.feedIssues
        .where((e) => e.tenantId == tenantId)
        .map((e) => e.toMap())
        .toList();
    final restockEntries = _snapshot.restockEntries
        .where((r) => r.tenantId == tenantId)
        .map((r) => r.toMap())
        .toList();
    final payments = _snapshot.payments
        .where((p) => p.tenantId == tenantId)
        .map((p) => p.toMap())
        .toList();
    final settlementRecords = _snapshot.settlementRecords
        .where((s) => s.tenantId == tenantId)
        .map((s) => s.toMap())
        .toList();

    final tenantMap = tenant.toMap()
      ..remove('whatsappWebhookUrl')
      ..remove('smsWebhookUrl');

    return {
      'tenantId': tenant.id,
      'tenant': tenantMap,
      'managers': managers,
      'farmers': farmers,
      'feedItems': feedItems,
      'musterCycles': musterCycles,
      'feedIssues': feedIssues,
      'restockEntries': restockEntries,
      'payments': payments,
      'settlementRecords': settlementRecords,
      'counts': {
        'managers': managers.length,
        'farmers': farmers.length,
        'feedItems': feedItems.length,
        'musterCycles': musterCycles.length,
        'feedIssues': feedIssues.length,
        'restockEntries': restockEntries.length,
        'payments': payments.length,
        'settlementRecords': settlementRecords.length,
      },
    };
  }

  @override
  bool restoreTenantBackupData({
    required String tenantId,
    required Map<String, dynamic> backupMap,
  }) {
    final rawTenant = backupMap['tenant'];
    if (rawTenant is! Map) return false;

    final existingTenant = _snapshot.tenants.cast<DairyTenant?>().firstWhere(
          (t) => t?.id == tenantId,
          orElse: () => null,
        );
    final parsedTenantBase =
        DairyTenant.fromMap(Map<String, dynamic>.from(rawTenant))
            .copyWith(id: tenantId);
    // Preserve local webhook secrets when restoring scrubbed backups.
    final parsedTenant = parsedTenantBase.copyWith(
      whatsappWebhookUrl: parsedTenantBase.whatsappWebhookUrl.isNotEmpty
          ? parsedTenantBase.whatsappWebhookUrl
          : (existingTenant?.whatsappWebhookUrl ?? ''),
      smsWebhookUrl: parsedTenantBase.smsWebhookUrl.isNotEmpty
          ? parsedTenantBase.smsWebhookUrl
          : (existingTenant?.smsWebhookUrl ?? ''),
    );

    final existingManagers = _snapshot.managers
        .where((m) => m.tenantId == tenantId)
        .toList();
    final existingPasswordById = {
      for (final m in existingManagers)
        if (m.password.isNotEmpty) m.id: m.password,
    };
    final existingPasswordByEmail = {
      for (final m in existingManagers)
        if (m.email.isNotEmpty && m.password.isNotEmpty)
          m.email.toLowerCase(): m.password,
    };

    List<T> parseList<T>(
      String key,
      T Function(Map<String, dynamic>) builder,
    ) {
      final raw = backupMap[key];
      if (raw is! List) return <T>[];
      return raw
          .whereType<Map>()
          .map((e) => builder(Map<String, dynamic>.from(e)))
          .toList();
    }

    final restoredManagers = parseList(
      'managers',
      (m) {
        final parsed = ManagerProfile.fromMap({...m, 'tenantId': tenantId});
        if (parsed.password.isNotEmpty) return parsed;
        final preserved = existingPasswordById[parsed.id] ??
            existingPasswordByEmail[parsed.email.toLowerCase()] ??
            '';
        return parsed.copyWith(password: preserved);
      },
    );
    final restoredFarmers = parseList(
      'farmers',
      (m) => FarmerAccount.fromMap({...m, 'tenantId': tenantId}),
    );
    final restoredFeeds = parseList(
      'feedItems',
      (m) => FeedItem.fromMap({...m, 'tenantId': tenantId}),
    );
    final restoredCycles = parseList(
      'musterCycles',
      (m) => MusterCycle.fromMap({...m, 'tenantId': tenantId}),
    );
    final restoredIssues = parseList(
      'feedIssues',
      (m) => FeedIssueEntry.fromMap({...m, 'tenantId': tenantId}),
    );
    final restoredRestocks = parseList(
      'restockEntries',
      (m) => StockRestockEntry.fromMap({...m, 'tenantId': tenantId}),
    );
    final restoredPayments = parseList(
      'payments',
      (m) => PaymentRecord.fromMap({...m, 'tenantId': tenantId}),
    );
    final restoredSettlements = parseList(
      'settlementRecords',
      (m) => MusterSettlementRecord.fromMap({...m, 'tenantId': tenantId}),
    );

    _snapshot = _snapshot.copyWith(
      tenants: [
        ..._snapshot.tenants.where((t) => t.id != tenantId),
        parsedTenant,
      ],
      managers: [
        ..._snapshot.managers.where((m) => m.tenantId != tenantId),
        ...restoredManagers,
      ],
      farmers: [
        ..._snapshot.farmers.where((f) => f.tenantId != tenantId),
        ...restoredFarmers,
      ],
      feedItems: [
        ..._snapshot.feedItems.where((f) => f.tenantId != tenantId),
        ...restoredFeeds,
      ],
      musterCycles: [
        ..._snapshot.musterCycles.where((c) => c.tenantId != tenantId),
        ...restoredCycles,
      ],
      feedIssues: [
        ..._snapshot.feedIssues.where((i) => i.tenantId != tenantId),
        ...restoredIssues,
      ],
      restockEntries: [
        ..._snapshot.restockEntries.where((r) => r.tenantId != tenantId),
        ...restoredRestocks,
      ],
      payments: [
        ..._snapshot.payments.where((p) => p.tenantId != tenantId),
        ...restoredPayments,
      ],
      settlementRecords: [
        ..._snapshot.settlementRecords.where((s) => s.tenantId != tenantId),
        ...restoredSettlements,
      ],
    );
    return true;
  }

  @override
  Future<void> clearAllTenantData(String tenantId) async {
    final tenant = _snapshot.tenants.cast<DairyTenant?>().firstWhere(
          (t) => t?.id == tenantId,
          orElse: () => null,
        );
    if (tenant == null) {
      throw ArgumentError('Tenant not found');
    }
    final freshCycle = _buildCycleForDate(
      tenantId,
      _clockProvider(),
      MusterStatus.active,
      frequency: tenant.musterFrequency,
    );
    _snapshot = _snapshot.copyWith(
      farmers: _snapshot.farmers.where((f) => f.tenantId != tenantId).toList(),
      feedItems:
          _snapshot.feedItems.where((f) => f.tenantId != tenantId).toList(),
      feedIssues:
          _snapshot.feedIssues.where((i) => i.tenantId != tenantId).toList(),
      restockEntries:
          _snapshot.restockEntries.where((r) => r.tenantId != tenantId).toList(),
      payments:
          _snapshot.payments.where((p) => p.tenantId != tenantId).toList(),
      settlementRecords: _snapshot.settlementRecords
          .where((s) => s.tenantId != tenantId)
          .toList(),
      musterCycles: [
        ..._snapshot.musterCycles.where((c) => c.tenantId != tenantId),
        freshCycle,
      ],
    );
  }

  @override
  void setActiveTenantScope(String? tenantId) {}

  @override
  Future<bool> loadMoreFeedIssues(String tenantId, {int limit = 50}) async =>
      false;

  @override
  Future<bool> loadMorePayments(String tenantId, {int limit = 50}) async =>
      false;

  @override
  Future<bool> loadMoreRestockEntries(String tenantId, {int limit = 50}) async =>
      false;

  @override
  Future<bool> loadMoreMusterCycles(String tenantId, {int limit = 24}) async =>
      false;
}

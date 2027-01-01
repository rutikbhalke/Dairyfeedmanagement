import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';
import 'dairy_repository.dart';
import 'in_memory_dairy_repository.dart';

/// Cloud Firestore-backed repository with optimistic local state and live sync.
class FirestoreDairyRepository implements DairyRepository {
  FirestoreDairyRepository({
    FirebaseFirestore? firestore,
    DateTime Function()? clockProvider,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _delegate = InMemoryDairyRepository(
          initialSnapshot: const DairyStateSnapshot(),
          clockProvider: clockProvider ?? DateTime.now,
          useTimestampIds: true,
        );

  static const String _colTenants = 'tenants';
  static const String _colManagers = 'managers';
  static const String _colFeedItems = 'feed_items';
  static const String _colFarmers = 'farmers';
  static const String _colMusterCycles = 'muster_cycles';
  static const String _colFeedIssues = 'feed_issues';
  static const String _colRestockEntries = 'restock_entries';
  static const String _colPayments = 'payments';
  static const String _colSettlementRecords = 'settlement_records';
  static const String _adminProfileTenantMarker = '__admin_profile__';
  static const String _adminProfileDocPrefix = 'admin_profile__';

  final FirebaseFirestore _firestore;
  final InMemoryDairyRepository _delegate;
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _globalSubscriptions = [];
  final List<StreamSubscription<QuerySnapshot<Map<String, dynamic>>>>
      _tenantSubscriptions = [];

  String? _activeTenantScope;
  DocumentSnapshot<Map<String, dynamic>>? _lastFeedIssueDoc;
  DocumentSnapshot<Map<String, dynamic>>? _lastPaymentDoc;
  DocumentSnapshot<Map<String, dynamic>>? _lastRestockDoc;
  DocumentSnapshot<Map<String, dynamic>>? _lastCycleDoc;
  bool _hasMoreFeedIssues = false;
  bool _hasMorePayments = false;
  bool _hasMoreRestocks = false;
  bool _hasMoreCycles = false;
  final List<FeedIssueEntry> _pagedFeedIssues = [];
  final List<PaymentRecord> _pagedPayments = [];
  final List<StockRestockEntry> _pagedRestocks = [];
  final List<MusterCycle> _pagedCycles = [];

  static const int _defaultIssuePageSize = 150;
  static const int _defaultPaymentPageSize = 150;
  static const int _defaultRestockPageSize = 50;
  static const int _defaultCyclePageSize = 36;

  VoidCallback? onSnapshotChanged;
  void Function(String message)? onSyncError;

  Future<void> _writeQueue = Future<void>.value();
  bool _initialized = false;

  @override
  DairyStateSnapshot get snapshot => _delegate.snapshot;

  ({List<ManagerProfile> managers, Map<String, String> adminNames})
      _partitionManagerDocs(
    List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
  ) {
    final managers = <ManagerProfile>[];
    final adminNames = <String, String>{};
    for (final doc in docs) {
      final data = doc.data();
      final tenantId = (data['tenantId'] as String? ?? '').trim();
      if (tenantId == _adminProfileTenantMarker ||
          doc.id.startsWith(_adminProfileDocPrefix)) {
        final email = (data['email'] as String? ?? '').trim().toLowerCase();
        final fullName = (data['fullName'] as String? ?? '').trim();
        if (email.isNotEmpty && fullName.isNotEmpty) {
          adminNames[email] = fullName;
        }
      } else {
        managers.add(ManagerProfile.fromMap(_withDocId(doc)));
      }
    }
    return (managers: managers, adminNames: adminNames);
  }

  /// Enables offline persistence and attaches lightweight global listeners
  /// (`tenants` & `managers`) without double-reading or streaming all dairies'
  /// historical transactions upfront.
  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _firestore.settings = const Settings(
        persistenceEnabled: true,
        cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
      );
    } catch (_) {
      // Settings may already be locked or unsupported in test environments.
    }

    final tenantsReady = Completer<void>();
    final managersReady = Completer<void>();

    _globalSubscriptions.add(
      _firestore.collection(_colTenants).snapshots().listen(
        (querySnap) {
          if (!querySnap.metadata.hasPendingWrites || !tenantsReady.isCompleted) {
            final items = querySnap.docs
                .map((doc) => DairyTenant.fromMap(_withDocId(doc)))
                .where((t) => !t.isDeleted)
                .toList();
            _delegate.replaceSnapshot(
              _delegate.snapshot.copyWith(tenants: items),
            );
            onSnapshotChanged?.call();
          }
          if (!tenantsReady.isCompleted) tenantsReady.complete();
        },
        onError: (Object error) {
          if (!tenantsReady.isCompleted) tenantsReady.complete();
          onSyncError?.call(error.toString());
        },
      ),
    );

    _globalSubscriptions.add(
      _firestore.collection(_colManagers).snapshots().listen(
        (querySnap) {
          if (!querySnap.metadata.hasPendingWrites || !managersReady.isCompleted) {
            final partitioned = _partitionManagerDocs(querySnap.docs);
            _delegate.replaceSnapshot(
              _delegate.snapshot.copyWith(
                managers:
                    partitioned.managers.where((m) => !m.isDeleted).toList(),
                adminNames: partitioned.adminNames,
              ),
            );
            onSnapshotChanged?.call();
          }
          if (!managersReady.isCompleted) managersReady.complete();
        },
        onError: (Object error) {
          if (!managersReady.isCompleted) managersReady.complete();
          onSyncError?.call(error.toString());
        },
      ),
    );

    await Future.wait([tenantsReady.future, managersReady.future]);
    _initialized = true;
  }

  Map<String, dynamic> _withDocId(
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if ((data['id'] as String?)?.isNotEmpty ?? false) {
      return data;
    }
    return {...data, 'id': doc.id};
  }

  @override
  void setActiveTenantScope(String? tenantId) {
    final normalized = (tenantId ?? '').trim();
    final target = normalized.isEmpty ? null : normalized;
    if (_activeTenantScope == target) return;

    _activeTenantScope = target;
    for (final sub in _tenantSubscriptions) {
      sub.cancel();
    }
    _tenantSubscriptions.clear();
    _lastFeedIssueDoc = null;
    _lastPaymentDoc = null;
    _lastRestockDoc = null;
    _lastCycleDoc = null;
    _hasMoreFeedIssues = false;
    _hasMorePayments = false;
    _hasMoreRestocks = false;
    _hasMoreCycles = false;
    _pagedFeedIssues.clear();
    _pagedPayments.clear();
    _pagedRestocks.clear();
    _pagedCycles.clear();

    // Clear previous tenant slices immediately so cross-tenant data never leaks.
    _delegate.replaceSnapshot(
      _delegate.snapshot.copyWith(
        feedItems: const [],
        farmers: const [],
        musterCycles: const [],
        feedIssues: const [],
        restockEntries: const [],
        payments: const [],
      ),
    );

    if (target == null) return;

    _listenTenantCollection<FeedItem>(
      collectionName: _colFeedItems,
      tenantId: target,
      fromMap: (map) => FeedItem.fromMap(map),
      applySlice: (items, _) => _delegate.snapshot.copyWith(
        feedItems: items.where((f) => !f.isDeleted).toList(),
      ),
    );
    _listenTenantCollection<FarmerAccount>(
      collectionName: _colFarmers,
      tenantId: target,
      fromMap: (map) => FarmerAccount.fromMap(map),
      applySlice: (items, _) => _delegate.snapshot.copyWith(
        farmers: items.where((f) => !f.isDeleted).toList(),
      ),
    );
    _listenTenantCollection<MusterCycle>(
      collectionName: _colMusterCycles,
      tenantId: target,
      orderByField: 'startDate',
      limit: _defaultCyclePageSize,
      fromMap: (map) => MusterCycle.fromMap(map),
      applySlice: (items, docs) {
        _lastCycleDoc = docs.isNotEmpty ? docs.last : null;
        _hasMoreCycles = docs.length >= _defaultCyclePageSize;
        final merged = _mergeById(items, _pagedCycles, (c) => c.id);
        return _delegate.snapshot.copyWith(musterCycles: merged);
      },
    );
    _listenTenantCollection<FeedIssueEntry>(
      collectionName: _colFeedIssues,
      tenantId: target,
      orderByField: 'issuedDate',
      limit: _defaultIssuePageSize,
      fromMap: (map) => FeedIssueEntry.fromMap(map),
      applySlice: (items, docs) {
        _lastFeedIssueDoc = docs.isNotEmpty ? docs.last : null;
        _hasMoreFeedIssues = docs.length >= _defaultIssuePageSize;
        final merged = _mergeById(items, _pagedFeedIssues, (i) => i.id);
        return _delegate.snapshot.copyWith(feedIssues: merged);
      },
    );
    _listenTenantCollection<StockRestockEntry>(
      collectionName: _colRestockEntries,
      tenantId: target,
      orderByField: 'restockDate',
      limit: _defaultRestockPageSize,
      fromMap: (map) => StockRestockEntry.fromMap(map),
      applySlice: (items, docs) {
        _lastRestockDoc = docs.isNotEmpty ? docs.last : null;
        _hasMoreRestocks = docs.length >= _defaultRestockPageSize;
        final merged = _mergeById(items, _pagedRestocks, (r) => r.id);
        return _delegate.snapshot.copyWith(restockEntries: merged);
      },
    );
    _listenTenantCollection<PaymentRecord>(
      collectionName: _colPayments,
      tenantId: target,
      orderByField: 'paymentDate',
      limit: _defaultPaymentPageSize,
      fromMap: (map) => PaymentRecord.fromMap(map),
      applySlice: (items, docs) {
        _lastPaymentDoc = docs.isNotEmpty ? docs.last : null;
        _hasMorePayments = docs.length >= _defaultPaymentPageSize;
        final merged = _mergeById(items, _pagedPayments, (p) => p.id);
        return _delegate.snapshot.copyWith(payments: merged);
      },
    );
    _listenTenantCollection<MusterSettlementRecord>(
      collectionName: _colSettlementRecords,
      tenantId: target,
      fromMap: (map) => MusterSettlementRecord.fromMap(map),
      applySlice: (items, _) {
        final sorted = List<MusterSettlementRecord>.from(items)
          ..sort((a, b) => b.settledAt.compareTo(a.settledAt));
        return _delegate.snapshot.copyWith(settlementRecords: sorted);
      },
    );
  }

  List<T> _mergeById<T>(
    List<T> primary,
    List<T> paged,
    String Function(T) idOf,
  ) {
    if (paged.isEmpty) return primary;
    final seen = <String>{for (final item in primary) idOf(item)};
    final merged = List<T>.from(primary);
    for (final item in paged) {
      if (seen.add(idOf(item))) {
        merged.add(item);
      }
    }
    return merged;
  }

  void _listenTenantCollection<T>({
    required String collectionName,
    required String tenantId,
    String? orderByField,
    int? limit,
    required T Function(Map<String, dynamic>) fromMap,
    required DairyStateSnapshot Function(
      List<T>,
      List<QueryDocumentSnapshot<Map<String, dynamic>>>,
    ) applySlice,
  }) {
    Query<Map<String, dynamic>> query = _firestore
        .collection(collectionName)
        .where('tenantId', isEqualTo: tenantId);
    if (orderByField != null) {
      query = query.orderBy(orderByField, descending: true);
    }
    if (limit != null) {
      query = query.limit(limit);
    }
    final sub = query.snapshots().listen(
      (querySnap) {
        if (querySnap.metadata.hasPendingWrites) return;
        final items =
            querySnap.docs.map((doc) => fromMap(_withDocId(doc))).toList();
        _delegate.replaceSnapshot(applySlice(items, querySnap.docs));
        onSnapshotChanged?.call();
      },
      onError: (Object error) {
        onSyncError?.call(error.toString());
      },
    );
    _tenantSubscriptions.add(sub);
  }

  @override
  Future<bool> loadMoreFeedIssues(String tenantId, {int limit = 50}) async {
    if (!_hasMoreFeedIssues || _lastFeedIssueDoc == null) return false;
    final snap = await _firestore
        .collection(_colFeedIssues)
        .where('tenantId', isEqualTo: tenantId)
        .orderBy('issuedDate', descending: true)
        .startAfterDocument(_lastFeedIssueDoc!)
        .limit(limit)
        .get();
    if (snap.docs.isEmpty) {
      _hasMoreFeedIssues = false;
      return false;
    }
    _lastFeedIssueDoc = snap.docs.last;
    _hasMoreFeedIssues = snap.docs.length >= limit;
    final more = snap.docs
        .map((d) => FeedIssueEntry.fromMap(_withDocId(d)))
        .toList();
    _pagedFeedIssues.addAll(more);
    final merged = _mergeById(
      _delegate.snapshot.feedIssues,
      more,
      (i) => i.id,
    );
    _delegate.replaceSnapshot(_delegate.snapshot.copyWith(feedIssues: merged));
    onSnapshotChanged?.call();
    return true;
  }

  @override
  Future<bool> loadMorePayments(String tenantId, {int limit = 50}) async {
    if (!_hasMorePayments || _lastPaymentDoc == null) return false;
    final snap = await _firestore
        .collection(_colPayments)
        .where('tenantId', isEqualTo: tenantId)
        .orderBy('paymentDate', descending: true)
        .startAfterDocument(_lastPaymentDoc!)
        .limit(limit)
        .get();
    if (snap.docs.isEmpty) {
      _hasMorePayments = false;
      return false;
    }
    _lastPaymentDoc = snap.docs.last;
    _hasMorePayments = snap.docs.length >= limit;
    final more =
        snap.docs.map((d) => PaymentRecord.fromMap(_withDocId(d))).toList();
    _pagedPayments.addAll(more);
    final merged = _mergeById(
      _delegate.snapshot.payments,
      more,
      (p) => p.id,
    );
    _delegate.replaceSnapshot(_delegate.snapshot.copyWith(payments: merged));
    onSnapshotChanged?.call();
    return true;
  }

  @override
  Future<bool> loadMoreRestockEntries(String tenantId, {int limit = 50}) async {
    if (!_hasMoreRestocks || _lastRestockDoc == null) return false;
    final snap = await _firestore
        .collection(_colRestockEntries)
        .where('tenantId', isEqualTo: tenantId)
        .orderBy('restockDate', descending: true)
        .startAfterDocument(_lastRestockDoc!)
        .limit(limit)
        .get();
    if (snap.docs.isEmpty) {
      _hasMoreRestocks = false;
      return false;
    }
    _lastRestockDoc = snap.docs.last;
    _hasMoreRestocks = snap.docs.length >= limit;
    final more = snap.docs
        .map((d) => StockRestockEntry.fromMap(_withDocId(d)))
        .toList();
    _pagedRestocks.addAll(more);
    final merged = _mergeById(
      _delegate.snapshot.restockEntries,
      more,
      (r) => r.id,
    );
    _delegate
        .replaceSnapshot(_delegate.snapshot.copyWith(restockEntries: merged));
    onSnapshotChanged?.call();
    return true;
  }

  @override
  Future<bool> loadMoreMusterCycles(String tenantId, {int limit = 24}) async {
    if (!_hasMoreCycles || _lastCycleDoc == null) return false;
    final snap = await _firestore
        .collection(_colMusterCycles)
        .where('tenantId', isEqualTo: tenantId)
        .orderBy('startDate', descending: true)
        .startAfterDocument(_lastCycleDoc!)
        .limit(limit)
        .get();
    if (snap.docs.isEmpty) {
      _hasMoreCycles = false;
      return false;
    }
    _lastCycleDoc = snap.docs.last;
    _hasMoreCycles = snap.docs.length >= limit;
    final more =
        snap.docs.map((d) => MusterCycle.fromMap(_withDocId(d))).toList();
    _pagedCycles.addAll(more);
    final merged = _mergeById(
      _delegate.snapshot.musterCycles,
      more,
      (c) => c.id,
    );
    _delegate
        .replaceSnapshot(_delegate.snapshot.copyWith(musterCycles: merged));
    onSnapshotChanged?.call();
    return true;
  }

  void _enqueueWrite(Future<void> Function() action) {
    _writeQueue = _writeQueue.then((_) => action()).catchError((Object error) {
      debugPrint('Firestore write error: $error');
      onSyncError?.call(error.toString());
    });
  }

  /// Waits for any queued Firestore writes to finish.
  Future<void> flushPendingWrites() => _writeQueue;

  Future<void> dispose() async {
    for (final sub in _globalSubscriptions) {
      await sub.cancel();
    }
    _globalSubscriptions.clear();
    for (final sub in _tenantSubscriptions) {
      await sub.cancel();
    }
    _tenantSubscriptions.clear();
  }

  @override
  void saveAdminName({
    required String email,
    required String name,
  }) {
    final cleanEmail = email.trim().toLowerCase();
    final cleanName = name.trim();
    if (cleanEmail.isEmpty || cleanName.isEmpty) return;
    _delegate.saveAdminName(email: cleanEmail, name: cleanName);
    final docId = '$_adminProfileDocPrefix$cleanEmail';
    _enqueueWrite(
      () => _firestore.collection(_colManagers).doc(docId).set(
        {
          'id': docId,
          'tenantId': _adminProfileTenantMarker,
          'fullName': cleanName,
          'email': cleanEmail,
          'phone': '',
          'password': '',
          'isActive': true,
        },
        SetOptions(merge: true),
      ),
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
    final tenant = _delegate.createTenant(
      name: name,
      marathiName: marathiName,
      location: location,
      phone: phone,
      initialManagerName: initialManagerName,
      initialManagerPhone: initialManagerPhone,
      initialManagerEmail: initialManagerEmail,
      initialManagerPassword: initialManagerPassword,
    );
    final snap = _delegate.snapshot;
    final createdManagers =
        snap.managers.where((m) => m.tenantId == tenant.id).toList();
    final createdCycles =
        snap.musterCycles.where((c) => c.tenantId == tenant.id).toList();
    final createdFeeds =
        snap.feedItems.where((f) => f.tenantId == tenant.id).toList();

    _enqueueWrite(() async {
      final batch = _firestore.batch();
      batch.set(
        _firestore.collection(_colTenants).doc(tenant.id),
        tenant.toMap(),
      );
      for (final m in createdManagers) {
        batch.set(_firestore.collection(_colManagers).doc(m.id), m.toMap());
      }
      for (final c in createdCycles) {
        batch.set(_firestore.collection(_colMusterCycles).doc(c.id), c.toMap());
      }
      for (final f in createdFeeds) {
        batch.set(_firestore.collection(_colFeedItems).doc(f.id), f.toMap());
      }
      await batch.commit();
    });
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
    final profile = _delegate.addManager(
      tenantId: tenantId,
      fullName: fullName,
      phone: phone,
      email: email,
      password: password,
    );
    _enqueueWrite(
      () => _firestore
          .collection(_colManagers)
          .doc(profile.id)
          .set(profile.toMap()),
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
    _delegate.updateManager(
      managerId: managerId,
      fullName: fullName,
      phone: phone,
      email: email,
      password: password,
    );
    final updated = _delegate.snapshot.managers
        .cast<ManagerProfile?>()
        .firstWhere((m) => m?.id == managerId, orElse: () => null);
    if (updated == null) return;
    _enqueueWrite(
      () => _firestore
          .collection(_colManagers)
          .doc(updated.id)
          .set(updated.toMap()),
    );
  }

  @override
  void toggleManagerActive(String managerId) {
    _delegate.toggleManagerActive(managerId);
    final updated = _delegate.snapshot.managers
        .cast<ManagerProfile?>()
        .firstWhere((m) => m?.id == managerId, orElse: () => null);
    if (updated == null) return;
    _enqueueWrite(
      () => _firestore
          .collection(_colManagers)
          .doc(updated.id)
          .set(updated.toMap()),
    );
  }

  @override
  void deleteManager(String managerId) {
    final nowIso = DateTime.now().toIso8601String();
    _delegate.deleteManager(managerId);
    _enqueueWrite(
      () => _firestore.collection(_colManagers).doc(managerId).set(
        {'isDeleted': true, 'deletedAt': nowIso},
        SetOptions(merge: true),
      ),
    );
  }

  @override
  String generateUniqueLicenseKey([DateTime? referenceDate]) =>
      _delegate.generateUniqueLicenseKey(referenceDate);

  @override
  void updateTenantLicense({
    required String tenantId,
    required String licenseKey,
    required DateTime issueDate,
    required DateTime expiryDate,
    required LicenseStatus status,
  }) {
    _delegate.updateTenantLicense(
      tenantId: tenantId,
      licenseKey: licenseKey,
      issueDate: issueDate,
      expiryDate: expiryDate,
      status: status,
    );
    _persistTenant(tenantId);
  }

  @override
  void deleteTenant(String tenantId) {
    final nowIso = DateTime.now().toIso8601String();
    final snap = _delegate.snapshot;
    final softDeleteRefs = <DocumentReference<Map<String, dynamic>>>[
      _firestore.collection(_colTenants).doc(tenantId),
      ...snap.managers
          .where((m) => m.tenantId == tenantId)
          .map((m) => _firestore.collection(_colManagers).doc(m.id)),
      ...snap.feedItems
          .where((f) => f.tenantId == tenantId)
          .map((f) => _firestore.collection(_colFeedItems).doc(f.id)),
      ...snap.farmers
          .where((f) => f.tenantId == tenantId)
          .map((f) => _firestore.collection(_colFarmers).doc(f.id)),
    ];
    _delegate.deleteTenant(tenantId);

    _enqueueWrite(() async {
      const chunkSize = 400;
      final payload = {'isDeleted': true, 'deletedAt': nowIso};
      for (var i = 0; i < softDeleteRefs.length; i += chunkSize) {
        final end = (i + chunkSize).clamp(0, softDeleteRefs.length);
        final batch = _firestore.batch();
        for (final ref in softDeleteRefs.sublist(i, end)) {
          batch.set(ref, payload, SetOptions(merge: true));
        }
        await batch.commit();
      }
    });
  }

  @override
  void setLicenseExpiredSimulation(String tenantId, {required bool expired}) {
    _delegate.setLicenseExpiredSimulation(tenantId, expired: expired);
    final updated = _delegate.snapshot.tenants
        .cast<DairyTenant?>()
        .firstWhere((t) => t?.id == tenantId, orElse: () => null);
    if (updated == null) return;
    _enqueueWrite(
      () => _firestore
          .collection(_colTenants)
          .doc(updated.id)
          .set(updated.toMap()),
    );
  }

  @override
  LicenseActivationResult activateLicense(String tenantId, String licenseKey) {
    final result = _delegate.activateLicense(tenantId, licenseKey);
    if (result is LicenseActivationSuccess) {
      final updated = _delegate.snapshot.tenants
          .cast<DairyTenant?>()
          .firstWhere((t) => t?.id == tenantId, orElse: () => null);
      if (updated != null) {
        _enqueueWrite(
          () => _firestore
              .collection(_colTenants)
              .doc(updated.id)
              .set(updated.toMap()),
        );
      }
    }
    return result;
  }

  @override
  FeedCategory addFeedCategory({
    required String tenantId,
    required String name,
  }) {
    final created = _delegate.addFeedCategory(tenantId: tenantId, name: name);
    _persistTenant(tenantId);
    return created;
  }

  @override
  FeedCategory updateFeedCategory({
    required String tenantId,
    required String categoryId,
    required String name,
  }) {
    final updated = _delegate.updateFeedCategory(
      tenantId: tenantId,
      categoryId: categoryId,
      name: name,
    );
    _persistTenant(tenantId);
    final affectedFeeds = _delegate.snapshot.feedItems
        .where((f) => f.tenantId == tenantId && f.effectiveCategoryId == categoryId)
        .toList();
    if (affectedFeeds.isNotEmpty) {
      _enqueueWrite(() async {
        final batch = _firestore.batch();
        for (final feed in affectedFeeds) {
          batch.set(
            _firestore.collection(_colFeedItems).doc(feed.id),
            feed.toMap(),
          );
        }
        await batch.commit();
      });
    }
    return updated;
  }

  @override
  void deleteFeedCategory({
    required String tenantId,
    required String categoryId,
  }) {
    _delegate.deleteFeedCategory(tenantId: tenantId, categoryId: categoryId);
    _persistTenant(tenantId);
  }

  void _persistTenant(String tenantId) {
    final tenant = _delegate.snapshot.tenants
        .cast<DairyTenant?>()
        .firstWhere((t) => t?.id == tenantId, orElse: () => null);
    if (tenant == null) return;
    _enqueueWrite(
      () => _firestore
          .collection(_colTenants)
          .doc(tenant.id)
          .set(tenant.toMap(), SetOptions(merge: true)),
    );
  }

  void _attachTenantSummaryToBatch(WriteBatch batch, String tenantId) {
    final snap = _delegate.snapshot;
    final tenant = snap.tenants
        .cast<DairyTenant?>()
        .firstWhere((t) => t?.id == tenantId, orElse: () => null);
    if (tenant == null) return;
    final stockValue = snap.feedItems
        .where((f) => !f.isDeleted && f.tenantId == tenantId)
        .fold<double>(0.0, (acc, item) => acc + item.stockValue);
    final farmerCount = snap.farmers
        .where((f) => !f.isDeleted && f.tenantId == tenantId)
        .length;
    final cycles = snap.musterCycles
        .where((c) => c.tenantId == tenantId)
        .toList()
      ..sort((a, b) => b.startDate.compareTo(a.startDate));
    final pendingDues = cycles.isNotEmpty
        ? (_delegate
                .computeMusterCycleTotals(tenantId, cycles.first.id)
                ?.totalNetPendingBalance ??
            0.0)
        : 0.0;
    final updatedTenant = tenant.copyWith(
      cachedStockValue: stockValue,
      cachedPendingDues: pendingDues,
      cachedFarmerCount: farmerCount,
    );
    _delegate.replaceSnapshot(
      snap.copyWith(
        tenants: snap.tenants
            .map((t) => t.id == tenantId ? updatedTenant : t)
            .toList(),
      ),
    );
    batch.set(
      _firestore.collection(_colTenants).doc(tenantId),
      {
        'cachedStockValue': stockValue,
        'cachedPendingDues': pendingDues,
        'cachedFarmerCount': farmerCount,
      },
      SetOptions(merge: true),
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
    final item = _delegate.addFeedItem(
      tenantId: tenantId,
      type: type,
      categoryId: categoryId,
      categoryName: categoryName,
      nameEn: nameEn,
      nameMr: nameMr,
      unit: unit,
      unitWeightKg: unitWeightKg,
      unitPrice: unitPrice,
      initialStock: initialStock,
      lowStockThreshold: lowStockThreshold,
    );
    final openingRestock = initialStock > 1e-6
        ? _delegate.snapshot.restockEntries
            .cast<StockRestockEntry?>()
            .firstWhere(
              (r) => r != null && r.feedItemId == item.id,
              orElse: () => null,
            )
        : null;
    _enqueueWrite(() async {
      final batch = _firestore.batch();
      batch.set(_firestore.collection(_colFeedItems).doc(item.id), item.toMap());
      if (openingRestock != null) {
        batch.set(
          _firestore.collection(_colRestockEntries).doc(openingRestock.id),
          openingRestock.toMap(),
        );
      }
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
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
    _delegate.restockFeed(
      tenantId: tenantId,
      feedItemId: feedItemId,
      quantityToAdd: quantityToAdd,
      newUnitPrice: newUnitPrice,
      note: note,
    );
    final snap = _delegate.snapshot;
    final updatedFeed = snap.feedItems
        .cast<FeedItem?>()
        .firstWhere((f) => f?.id == feedItemId, orElse: () => null);
    final latestRestock = snap.restockEntries.firstOrNull;
    _enqueueWrite(() async {
      final batch = _firestore.batch();
      if (updatedFeed != null) {
        batch.set(
          _firestore.collection(_colFeedItems).doc(updatedFeed.id),
          updatedFeed.toMap(),
        );
      }
      if (latestRestock != null) {
        batch.set(
          _firestore.collection(_colRestockEntries).doc(latestRestock.id),
          latestRestock.toMap(),
        );
      }
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
  }

  @override
  void updateLowStockThreshold({
    required String tenantId,
    required String feedItemId,
    required double lowStockThreshold,
  }) {
    _delegate.updateLowStockThreshold(
      tenantId: tenantId,
      feedItemId: feedItemId,
      lowStockThreshold: lowStockThreshold,
    );
    final updatedFeed = _delegate.snapshot.feedItems
        .cast<FeedItem?>()
        .firstWhere((f) => f?.id == feedItemId, orElse: () => null);
    if (updatedFeed != null) {
      _enqueueWrite(() async {
        await _firestore
            .collection(_colFeedItems)
            .doc(updatedFeed.id)
            .set(updatedFeed.toMap());
      });
    }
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
    final entry = _delegate.issueFeed(
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      farmerId: farmerId,
      feedItemId: feedItemId,
      quantity: quantity,
      issuedDate: issuedDate,
      notes: notes,
      deferToNextMuster: deferToNextMuster,
    );
    final updatedFeed = _delegate.snapshot.feedItems
        .cast<FeedItem?>()
        .firstWhere((f) => f?.id == feedItemId, orElse: () => null);
    _enqueueWrite(() async {
      final batch = _firestore.batch();
      batch.set(
        _firestore.collection(_colFeedIssues).doc(entry.id),
        entry.toMap(),
      );
      if (updatedFeed != null) {
        batch.set(
          _firestore.collection(_colFeedItems).doc(updatedFeed.id),
          updatedFeed.toMap(),
        );
      }
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
    return entry;
  }

  @override
  void toggleFeedIssueDeferToNextMuster({
    required String tenantId,
    required String issueId,
  }) {
    _delegate.toggleFeedIssueDeferToNextMuster(
      tenantId: tenantId,
      issueId: issueId,
    );
    final updated = _delegate.snapshot.feedIssues
        .cast<FeedIssueEntry?>()
        .firstWhere((e) => e?.id == issueId, orElse: () => null);
    if (updated != null) {
      _enqueueWrite(
        () => _firestore
            .collection(_colFeedIssues)
            .doc(updated.id)
            .set(updated.toMap()),
      );
    }
  }

  @override
  void markFeedIssueMessageSent({
    required String tenantId,
    required String issueId,
    bool? whatsappSent,
    bool? smsSent,
  }) {
    _delegate.markFeedIssueMessageSent(
      tenantId: tenantId,
      issueId: issueId,
      whatsappSent: whatsappSent,
      smsSent: smsSent,
    );
    final patch = <String, dynamic>{
      if (whatsappSent == true) 'whatsappSent': true,
      if (smsSent == true) 'smsSent': true,
    };
    if (patch.isNotEmpty) {
      _enqueueWrite(
        () => _firestore
            .collection(_colFeedIssues)
            .doc(issueId)
            .set(patch, SetOptions(merge: true)),
      );
    }
  }

  @override
  FeedIssueEntry deleteFeedIssue({
    required String tenantId,
    required String issueId,
  }) {
    final deleted = _delegate.deleteFeedIssue(
      tenantId: tenantId,
      issueId: issueId,
    );
    final updatedFeed = _delegate.snapshot.feedItems
        .cast<FeedItem?>()
        .firstWhere(
          (f) => f?.id == deleted.feedItemId && f?.tenantId == tenantId,
          orElse: () => null,
        );
    _enqueueWrite(() async {
      final batch = _firestore.batch();
      batch.delete(_firestore.collection(_colFeedIssues).doc(deleted.id));
      if (updatedFeed != null && !updatedFeed.isDeleted) {
        batch.set(
          _firestore.collection(_colFeedItems).doc(updatedFeed.id),
          updatedFeed.toMap(),
        );
      }
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
    return deleted;
  }

  @override
  FarmerAccount addFarmer({
    required String tenantId,
    required String name,
    required String marathiName,
    required String cattleGroupCode,
    required String phone,
  }) {
    final farmer = _delegate.addFarmer(
      tenantId: tenantId,
      name: name,
      marathiName: marathiName,
      cattleGroupCode: cattleGroupCode,
      phone: phone,
    );
    _enqueueWrite(() async {
      final batch = _firestore.batch();
      batch.set(
        _firestore.collection(_colFarmers).doc(farmer.id),
        farmer.toMap(),
      );
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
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
    final updated = _delegate.updateFarmer(
      tenantId: tenantId,
      farmerId: farmerId,
      name: name,
      marathiName: marathiName,
      cattleGroupCode: cattleGroupCode,
      phone: phone,
    );
    _enqueueWrite(
      () => _firestore
          .collection(_colFarmers)
          .doc(updated.id)
          .set(updated.toMap(), SetOptions(merge: true)),
    );
    return updated;
  }

  @override
  MemberDeleteEligibility checkFarmerDeleteEligibility({
    required String tenantId,
    required String farmerId,
  }) {
    return _delegate.checkFarmerDeleteEligibility(
      tenantId: tenantId,
      farmerId: farmerId,
    );
  }

  @override
  void deleteFarmer({
    required String tenantId,
    required String farmerId,
  }) {
    final nowIso = DateTime.now().toIso8601String();
    _delegate.deleteFarmer(tenantId: tenantId, farmerId: farmerId);

    _enqueueWrite(() async {
      final batch = _firestore.batch();
      batch.set(
        _firestore.collection(_colFarmers).doc(farmerId),
        {'isDeleted': true, 'deletedAt': nowIso},
        SetOptions(merge: true),
      );
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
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
    final payment = _delegate.recordPayment(
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      farmerId: farmerId,
      amount: amount,
      paymentDate: paymentDate,
      mode: mode,
      note: note,
    );
    _enqueueWrite(() async {
      final batch = _firestore.batch();
      batch.set(
        _firestore.collection(_colPayments).doc(payment.id),
        payment.toMap(),
      );
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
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
    final created = _delegate.recordBulkPayments(
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      entries: entries,
      paymentDate: paymentDate,
      mode: mode,
    );
    if (created.isEmpty) return created;

    _enqueueWrite(() async {
      const chunkSize = 450;
      for (var i = 0; i < created.length; i += chunkSize) {
        final end =
            (i + chunkSize) < created.length ? (i + chunkSize) : created.length;
        final batch = _firestore.batch();
        for (var j = i; j < end; j++) {
          final p = created[j];
          batch.set(_firestore.collection(_colPayments).doc(p.id), p.toMap());
        }
        if (end == created.length) {
          _attachTenantSummaryToBatch(batch, tenantId);
        }
        await batch.commit();
      }
    });
    return created;
  }

  @override
  MusterCycle settleAndStartNextMusterCycle({
    required String tenantId,
    required String currentCycleId,
  }) {
    final nextCycle = _delegate.settleAndStartNextMusterCycle(
      tenantId: tenantId,
      currentCycleId: currentCycleId,
    );
    final tenantCycles = _delegate.snapshot.musterCycles
        .where((c) => c.tenantId == tenantId)
        .toList();
    _enqueueWrite(() async {
      final batch = _firestore.batch();
      for (final cycle in tenantCycles) {
        batch.set(
          _firestore.collection(_colMusterCycles).doc(cycle.id),
          cycle.toMap(),
        );
      }
      _attachTenantSummaryToBatch(batch, tenantId);
      await batch.commit();
    });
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
    final beforeIssueIds = {
      for (final i in _delegate.snapshot.feedIssues)
        if (i.tenantId == tenantId) i.id: i.settledQty,
    };
    final beforePaymentIds = {
      for (final p in _delegate.snapshot.payments)
        if (p.tenantId == tenantId) p.id,
    };
    final record = _delegate.recordMusterSettlement(
      tenantId: tenantId,
      musterCycleId: musterCycleId,
      periodLabel: periodLabel,
      startDate: startDate,
      endDate: endDate,
      cuttingMode: cuttingMode,
      paymentMode: paymentMode,
      memberLines: memberLines,
    );
    final updatedIssues = _delegate.snapshot.feedIssues
        .where(
          (i) =>
              i.tenantId == tenantId &&
              (beforeIssueIds[i.id] ?? -1) != i.settledQty,
        )
        .toList();
    final createdPayments = _delegate.snapshot.payments
        .where(
          (p) => p.tenantId == tenantId && !beforePaymentIds.contains(p.id),
        )
        .toList();

    _enqueueWrite(() async {
      final ops = <({String col, String id, Map<String, dynamic> data})>[
        (col: _colSettlementRecords, id: record.id, data: record.toMap()),
        for (final i in updatedIssues)
          (col: _colFeedIssues, id: i.id, data: i.toMap()),
        for (final p in createdPayments)
          (col: _colPayments, id: p.id, data: p.toMap()),
      ];
      const chunkSize = 450;
      for (var i = 0; i < ops.length; i += chunkSize) {
        final end =
            (i + chunkSize) < ops.length ? (i + chunkSize) : ops.length;
        final batch = _firestore.batch();
        for (var j = i; j < end; j++) {
          final op = ops[j];
          batch.set(_firestore.collection(op.col).doc(op.id), op.data);
        }
        if (end == ops.length) {
          _attachTenantSummaryToBatch(batch, tenantId);
        }
        await batch.commit();
      }
    });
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
    _delegate.updateTenantSettings(
      tenantId: tenantId,
      dairyNameEn: dairyNameEn,
      dairyNameMr: dairyNameMr,
      location: location,
      dairyCode: dairyCode,
      ownerOrManagerName: ownerOrManagerName,
      contactNo: contactNo,
      musterFrequency: musterFrequency,
      cuttingMode: cuttingMode,
      paymentCollectionMode: paymentCollectionMode,
      musterPaymentDays: musterPaymentDays,
      whatsappSendMode: whatsappSendMode,
      whatsappWebhookUrl: whatsappWebhookUrl,
      whatsappFestivalMessage: whatsappFestivalMessage,
      whatsappFestivalEnabled: whatsappFestivalEnabled,
      whatsappFestivalDelaySeconds: whatsappFestivalDelaySeconds,
      smsSendMode: smsSendMode,
      smsWebhookUrl: smsWebhookUrl,
      smsFestivalMessage: smsFestivalMessage,
      smsFestivalEnabled: smsFestivalEnabled,
      smsFestivalDelaySeconds: smsFestivalDelaySeconds,
      activeManagerId: activeManagerId,
    );
    final snap = _delegate.snapshot;
    final updatedTenant = snap.tenants
        .cast<DairyTenant?>()
        .firstWhere((t) => t?.id == tenantId, orElse: () => null);
    final tenantManagers =
        snap.managers.where((m) => m.tenantId == tenantId).toList();
    final activeCycles = snap.musterCycles
        .where((c) => c.tenantId == tenantId && c.status == MusterStatus.active)
        .toList();

    _enqueueWrite(() async {
      final batch = _firestore.batch();
      if (updatedTenant != null) {
        batch.set(
          _firestore.collection(_colTenants).doc(updatedTenant.id),
          updatedTenant.toMap(),
        );
      }
      for (final m in tenantManagers) {
        batch.set(_firestore.collection(_colManagers).doc(m.id), m.toMap());
      }
      for (final c in activeCycles) {
        batch.set(_firestore.collection(_colMusterCycles).doc(c.id), c.toMap());
      }
      await batch.commit();
    });
  }

  @override
  List<FarmerMusterSummary> computeFarmerMusterSummaries(
    String tenantId,
    String musterCycleId,
  ) {
    return _delegate.computeFarmerMusterSummaries(tenantId, musterCycleId);
  }

  @override
  MusterCycleTotals? computeMusterCycleTotals(
    String tenantId,
    String musterCycleId,
  ) {
    return _delegate.computeMusterCycleTotals(tenantId, musterCycleId);
  }

  @override
  void updateBackupSettings({
    required String tenantId,
    required BackupFrequency backupFrequency,
    required String backupEmail,
    DateTime? lastBackupAt,
  }) {
    _delegate.updateBackupSettings(
      tenantId: tenantId,
      backupFrequency: backupFrequency,
      backupEmail: backupEmail,
      lastBackupAt: lastBackupAt,
    );
    final updatedTenant = _delegate.snapshot.tenants
        .cast<DairyTenant?>()
        .firstWhere((t) => t?.id == tenantId, orElse: () => null);
    if (updatedTenant != null) {
      _enqueueWrite(
        () => _firestore
            .collection(_colTenants)
            .doc(updatedTenant.id)
            .set(updatedTenant.toMap()),
      );
    }
  }

  @override
  Map<String, dynamic> exportTenantBackupData(String tenantId) {
    final data = _delegate.exportTenantBackupData(tenantId);
    final docId = '${tenantId}_${DateTime.now().millisecondsSinceEpoch}';
    _enqueueWrite(
      () => _firestore.collection('tenant_backups').doc(docId).set(data),
    );
    return data;
  }

  @override
  Map<String, dynamic> exportFullTenantBackupData(String tenantId) {
    return _delegate.exportFullTenantBackupData(tenantId);
  }

  @override
  bool restoreTenantBackupData({
    required String tenantId,
    required Map<String, dynamic> backupMap,
  }) {
    final ok = _delegate.restoreTenantBackupData(
      tenantId: tenantId,
      backupMap: backupMap,
    );
    if (!ok) return false;
    final snap = _delegate.snapshot;
    final writes = <({String col, String id, Map<String, dynamic> data})>[
      for (final t in snap.tenants.where((t) => t.id == tenantId))
        (col: _colTenants, id: t.id, data: t.toMap()),
      for (final m in snap.managers.where((m) => m.tenantId == tenantId))
        (col: _colManagers, id: m.id, data: m.toMap()),
      for (final f in snap.farmers.where((f) => f.tenantId == tenantId))
        (col: _colFarmers, id: f.id, data: f.toMap()),
      for (final item in snap.feedItems.where((f) => f.tenantId == tenantId))
        (col: _colFeedItems, id: item.id, data: item.toMap()),
      for (final c in snap.musterCycles.where((c) => c.tenantId == tenantId))
        (col: _colMusterCycles, id: c.id, data: c.toMap()),
      for (final e in snap.feedIssues.where((e) => e.tenantId == tenantId))
        (col: _colFeedIssues, id: e.id, data: e.toMap()),
      for (final r in snap.restockEntries.where((r) => r.tenantId == tenantId))
        (col: _colRestockEntries, id: r.id, data: r.toMap()),
      for (final p in snap.payments.where((p) => p.tenantId == tenantId))
        (col: _colPayments, id: p.id, data: p.toMap()),
      for (final s
          in snap.settlementRecords.where((s) => s.tenantId == tenantId))
        (col: _colSettlementRecords, id: s.id, data: s.toMap()),
    ];
    _enqueueWrite(() async {
      const chunkSize = 450;
      for (var i = 0; i < writes.length; i += chunkSize) {
        final end = (i + chunkSize) < writes.length ? (i + chunkSize) : writes.length;
        final batch = _firestore.batch();
        for (var j = i; j < end; j++) {
          final w = writes[j];
          batch.set(_firestore.collection(w.col).doc(w.id), w.data);
        }
        if (end == writes.length) {
          _attachTenantSummaryToBatch(batch, tenantId);
        }
        await batch.commit();
      }
    });
    return true;
  }

  @override
  Future<void> clearAllTenantData(String tenantId) async {
    const collections = <String>[
      _colFarmers,
      _colFeedItems,
      _colFeedIssues,
      _colRestockEntries,
      _colPayments,
      _colSettlementRecords,
      _colMusterCycles,
    ];
    final refsToDelete = <DocumentReference<Map<String, dynamic>>>[];
    for (final col in collections) {
      final qs = await _firestore
          .collection(col)
          .where('tenantId', isEqualTo: tenantId)
          .get();
      for (final doc in qs.docs) {
        refsToDelete.add(doc.reference);
      }
    }

    // Delete in Firestore FIRST so local state is never wiped if rules reject delete.
    const chunkSize = 450;
    for (var i = 0; i < refsToDelete.length; i += chunkSize) {
      final end = (i + chunkSize) < refsToDelete.length
          ? (i + chunkSize)
          : refsToDelete.length;
      final batch = _firestore.batch();
      for (final ref in refsToDelete.sublist(i, end)) {
        batch.delete(ref);
      }
      await batch.commit();
    }

    await _delegate.clearAllTenantData(tenantId);
    final freshCycle = _delegate.snapshot.musterCycles.firstWhere(
      (c) => c.tenantId == tenantId && c.status == MusterStatus.active,
    );

    final initBatch = _firestore.batch();
    initBatch.set(
      _firestore.collection(_colMusterCycles).doc(freshCycle.id),
      freshCycle.toMap(),
    );
    _attachTenantSummaryToBatch(initBatch, tenantId);
    await initBatch.commit();
  }
}

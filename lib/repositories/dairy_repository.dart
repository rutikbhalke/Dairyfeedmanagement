import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/tenant_models.dart';

class DairyStateSnapshot {
  const DairyStateSnapshot({
    this.tenants = const [],
    this.managers = const [],
    this.feedItems = const [],
    this.farmers = const [],
    this.musterCycles = const [],
    this.feedIssues = const [],
    this.restockEntries = const [],
    this.payments = const [],
    this.adminNames = const {},
  });

  final List<DairyTenant> tenants;
  final List<ManagerProfile> managers;
  final List<FeedItem> feedItems;
  final List<FarmerAccount> farmers;
  final List<MusterCycle> musterCycles;
  final List<FeedIssueEntry> feedIssues;
  final List<StockRestockEntry> restockEntries;
  final List<PaymentRecord> payments;
  final Map<String, String> adminNames;

  DairyStateSnapshot copyWith({
    List<DairyTenant>? tenants,
    List<ManagerProfile>? managers,
    List<FeedItem>? feedItems,
    List<FarmerAccount>? farmers,
    List<MusterCycle>? musterCycles,
    List<FeedIssueEntry>? feedIssues,
    List<StockRestockEntry>? restockEntries,
    List<PaymentRecord>? payments,
    Map<String, String>? adminNames,
  }) {
    return DairyStateSnapshot(
      tenants: tenants ?? this.tenants,
      managers: managers ?? this.managers,
      feedItems: feedItems ?? this.feedItems,
      farmers: farmers ?? this.farmers,
      musterCycles: musterCycles ?? this.musterCycles,
      feedIssues: feedIssues ?? this.feedIssues,
      restockEntries: restockEntries ?? this.restockEntries,
      payments: payments ?? this.payments,
      adminNames: adminNames ?? this.adminNames,
    );
  }
}

abstract class DairyRepository {
  DairyStateSnapshot get snapshot;

  // Super Admin: Profile, Tenant & Manager controls
  void saveAdminName({
    required String email,
    required String name,
  });
  DairyTenant createTenant({
    required String name,
    required String marathiName,
    required String location,
    required String phone,
    required String initialManagerName,
    required String initialManagerPhone,
    String initialManagerEmail = '',
    String initialManagerPassword = '',
  });

  ManagerProfile addManager({
    required String tenantId,
    required String fullName,
    required String phone,
    String email = '',
    String password = '',
  });

  void updateManager({
    required String managerId,
    required String fullName,
    required String phone,
    required String email,
    required String password,
  });

  void toggleManagerActive(String managerId);

  void deleteManager(String managerId);

  void deleteTenant(String tenantId);

  // License lifecycle
  String generateUniqueLicenseKey([DateTime? referenceDate]);
  void setLicenseExpiredSimulation(String tenantId, {required bool expired});
  void updateTenantLicense({
    required String tenantId,
    required String licenseKey,
    required DateTime issueDate,
    required DateTime expiryDate,
    required LicenseStatus status,
  });
  LicenseActivationResult activateLicense(String tenantId, String licenseKey);

  // Manager: Feed inventory, categories & distribution
  FeedCategory addFeedCategory({
    required String tenantId,
    required String name,
  });

  FeedCategory updateFeedCategory({
    required String tenantId,
    required String categoryId,
    required String name,
  });

  void deleteFeedCategory({
    required String tenantId,
    required String categoryId,
  });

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
  });

  void restockFeed({
    required String tenantId,
    required String feedItemId,
    required double quantityToAdd,
    double? newUnitPrice,
    String note = '',
  });

  FeedIssueEntry issueFeed({
    required String tenantId,
    required String musterCycleId,
    required String farmerId,
    required String feedItemId,
    required double quantity,
    required DateTime issuedDate,
    String notes = '',
    bool deferToNextMuster = false,
  });

  void toggleFeedIssueDeferToNextMuster({
    required String tenantId,
    required String issueId,
  });

  // Manager: Farmer accounts & 15-day muster billing
  FarmerAccount addFarmer({
    required String tenantId,
    required String name,
    required String marathiName,
    required String cattleGroupCode,
    required String phone,
  });

  FarmerAccount updateFarmer({
    required String tenantId,
    required String farmerId,
    required String name,
    required String marathiName,
    required String cattleGroupCode,
    required String phone,
  });

  void deleteFarmer({
    required String tenantId,
    required String farmerId,
  });

  PaymentRecord recordPayment({
    required String tenantId,
    required String musterCycleId,
    required String farmerId,
    required double amount,
    required DateTime paymentDate,
    required PaymentMode mode,
    String note = '',
  });

  MusterCycle settleAndStartNextMusterCycle({
    required String tenantId,
    required String currentCycleId,
  });

  // Manager: Dairy profile & muster schedule settings
  void updateTenantSettings({
    required String tenantId,
    String? dairyNameEn,
    String? dairyNameMr,
    String? location,
    required String ownerOrManagerName,
    required String contactNo,
    required MusterFrequency musterFrequency,
    DairyPaymentCollectionMode? paymentCollectionMode,
    List<int>? musterPaymentDays,
    String? activeManagerId,
  });

  void updateBackupSettings({
    required String tenantId,
    required BackupFrequency backupFrequency,
    required String backupEmail,
    DateTime? lastBackupAt,
  });

  Map<String, dynamic> exportTenantBackupData(String tenantId);

  bool restoreTenantBackupData({
    required String tenantId,
    required Map<String, dynamic> backupMap,
  });

  // Ledger computations
  List<FarmerMusterSummary> computeFarmerMusterSummaries(
    String tenantId,
    String musterCycleId,
  );

  MusterCycleTotals? computeMusterCycleTotals(
    String tenantId,
    String musterCycleId,
  );

  // Tenant scoping & cursor pagination (no-op for in-memory repositories)
  void setActiveTenantScope(String? tenantId) {}
  Future<bool> loadMoreFeedIssues(String tenantId, {int limit = 50}) async =>
      false;
  Future<bool> loadMorePayments(String tenantId, {int limit = 50}) async =>
      false;
  Future<bool> loadMoreRestockEntries(String tenantId, {int limit = 50}) async =>
      false;
  Future<bool> loadMoreMusterCycles(String tenantId, {int limit = 24}) async =>
      false;
}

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
    this.settlementRecords = const [],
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
  final List<MusterSettlementRecord> settlementRecords;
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
    List<MusterSettlementRecord>? settlementRecords,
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
      settlementRecords: settlementRecords ?? this.settlementRecords,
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

  void updateLowStockThreshold({
    required String tenantId,
    required String feedItemId,
    required double lowStockThreshold,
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

  void markFeedIssueMessageSent({
    required String tenantId,
    required String issueId,
    bool? whatsappSent,
    bool? smsSent,
  });

  FeedIssueEntry deleteFeedIssue({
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

  MemberDeleteEligibility checkFarmerDeleteEligibility({
    required String tenantId,
    required String farmerId,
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

  List<PaymentRecord> recordBulkPayments({
    required String tenantId,
    required String musterCycleId,
    required List<BulkPaymentItem> entries,
    required DateTime paymentDate,
    required PaymentMode mode,
  });

  MusterCycle settleAndStartNextMusterCycle({
    required String tenantId,
    required String currentCycleId,
  });

  MusterSettlementRecord recordMusterSettlement({
    required String tenantId,
    required String musterCycleId,
    required String periodLabel,
    required DateTime startDate,
    required DateTime endDate,
    required MusterCuttingMode cuttingMode,
    required PaymentMode paymentMode,
    required List<MusterSettlementMemberLine> memberLines,
  });

  // Manager: Dairy profile & muster schedule settings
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
  });

  void updateBackupSettings({
    required String tenantId,
    required BackupFrequency backupFrequency,
    required String backupEmail,
    DateTime? lastBackupAt,
  });

  Map<String, dynamic> exportTenantBackupData(String tenantId);

  Map<String, dynamic> exportFullTenantBackupData(String tenantId);

  bool restoreTenantBackupData({
    required String tenantId,
    required Map<String, dynamic> backupMap,
  });

  /// Permanently removes all business data (members, feed stock, issues,
  /// restocks, payments, settlement reports, and old muster cycles) for
  /// [tenantId] while keeping the dairy profile, license, and manager logins.
  Future<void> clearAllTenantData(String tenantId);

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

class BulkPaymentItem {
  const BulkPaymentItem({
    required this.farmerId,
    required this.amount,
    this.note = '',
  });

  final String farmerId;
  final double amount;
  final String note;
}

typedef MemberDeleteEligibility = ({
  bool canDelete,
  double pendingBalance,
  double unsettledBags,
  double totalFeed,
  double totalPaid,
});

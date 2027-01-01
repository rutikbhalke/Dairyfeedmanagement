import 'feed_models.dart';
import 'muster_models.dart';
import 'serialization_utils.dart';

enum UserRole { superAdmin, manager }

enum LoginError {
  emptyEmail,
  invalidEmailFormat,
  emptyPassword,
  invalidCredentials,
  managerAccessDisabled,
  wrongOldPassword,
  weakPassword,
  samePassword,
  requiresRecentLogin,
  authNotConfigured,
  networkOrServerError,
}

class AppAuthCredentials {
  static const String adminEmail = 'hasetanmay90@gmail.com';
  static const String adminPassword = 'Admin@123';

  static const Map<String, String> adminAccounts = {
    'hasetanmay90@gmail.com': 'Admin@123',
    'vaibhavpawase143@gmail.com': 'Vaibhav@2004',
    'rutikbhalke20@gmail.com': 'Rutik@47',
  };

  static bool isAdminEmail(String email) =>
      adminAccounts.containsKey(email.trim().toLowerCase());

  static String? initialPasswordFor(String email) =>
      adminAccounts[email.trim().toLowerCase()];
}

enum LicenseStatus { active, expired }

enum LicenseKeyError { empty, invalidFormat }

sealed class LicenseActivationResult {
  const LicenseActivationResult();
}

class LicenseActivationSuccess extends LicenseActivationResult {
  const LicenseActivationSuccess(this.updatedLicense);
  final DairyLicense updatedLicense;
}

class LicenseActivationFailure extends LicenseActivationResult {
  const LicenseActivationFailure(this.error);
  final LicenseKeyError error;
}

class DairyLicense {
  const DairyLicense({
    required this.tenantId,
    required this.licenseKey,
    required this.issueDate,
    required this.expiryDate,
    required this.status,
    this.planName = 'Annual Pro SaaS',
  });

  final String tenantId;
  final String licenseKey;
  final DateTime issueDate;
  final DateTime expiryDate;
  final LicenseStatus status;
  final String planName;

  bool get isExpired => status == LicenseStatus.expired;

  int daysRemaining([DateTime? referenceDate]) {
    final now = referenceDate ?? DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    return expiry.difference(today).inDays;
  }

  bool isExpiringSoon([DateTime? referenceDate, int withinDays = 30]) {
    if (isExpired) return false;
    final remaining = daysRemaining(referenceDate);
    return remaining >= 0 && remaining <= withinDays;
  }

  DairyLicense copyWith({
    String? tenantId,
    String? licenseKey,
    DateTime? issueDate,
    DateTime? expiryDate,
    LicenseStatus? status,
    String? planName,
  }) {
    return DairyLicense(
      tenantId: tenantId ?? this.tenantId,
      licenseKey: licenseKey ?? this.licenseKey,
      issueDate: issueDate ?? this.issueDate,
      expiryDate: expiryDate ?? this.expiryDate,
      status: status ?? this.status,
      planName: planName ?? this.planName,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tenantId': tenantId,
      'licenseKey': licenseKey,
      'issueDate': issueDate.toIso8601String(),
      'expiryDate': expiryDate.toIso8601String(),
      'status': status.name,
      'planName': planName,
    };
  }

  factory DairyLicense.fromMap(Map<String, dynamic> map) {
    return DairyLicense(
      tenantId: (map['tenantId'] ?? '') as String,
      licenseKey: (map['licenseKey'] ?? '') as String,
      issueDate: parseModelDate(map['issueDate']),
      expiryDate: parseModelDate(map['expiryDate']),
      status: parseModelEnum(
        LicenseStatus.values,
        map['status'],
        LicenseStatus.active,
      ),
      planName: (map['planName'] ?? 'Annual Pro SaaS') as String,
    );
  }
}

class ManagerProfile {
  const ManagerProfile({
    required this.id,
    required this.tenantId,
    required this.fullName,
    required this.phone,
    this.email = '',
    this.password = '',
    this.passwordVersion = 1,
    this.isActive = true,
    this.isDeleted = false,
    this.deletedAt,
  });

  final String id;
  final String tenantId;
  final String fullName;
  final String phone;
  final String email;
  final String password;
  final int passwordVersion;
  final bool isActive;
  final bool isDeleted;
  final DateTime? deletedAt;

  ManagerProfile copyWith({
    String? id,
    String? tenantId,
    String? fullName,
    String? phone,
    String? email,
    String? password,
    int? passwordVersion,
    bool? isActive,
    bool? isDeleted,
    DateTime? deletedAt,
  }) {
    return ManagerProfile(
      id: id ?? this.id,
      tenantId: tenantId ?? this.tenantId,
      fullName: fullName ?? this.fullName,
      phone: phone ?? this.phone,
      email: email ?? this.email,
      password: password ?? this.password,
      passwordVersion: passwordVersion ?? this.passwordVersion,
      isActive: isActive ?? this.isActive,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'tenantId': tenantId,
      'fullName': fullName,
      'phone': phone,
      'email': email,
      'password': password,
      if (passwordVersion > 1) 'passwordVersion': passwordVersion,
      'isActive': isActive,
      if (isDeleted) 'isDeleted': true,
      if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
    };
  }

  factory ManagerProfile.fromMap(Map<String, dynamic> map) {
    return ManagerProfile(
      id: (map['id'] ?? '') as String,
      tenantId: (map['tenantId'] ?? '') as String,
      fullName: (map['fullName'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      email: ((map['email'] ?? '') as String).trim().toLowerCase(),
      password: (map['password'] ?? '') as String,
      passwordVersion: (map['passwordVersion'] as num?)?.toInt() ?? 1,
      isActive: (map['isActive'] as bool?) ?? true,
      isDeleted: map['isDeleted'] == true,
      deletedAt: map['deletedAt'] != null
          ? parseModelDate(map['deletedAt'])
          : null,
    );
  }
}

enum DairyPaymentCollectionMode {
  milkBillDeduction,
  cashOnly,
  both,
}

enum BackupFrequency {
  musterWise,
  monthly,
}

enum WhatsAppSendMode {
  off,
  manual,
  direct,
}

enum SmsSendMode {
  off,
  manual,
  direct,
}

class DairyTenant {
  const DairyTenant({
    required this.id,
    required this.name,
    required this.marathiName,
    required this.location,
    required this.phone,
    this.dairyCode = '',
    this.ownerName = '',
    this.musterFrequency = MusterFrequency.days15,
    this.cuttingMode = MusterCuttingMode.bagWise,
    this.paymentCollectionMode = DairyPaymentCollectionMode.both,
    this.musterPaymentDays = const [],
    this.whatsappSendMode = WhatsAppSendMode.off,
    this.whatsappWebhookUrl = '',
    this.whatsappFestivalMessage = '',
    this.whatsappFestivalEnabled = true,
    this.whatsappFestivalDelaySeconds = 6,
    this.smsSendMode = SmsSendMode.off,
    this.smsWebhookUrl = '',
    this.smsFestivalMessage = '',
    this.smsFestivalEnabled = true,
    this.smsFestivalDelaySeconds = 2,
    this.backupFrequency = BackupFrequency.musterWise,
    this.backupEmail = '',
    this.lastBackupAt,
    required this.license,
    required this.createdAt,
    this.feedCategories,
    this.isDeleted = false,
    this.deletedAt,
    this.cachedStockValue,
    this.cachedPendingDues,
    this.cachedFarmerCount,
  });

  final String id;
  final String name;
  final String marathiName;
  final String location;
  final String phone;
  final String dairyCode;
  final String ownerName;
  final MusterFrequency musterFrequency;
  final MusterCuttingMode cuttingMode;
  final DairyPaymentCollectionMode paymentCollectionMode;
  final List<int> musterPaymentDays;
  final WhatsAppSendMode whatsappSendMode;
  final String whatsappWebhookUrl;
  final String whatsappFestivalMessage;
  final bool whatsappFestivalEnabled;
  final int whatsappFestivalDelaySeconds;
  final SmsSendMode smsSendMode;
  final String smsWebhookUrl;
  final String smsFestivalMessage;
  final bool smsFestivalEnabled;
  final int smsFestivalDelaySeconds;
  final BackupFrequency backupFrequency;
  final String backupEmail;
  final DateTime? lastBackupAt;
  final DairyLicense license;
  final DateTime createdAt;
  final List<FeedCategory>? feedCategories;
  final bool isDeleted;
  final DateTime? deletedAt;
  final double? cachedStockValue;
  final double? cachedPendingDues;
  final int? cachedFarmerCount;

  List<FeedCategory> get effectiveFeedCategories =>
      feedCategories ?? FeedCategory.defaults;

  List<int> get effectiveMusterPaymentDays {
    final expectedCount = musterFrequency == MusterFrequency.days10 ? 3 : 2;
    if (musterPaymentDays.length == expectedCount) {
      return musterPaymentDays;
    }
    return musterFrequency == MusterFrequency.days10
        ? const [15, 25, 5]
        : const [20, 5];
  }

  DairyTenant copyWith({
    String? id,
    String? name,
    String? marathiName,
    String? location,
    String? phone,
    String? dairyCode,
    String? ownerName,
    MusterFrequency? musterFrequency,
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
    BackupFrequency? backupFrequency,
    String? backupEmail,
    DateTime? lastBackupAt,
    DairyLicense? license,
    DateTime? createdAt,
    List<FeedCategory>? feedCategories,
    bool? isDeleted,
    DateTime? deletedAt,
    double? cachedStockValue,
    double? cachedPendingDues,
    int? cachedFarmerCount,
  }) {
    return DairyTenant(
      id: id ?? this.id,
      name: name ?? this.name,
      marathiName: marathiName ?? this.marathiName,
      location: location ?? this.location,
      phone: phone ?? this.phone,
      dairyCode: dairyCode ?? this.dairyCode,
      ownerName: ownerName ?? this.ownerName,
      musterFrequency: musterFrequency ?? this.musterFrequency,
      cuttingMode: cuttingMode ?? this.cuttingMode,
      paymentCollectionMode:
          paymentCollectionMode ?? this.paymentCollectionMode,
      musterPaymentDays: musterPaymentDays ?? this.musterPaymentDays,
      whatsappSendMode: whatsappSendMode ?? this.whatsappSendMode,
      whatsappWebhookUrl: whatsappWebhookUrl ?? this.whatsappWebhookUrl,
      whatsappFestivalMessage:
          whatsappFestivalMessage ?? this.whatsappFestivalMessage,
      whatsappFestivalEnabled:
          whatsappFestivalEnabled ?? this.whatsappFestivalEnabled,
      whatsappFestivalDelaySeconds:
          whatsappFestivalDelaySeconds ?? this.whatsappFestivalDelaySeconds,
      smsSendMode: smsSendMode ?? this.smsSendMode,
      smsWebhookUrl: smsWebhookUrl ?? this.smsWebhookUrl,
      smsFestivalMessage: smsFestivalMessage ?? this.smsFestivalMessage,
      smsFestivalEnabled: smsFestivalEnabled ?? this.smsFestivalEnabled,
      smsFestivalDelaySeconds:
          smsFestivalDelaySeconds ?? this.smsFestivalDelaySeconds,
      backupFrequency: backupFrequency ?? this.backupFrequency,
      backupEmail: backupEmail ?? this.backupEmail,
      lastBackupAt: lastBackupAt ?? this.lastBackupAt,
      license: license ?? this.license,
      createdAt: createdAt ?? this.createdAt,
      feedCategories: feedCategories ?? this.feedCategories,
      isDeleted: isDeleted ?? this.isDeleted,
      deletedAt: deletedAt ?? this.deletedAt,
      cachedStockValue: cachedStockValue ?? this.cachedStockValue,
      cachedPendingDues: cachedPendingDues ?? this.cachedPendingDues,
      cachedFarmerCount: cachedFarmerCount ?? this.cachedFarmerCount,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'marathiName': marathiName,
      'location': location,
      'phone': phone,
      if (dairyCode.isNotEmpty) 'dairyCode': dairyCode,
      'ownerName': ownerName,
      'musterFrequency': musterFrequency.name,
      'cuttingMode': cuttingMode.name,
      'paymentCollectionMode': paymentCollectionMode.name,
      if (musterPaymentDays.isNotEmpty) 'musterPaymentDays': musterPaymentDays,
      'whatsappSendMode': whatsappSendMode.name,
      if (whatsappWebhookUrl.isNotEmpty)
        'whatsappWebhookUrl': whatsappWebhookUrl,
      if (whatsappFestivalMessage.isNotEmpty)
        'whatsappFestivalMessage': whatsappFestivalMessage,
      if (!whatsappFestivalEnabled) 'whatsappFestivalEnabled': false,
      if (whatsappFestivalDelaySeconds != 6)
        'whatsappFestivalDelaySeconds': whatsappFestivalDelaySeconds,
      'smsSendMode': smsSendMode.name,
      if (smsWebhookUrl.isNotEmpty) 'smsWebhookUrl': smsWebhookUrl,
      if (smsFestivalMessage.isNotEmpty)
        'smsFestivalMessage': smsFestivalMessage,
      if (!smsFestivalEnabled) 'smsFestivalEnabled': false,
      if (smsFestivalDelaySeconds != 2)
        'smsFestivalDelaySeconds': smsFestivalDelaySeconds,
      'backupFrequency': backupFrequency.name,
      if (backupEmail.isNotEmpty) 'backupEmail': backupEmail,
      if (lastBackupAt != null)
        'lastBackupAt': lastBackupAt!.toIso8601String(),
      'license': license.toMap(),
      'createdAt': createdAt.toIso8601String(),
      if (feedCategories != null)
        'feedCategories': feedCategories!.map((c) => c.toMap()).toList(),
      if (isDeleted) 'isDeleted': true,
      if (deletedAt != null) 'deletedAt': deletedAt!.toIso8601String(),
      if (cachedStockValue != null) 'cachedStockValue': cachedStockValue,
      if (cachedPendingDues != null) 'cachedPendingDues': cachedPendingDues,
      if (cachedFarmerCount != null) 'cachedFarmerCount': cachedFarmerCount,
    };
  }

  factory DairyTenant.fromMap(Map<String, dynamic> map) {
    final rawLicense = map['license'];
    final licenseMap = rawLicense is Map<String, dynamic>
        ? rawLicense
        : (rawLicense is Map
            ? Map<String, dynamic>.from(rawLicense)
            : <String, dynamic>{});
    final rawCategories = map['feedCategories'];
    final parsedCategories = rawCategories is List
        ? rawCategories
            .whereType<Map>()
            .map((e) => FeedCategory.fromMap(Map<String, dynamic>.from(e)))
            .where((c) => c.id.isNotEmpty && c.name.isNotEmpty)
            .toList()
        : null;
    final rawPaymentDays = map['musterPaymentDays'];
    final parsedPaymentDays = rawPaymentDays is List
        ? rawPaymentDays
            .map((e) => (e is num) ? e.toInt() : int.tryParse('$e') ?? 0)
            .where((d) => d >= 1 && d <= 31)
            .toList()
        : const <int>[];
    return DairyTenant(
      id: (map['id'] ?? '') as String,
      name: (map['name'] ?? '') as String,
      marathiName: (map['marathiName'] ?? '') as String,
      location: (map['location'] ?? '') as String,
      phone: (map['phone'] ?? '') as String,
      dairyCode: ((map['dairyCode'] ?? '') as String).trim(),
      ownerName: (map['ownerName'] ?? '') as String,
      musterFrequency: parseModelEnum(
        MusterFrequency.values,
        map['musterFrequency'],
        MusterFrequency.days15,
      ),
      cuttingMode: parseModelEnum(
        MusterCuttingMode.values,
        map['cuttingMode'],
        MusterCuttingMode.bagWise,
      ),
      paymentCollectionMode: parseModelEnum(
        DairyPaymentCollectionMode.values,
        map['paymentCollectionMode'],
        DairyPaymentCollectionMode.both,
      ),
      musterPaymentDays: parsedPaymentDays,
      whatsappSendMode: parseModelEnum(
        WhatsAppSendMode.values,
        map['whatsappSendMode'],
        WhatsAppSendMode.off,
      ),
      whatsappWebhookUrl: ((map['whatsappWebhookUrl'] ?? '') as String).trim(),
      whatsappFestivalMessage:
          ((map['whatsappFestivalMessage'] ?? '') as String).trim(),
      whatsappFestivalEnabled:
          (map['whatsappFestivalEnabled'] as bool?) ?? true,
      whatsappFestivalDelaySeconds:
          ((map['whatsappFestivalDelaySeconds'] as num?)?.toInt() ?? 6)
              .clamp(4, 120),
      smsSendMode: parseModelEnum(
        SmsSendMode.values,
        map['smsSendMode'],
        SmsSendMode.off,
      ),
      smsWebhookUrl: ((map['smsWebhookUrl'] ?? '') as String).trim(),
      smsFestivalMessage:
          ((map['smsFestivalMessage'] ?? '') as String).trim(),
      smsFestivalEnabled: (map['smsFestivalEnabled'] as bool?) ?? true,
      smsFestivalDelaySeconds:
          ((map['smsFestivalDelaySeconds'] as num?)?.toInt() ?? 2)
              .clamp(2, 120),
      backupFrequency: parseModelEnum(
        BackupFrequency.values,
        map['backupFrequency'],
        BackupFrequency.musterWise,
      ),
      backupEmail: (map['backupEmail'] ?? '') as String,
      lastBackupAt: map['lastBackupAt'] != null
          ? parseModelDate(map['lastBackupAt'])
          : null,
      license: DairyLicense.fromMap(licenseMap),
      createdAt: parseModelDate(map['createdAt']),
      feedCategories: parsedCategories,
      isDeleted: map['isDeleted'] == true,
      deletedAt: map['deletedAt'] != null
          ? parseModelDate(map['deletedAt'])
          : null,
      cachedStockValue: map['cachedStockValue'] != null
          ? parseModelDouble(map['cachedStockValue'])
          : null,
      cachedPendingDues: map['cachedPendingDues'] != null
          ? parseModelDouble(map['cachedPendingDues'])
          : null,
      cachedFarmerCount: map['cachedFarmerCount'] != null
          ? (map['cachedFarmerCount'] as num).toInt()
          : null,
    );
  }
}

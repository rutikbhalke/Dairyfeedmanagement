import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_notification.dart';
import '../models/app_preferences.dart';
import '../models/backup_models.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';
import '../repositories/dairy_repository.dart';
import '../services/app_lock_service.dart';
import '../services/auth_service.dart';
import '../services/backup_manager.dart';
import '../services/google_drive_service.dart';
import '../services/preferences_service.dart';

class TenantAdminOverview {
  const TenantAdminOverview({
    required this.tenant,
    required this.managers,
    required this.stockValue,
    required this.pendingDues,
    required this.farmerCount,
  });

  final DairyTenant tenant;
  final List<ManagerProfile> managers;
  final double stockValue;
  final double pendingDues;
  final int farmerCount;
}

class AppState extends ChangeNotifier {
  AppState({
    required this.repository,
    required this.preferences,
    AuthService? authService,
    AppLockService? appLockService,
    BackupManager? backupManager,
    DateTime Function()? clockProvider,
  })  : _authService = authService ?? InMemoryAuthService(),
        _appLockService = appLockService ?? LocalAuthAppLockService(),
        _clockProvider = clockProvider ?? DateTime.now,
        _backupManager = backupManager ??
            BackupManager(clockProvider: clockProvider ?? DateTime.now);

  final DairyRepository repository;
  final PreferencesService preferences;
  final AuthService _authService;
  final AppLockService _appLockService;
  final BackupManager _backupManager;
  final DateTime Function() _clockProvider;

  BackupMetadata _backupMetadata = const BackupMetadata();
  String? _loadedBackupMetaTenantId;
  final Map<String, DateTime> _lastReadNotificationsByTenant = {};
  final Set<String> _loadedNotifReadTenants = {};

  BackupManager get backupManager => _backupManager;
  BackupMetadata get backupMetadata => _backupMetadata;

  ThemeMode _themeMode = ThemeMode.light;
  AppThemePreset _themePreset = AppThemePreset.skyBlue;
  AppLanguage _language = AppLanguage.english;
  bool _appLockEnabled = false;
  bool _isAppLocked = false;
  bool _isAuthenticatingLock = false;
  UserSession _session = const UserSession(
    role: UserRole.manager,
    activeTenantId: '',
  );
  String? _selectedCycleIdOverride;
  String? _syncError;
  String _adminName = '';
  bool _initialized = false;

  int _cacheVersion = 0;
  int _tenantsVersion = -1;
  List<DairyTenant> _cachedTenants = const [];
  int _feedsVersion = -1;
  List<FeedItem> _cachedTenantFeeds = const [];
  int _farmersVersion = -1;
  List<FarmerAccount> _cachedTenantFarmers = const [];
  Map<String, FarmerAccount> _cachedFarmersById = const {};
  int _cyclesVersion = -1;
  List<MusterCycle> _cachedTenantCycles = const [];
  int _selectedTotalsVersion = -1;
  MusterCycleTotals? _cachedSelectedCycleTotals;
  int _selectedSummariesVersion = -1;
  List<FarmerMusterSummary> _cachedFarmerMusterSummaries = const [];
  int _activeSummariesVersion = -1;
  List<FarmerMusterSummary> _cachedActiveCycleSummaries = const [];
  Map<String, FarmerMusterSummary> _cachedActiveSummaryByFarmerId = const {};
  int _issuesByFarmerVersion = -1;
  Map<String, List<FeedIssueEntry>> _cachedIssuesByFarmerId = const {};
  int _paymentsByFarmerVersion = -1;
  Map<String, List<PaymentRecord>> _cachedPaymentsByFarmerId = const {};
  int _recentIssuesVersion = -1;
  List<FeedIssueEntry> _cachedRecentFeedIssues = const [];
  int _adminOverviewsVersion = -1;
  List<TenantAdminOverview> _cachedAdminOverviews = const [];
  int _periodReportsVersion = -1;
  final Map<String, PeriodReportData> _cachedPeriodReports = {};

  @override
  void notifyListeners() {
    _cacheVersion += 1;
    super.notifyListeners();
  }

  ThemeMode get themeMode => _themeMode;
  AppThemePreset get themePreset => _themePreset;
  AppLanguage get language => _language;
  bool get appLockEnabled => _appLockEnabled;
  bool get isAppLocked => _isAppLocked;
  bool get isAuthenticatingLock => _isAuthenticatingLock;
  UserSession get session => _session;
  bool get isAuthenticated => _session.isAuthenticated;
  bool get canSwitchToSuperAdmin => _session.loginRole == UserRole.superAdmin;
  bool get initialized => _initialized;
  String? get syncError => _syncError;
  String get adminName {
    final emailKey = _activeAdminEmailKey;
    final repoName = _snapshot.adminNames[emailKey];
    if (repoName != null && repoName.trim().isNotEmpty) {
      return repoName.trim();
    }
    return _adminName;
  }

  String get _activeAdminEmailKey {
    final sessionEmail = _session.userEmail?.trim().toLowerCase() ?? '';
    if (sessionEmail.isNotEmpty) return sessionEmail;
    return AppAuthCredentials.adminEmail;
  }
  AppStrings get strings => StringsProvider.of(_language);
  DateTime get currentDate => _clockProvider();

  void reportSyncError(String message) {
    _syncError = message;
    notifyListeners();
  }

  void clearSyncError() {
    if (_syncError == null) return;
    _syncError = null;
    notifyListeners();
  }

  void handleRemoteSnapshotUpdate() {
    _syncError = null;
    notifyListeners();
  }

  DairyStateSnapshot get _snapshot => repository.snapshot;

  List<DairyTenant> get tenants {
    if (_tenantsVersion != _cacheVersion) {
      _cachedTenants = _snapshot.tenants.where((t) => !t.isDeleted).toList();
      _tenantsVersion = _cacheVersion;
    }
    return _cachedTenants;
  }

  DairyTenant? get activeTenant {
    final activeTenants = tenants;
    final found = activeTenants.where((t) => t.id == _session.activeTenantId);
    if (found.isNotEmpty) return found.first;
    return activeTenants.isNotEmpty ? activeTenants.first : null;
  }

  String get _activeTenantId => activeTenant?.id ?? '';

  bool get isLicenseLocked =>
      _session.role == UserRole.manager &&
      (activeTenant?.license.isExpired ?? false);

  bool get isManagerAccessDisabled =>
      _session.isAuthenticated &&
      _session.loginRole == UserRole.manager &&
      !(activeManager?.isActive ?? true);

  List<ManagerProfile> get allManagers =>
      _snapshot.managers.where((m) => !m.isDeleted).toList();

  List<ManagerProfile> get activeTenantManagers => _snapshot.managers
      .where((m) => !m.isDeleted && m.tenantId == _activeTenantId)
      .toList();

  MusterFrequency get activeMusterFrequency =>
      activeTenant?.musterFrequency ?? MusterFrequency.days15;

  WhatsAppSendMode get whatsappSendMode =>
      activeTenant?.whatsappSendMode ?? WhatsAppSendMode.off;

  String get whatsappWebhookUrl => activeTenant?.whatsappWebhookUrl ?? '';

  String get whatsappFestivalMessage =>
      activeTenant?.whatsappFestivalMessage ?? '';

  bool get isWhatsAppFestivalEnabled =>
      activeTenant?.whatsappFestivalEnabled ?? true;

  int get whatsappFestivalDelaySeconds =>
      activeTenant?.whatsappFestivalDelaySeconds ?? 6;

  SmsSendMode get smsSendMode => activeTenant?.smsSendMode ?? SmsSendMode.off;

  String get smsWebhookUrl => activeTenant?.smsWebhookUrl ?? '';

  String get smsFestivalMessage => activeTenant?.smsFestivalMessage ?? '';

  bool get isSmsFestivalEnabled => activeTenant?.smsFestivalEnabled ?? true;

  int get smsFestivalDelaySeconds =>
      activeTenant?.smsFestivalDelaySeconds ?? 2;

  ManagerProfile? get activeManager {
    if (_session.activeManagerId != null) {
      final matched = activeTenantManagers
          .where((m) => m.id == _session.activeManagerId);
      if (matched.isNotEmpty) return matched.first;
    }
    final active = activeTenantManagers.where((m) => m.isActive);
    return active.isNotEmpty
        ? active.first
        : activeTenantManagers.firstOrNull;
  }

  List<FeedItem> get tenantFeeds {
    if (_feedsVersion != _cacheVersion) {
      _cachedTenantFeeds = _snapshot.feedItems
          .where((f) => !f.isDeleted && f.tenantId == _activeTenantId)
          .toList();
      _feedsVersion = _cacheVersion;
    }
    return _cachedTenantFeeds;
  }

  List<StockRestockEntry> get tenantRestockEntries {
    final entries = _snapshot.restockEntries
        .where((r) => r.tenantId == _activeTenantId)
        .toList()
      ..sort((a, b) {
        final cmp = b.restockDate.compareTo(a.restockDate);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    return entries;
  }

  List<StockRestockEntry> restockEntriesForFeed(String feedItemId) {
    final entries = _snapshot.restockEntries
        .where(
          (r) => r.tenantId == _activeTenantId && r.feedItemId == feedItemId,
        )
        .toList()
      ..sort((a, b) {
        final cmp = b.restockDate.compareTo(a.restockDate);
        return cmp != 0 ? cmp : b.id.compareTo(a.id);
      });
    return entries;
  }

  double get totalStockValue =>
      tenantFeeds.fold(0.0, (sum, item) => sum + item.stockValue);

  List<FarmerAccount> get tenantFarmers {
    _ensureFarmersCache();
    return _cachedTenantFarmers;
  }

  FarmerAccount? findFarmerById(String farmerId) {
    _ensureFarmersCache();
    return _cachedFarmersById[farmerId];
  }

  void _ensureFarmersCache() {
    if (_farmersVersion == _cacheVersion) return;
    final allTenantFarmers = _snapshot.farmers
        .where((f) => f.tenantId == _activeTenantId)
        .toList();
    _cachedTenantFarmers =
        allTenantFarmers.where((f) => !f.isDeleted).toList();
    // Keep soft-deleted farmers indexed by ID so historical feed issues,
    // payments, dashboard popups, and reports still show the member's name.
    _cachedFarmersById = {for (final f in allTenantFarmers) f.id: f};
    _farmersVersion = _cacheVersion;
  }

  List<FarmerAccount> get _tenantFarmersIncludingDeleted {
    _ensureFarmersCache();
    return _cachedFarmersById.values.toList();
  }

  List<MusterCycle> get tenantCycles {
    if (_cyclesVersion != _cacheVersion) {
      _cachedTenantCycles = _snapshot.musterCycles
          .where((c) => c.tenantId == _activeTenantId)
          .toList()
        ..sort((a, b) => b.startDate.compareTo(a.startDate));
      _cyclesVersion = _cacheVersion;
    }
    return _cachedTenantCycles;
  }

  MusterCycle? get selectedCycle {
    final cycles = tenantCycles;
    if (cycles.isEmpty) return null;
    if (_selectedCycleIdOverride != null) {
      final matched = cycles.where((c) => c.id == _selectedCycleIdOverride);
      if (matched.isNotEmpty) return matched.first;
      final reportMatched = reportAvailableMusterCycles
          .where((c) => c.id == _selectedCycleIdOverride);
      if (reportMatched.isNotEmpty) return reportMatched.first;
    }
    final active = cycles.where((c) => c.status == MusterStatus.active);
    return active.isNotEmpty ? active.first : cycles.first;
  }

  MusterCycleTotals? get selectedCycleTotals {
    if (_selectedTotalsVersion == _cacheVersion) {
      return _cachedSelectedCycleTotals;
    }
    final cycle = selectedCycle;
    if (cycle == null) {
      _cachedSelectedCycleTotals = null;
      _selectedTotalsVersion = _cacheVersion;
      return null;
    }
    final recorded = repository.computeMusterCycleTotals(_activeTenantId, cycle.id);
    if (recorded != null) {
      _cachedSelectedCycleTotals = recorded;
      _selectedTotalsVersion = _cacheVersion;
      return recorded;
    }
    final summaries = farmerMusterSummaries;
    final computed = MusterCycleTotals(
      cycle: cycle,
      totalOpeningCarryForward:
          summaries.fold(0.0, (s, r) => s + r.openingCarryForward),
      totalFeedIssuedAmount:
          summaries.fold(0.0, (s, r) => s + r.feedTakenAmount),
      totalPaymentsReceived:
          summaries.fold(0.0, (s, r) => s + r.paymentsReceived),
      totalNetPendingBalance:
          summaries.fold(0.0, (s, r) => s + r.netPendingBalance),
      activeFarmerCount: summaries
          .where((s) =>
              s.openingCarryForward != 0 ||
              s.feedTakenAmount > 0 ||
              s.paymentsReceived > 0)
          .length,
    );
    _cachedSelectedCycleTotals = computed;
    _selectedTotalsVersion = _cacheVersion;
    return computed;
  }

  List<FarmerMusterSummary> get farmerMusterSummaries {
    if (_selectedSummariesVersion == _cacheVersion) {
      return _cachedFarmerMusterSummaries;
    }
    final cycle = selectedCycle;
    if (cycle == null) {
      _cachedFarmerMusterSummaries = const [];
      _selectedSummariesVersion = _cacheVersion;
      return const [];
    }
    if (tenantCycles.any((c) => c.id == cycle.id)) {
      _cachedFarmerMusterSummaries =
          repository.computeFarmerMusterSummaries(_activeTenantId, cycle.id);
      _selectedSummariesVersion = _cacheVersion;
      return _cachedFarmerMusterSummaries;
    }
    final report = buildPeriodReport(
      periodType: ReportPeriodType.muster,
      cycleId: cycle.id,
    );
    _cachedFarmerMusterSummaries = report.memberRows
        .map(
          (r) => FarmerMusterSummary(
            farmer: r.farmer,
            musterCycleId: cycle.id,
            openingCarryForward: r.openingBalance,
            feedTakenAmount: r.feedAmount,
            paymentsReceived: r.paymentsAmount,
            netPendingBalance: r.pendingBalance,
            issueEntries: r.issueEntries,
            paymentRecords: r.paymentRecords,
          ),
        )
        .toList();
    _selectedSummariesVersion = _cacheVersion;
    return _cachedFarmerMusterSummaries;
  }

  List<FarmerMusterSummary> get activeCycleFarmerSummaries {
    _ensureActiveSummariesCache();
    return _cachedActiveCycleSummaries;
  }

  FarmerMusterSummary? activeSummaryForMember(String farmerId) {
    _ensureActiveSummariesCache();
    return _cachedActiveSummaryByFarmerId[farmerId];
  }

  void _ensureActiveSummariesCache() {
    if (_activeSummariesVersion == _cacheVersion) return;
    final cycles = tenantCycles;
    if (cycles.isEmpty) {
      _cachedActiveCycleSummaries = const [];
      _cachedActiveSummaryByFarmerId = const {};
      _activeSummariesVersion = _cacheVersion;
      return;
    }
    final active = cycles.where((c) => c.status == MusterStatus.active);
    final cycle = active.isNotEmpty ? active.first : cycles.first;
    final list = repository.computeFarmerMusterSummaries(_activeTenantId, cycle.id);
    _cachedActiveCycleSummaries = list;
    _cachedActiveSummaryByFarmerId = {for (final s in list) s.farmer.id: s};
    _activeSummariesVersion = _cacheVersion;
  }

  List<FeedIssueEntry> feedIssuesForMember(String farmerId) {
    if (_issuesByFarmerVersion != _cacheVersion) {
      final grouped = <String, List<FeedIssueEntry>>{};
      for (final issue in _snapshot.feedIssues) {
        if (issue.tenantId != _activeTenantId) continue;
        (grouped[issue.farmerId] ??= []).add(issue);
      }
      for (final list in grouped.values) {
        list.sort((a, b) => b.issuedDate.compareTo(a.issuedDate));
      }
      _cachedIssuesByFarmerId = grouped;
      _issuesByFarmerVersion = _cacheVersion;
    }
    return _cachedIssuesByFarmerId[farmerId] ?? const [];
  }

  List<PaymentRecord> paymentsForMember(String farmerId) {
    if (_paymentsByFarmerVersion != _cacheVersion) {
      final grouped = <String, List<PaymentRecord>>{};
      for (final payment in _snapshot.payments) {
        if (payment.tenantId != _activeTenantId) continue;
        (grouped[payment.farmerId] ??= []).add(payment);
      }
      for (final list in grouped.values) {
        list.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
      }
      _cachedPaymentsByFarmerId = grouped;
      _paymentsByFarmerVersion = _cacheVersion;
    }
    return _cachedPaymentsByFarmerId[farmerId] ?? const [];
  }

  List<MusterCycle> get reportAvailableMusterCycles {
    final now = _clockProvider();
    final today = DateTime(now.year, now.month, now.day);
    final recorded = List<MusterCycle>.from(tenantCycles);
    final result = <MusterCycle>[...recorded];

    // Ensure at least the past 1 year (13 calendar months) of muster slots are available.
    for (var offset = 0; offset <= 12; offset++) {
      final monthDate = DateTime(now.year, now.month - offset);
      final slots = MusterCalendarHelper.buildMonthSchedule(
        monthDate.year,
        monthDate.month,
        activeMusterFrequency,
      );
      for (final slot in slots) {
        if (slot.start.isAfter(today)) continue;
        final overlapsRecorded = recorded.any(
          (c) =>
              !c.endDate.isBefore(slot.start) && !c.startDate.isAfter(slot.end),
        );
        if (!overlapsRecorded) {
          result.add(
            MusterCycle(
              id: 'hist_${monthDate.year}_${monthDate.month}_${slot.half.name}',
              tenantId: _activeTenantId,
              startDate: slot.start,
              endDate: slot.end,
              half: slot.half,
              status: MusterStatus.settled,
            ),
          );
        }
      }
    }

    result.sort((a, b) => b.startDate.compareTo(a.startDate));
    return result;
  }

  List<DateTime> get reportAvailableMonths {
    final now = _clockProvider();
    final keys = <String, DateTime>{};
    for (var offset = 0; offset <= 12; offset++) {
      final monthDate = DateTime(now.year, now.month - offset);
      final key =
          '${monthDate.year}-${monthDate.month.toString().padLeft(2, '0')}';
      keys.putIfAbsent(key, () => monthDate);
    }
    for (final c in tenantCycles) {
      final key = '${c.startDate.year}-${c.startDate.month.toString().padLeft(2, '0')}';
      keys.putIfAbsent(key, () => DateTime(c.startDate.year, c.startDate.month));
    }
    for (final i in recentTenantFeedIssues) {
      final key = '${i.issuedDate.year}-${i.issuedDate.month.toString().padLeft(2, '0')}';
      keys.putIfAbsent(key, () => DateTime(i.issuedDate.year, i.issuedDate.month));
    }
    for (final p in _snapshot.payments.where((p) => p.tenantId == _activeTenantId)) {
      final key =
          '${p.paymentDate.year}-${p.paymentDate.month.toString().padLeft(2, '0')}';
      keys.putIfAbsent(
        key,
        () => DateTime(p.paymentDate.year, p.paymentDate.month),
      );
    }
    final list = keys.values.toList()..sort((a, b) => b.compareTo(a));
    return list;
  }

  List<int> get reportAvailableYears {
    final now = _clockProvider();
    final years = <int>{
      now.year,
      now.year - 1,
      for (final c in tenantCycles) c.startDate.year,
      for (final i in recentTenantFeedIssues) i.issuedDate.year,
      for (final p in _snapshot.payments.where((p) => p.tenantId == _activeTenantId))
        p.paymentDate.year,
    }.toList()
      ..sort((a, b) => b.compareTo(a));
    return years;
  }

  PeriodReportData buildPeriodReport({
    required ReportPeriodType periodType,
    String? cycleId,
    DateTime? month,
    int? year,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    if (_periodReportsVersion != _cacheVersion) {
      _cachedPeriodReports.clear();
      _periodReportsVersion = _cacheVersion;
    }
    final startKey = startDate != null
        ? '${startDate.year}-${startDate.month}-${startDate.day}'
        : '';
    final endKey = endDate != null
        ? '${endDate.year}-${endDate.month}-${endDate.day}'
        : '';
    final cacheKey =
        '${periodType.name}|${cycleId ?? ''}|${month?.year ?? ''}-${month?.month ?? ''}|${year ?? ''}|$startKey|$endKey';
    final cached = _cachedPeriodReports[cacheKey];
    if (cached != null) return cached;

    final computed = _computePeriodReport(
      periodType: periodType,
      cycleId: cycleId,
      month: month,
      year: year,
      startDate: startDate,
      endDate: endDate,
    );
    _cachedPeriodReports[cacheKey] = computed;
    return computed;
  }

  PeriodReportData _computePeriodReport({
    required ReportPeriodType periodType,
    String? cycleId,
    DateTime? month,
    int? year,
    DateTime? startDate,
    DateTime? endDate,
  }) {
    final orderedCycles = List<MusterCycle>.from(tenantCycles)
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

    if (periodType == ReportPeriodType.customRange) {
      final now = _clockProvider();
      final fallbackStart = DateTime(now.year, now.month, 1);
      final fallbackEnd = DateTime(now.year, now.month, now.day);
      var from = startDate ?? fallbackStart;
      var to = endDate ?? fallbackEnd;
      if (to.isBefore(from)) {
        final tmp = from;
        from = to;
        to = tmp;
      }
      final startDay = DateTime(from.year, from.month, from.day);
      final endDay = DateTime(to.year, to.month, to.day, 23, 59, 59, 999);
      final isMilkBillOnly = activeTenant?.paymentCollectionMode ==
          DairyPaymentCollectionMode.milkBillDeduction;

      final rows = _tenantFarmersIncludingDeleted.map((farmer) {
        final rawOpening = _computePriorBalanceForFarmer(
          farmer.id,
          startDay,
          isMilkBillOnly,
        );
        final opening = rawOpening.abs() < 0.01 ? 0.0 : rawOpening;

        final issues = _snapshot.feedIssues
            .where(
              (i) =>
                  i.tenantId == _activeTenantId &&
                  i.farmerId == farmer.id &&
                  !i.issuedDate.isBefore(startDay) &&
                  !i.issuedDate.isAfter(endDay),
            )
            .toList()
          ..sort((a, b) => b.issuedDate.compareTo(a.issuedDate));
        final payments = _snapshot.payments
            .where(
              (p) =>
                  p.tenantId == _activeTenantId &&
                  p.farmerId == farmer.id &&
                  !p.paymentDate.isBefore(startDay) &&
                  !p.paymentDate.isAfter(endDay),
            )
            .toList()
          ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

        final feedAmt = issues.fold<double>(0.0, (sum, i) => sum + i.totalCost);
        final paidAmt = payments.fold<double>(0.0, (sum, p) => sum + p.amount);
        final rawPending = opening + feedAmt - paidAmt;
        return MemberReportRow(
          farmer: farmer,
          openingBalance: opening,
          feedAmount: feedAmt,
          paymentsAmount: paidAmt,
          pendingBalance: rawPending <= 0.01 ? 0.0 : rawPending,
          issueEntries: issues,
          paymentRecords: payments,
        );
      }).where(
        (r) =>
            !r.farmer.isDeleted ||
            r.openingBalance.abs() > 0.01 ||
            r.issueEntries.isNotEmpty ||
            r.paymentRecords.isNotEmpty,
      ).toList();

      return PeriodReportData(
        periodType: ReportPeriodType.customRange,
        periodLabel: AppFormatters.formatDateRange(startDay, to, _language),
        totalOpeningBalance:
            rows.fold(0.0, (sum, r) => sum + r.openingBalance),
        totalFeedAmount: rows.fold(0.0, (sum, r) => sum + r.feedAmount),
        totalPaymentsAmount:
            rows.fold(0.0, (sum, r) => sum + r.paymentsAmount),
        totalPendingBalance:
            rows.fold(0.0, (sum, r) => sum + r.pendingBalance),
        memberRows: rows,
        startDate: startDay,
        endDate: DateTime(to.year, to.month, to.day),
      );
    }

    if (periodType == ReportPeriodType.muster) {
      final allReportCycles = reportAvailableMusterCycles;
      final targetCycle = cycleId != null
          ? allReportCycles.where((c) => c.id == cycleId).firstOrNull
          : (selectedCycle ?? allReportCycles.firstOrNull);
      if (targetCycle == null) {
        return const PeriodReportData(
          periodType: ReportPeriodType.muster,
          periodLabel: '-',
          totalOpeningBalance: 0,
          totalFeedAmount: 0,
          totalPaymentsAmount: 0,
          totalPendingBalance: 0,
          memberRows: [],
        );
      }
      final isRecordedCycle = orderedCycles.any((c) => c.id == targetCycle.id);
      if (!isRecordedCycle) {
        final startDay = DateTime(
          targetCycle.startDate.year,
          targetCycle.startDate.month,
          targetCycle.startDate.day,
        );
        final endDay = DateTime(
          targetCycle.endDate.year,
          targetCycle.endDate.month,
          targetCycle.endDate.day,
          23,
          59,
          59,
          999,
        );
        final rows = _tenantFarmersIncludingDeleted.map((farmer) {
          final issues = _snapshot.feedIssues
              .where(
                (i) =>
                    i.tenantId == _activeTenantId &&
                    i.farmerId == farmer.id &&
                    !i.issuedDate.isBefore(startDay) &&
                    !i.issuedDate.isAfter(endDay),
              )
              .toList()
            ..sort((a, b) => b.issuedDate.compareTo(a.issuedDate));
          final payments = _snapshot.payments
              .where(
                (p) =>
                    p.tenantId == _activeTenantId &&
                    p.farmerId == farmer.id &&
                    !p.paymentDate.isBefore(startDay) &&
                    !p.paymentDate.isAfter(endDay),
              )
              .toList()
            ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
          final feedAmt = issues.fold<double>(0.0, (s, e) => s + e.totalCost);
          final paidAmt = payments.fold<double>(0.0, (s, p) => s + p.amount);
          final rawPending = feedAmt - paidAmt;
          return MemberReportRow(
            farmer: farmer,
            openingBalance: 0,
            feedAmount: feedAmt,
            paymentsAmount: paidAmt,
            pendingBalance: rawPending <= 0.01 ? 0.0 : rawPending,
            issueEntries: issues,
            paymentRecords: payments,
          );
        }).where(
          (r) =>
              !r.farmer.isDeleted ||
              r.issueEntries.isNotEmpty ||
              r.paymentRecords.isNotEmpty,
        ).toList();
        return PeriodReportData(
          periodType: ReportPeriodType.muster,
          periodLabel: AppFormatters.formatMusterRange(targetCycle, _language),
          totalOpeningBalance: 0,
          totalFeedAmount: rows.fold(0.0, (s, r) => s + r.feedAmount),
          totalPaymentsAmount: rows.fold(0.0, (s, r) => s + r.paymentsAmount),
          totalPendingBalance: rows.fold(0.0, (s, r) => s + r.pendingBalance),
          memberRows: rows,
          startDate: targetCycle.startDate,
          endDate: targetCycle.endDate,
        );
      }
      final summaries = repository.computeFarmerMusterSummaries(
        _activeTenantId,
        targetCycle.id,
      );
      final rows = summaries
          .map(
            (s) => MemberReportRow(
              farmer: s.farmer,
              openingBalance: s.openingCarryForward,
              feedAmount: s.feedTakenAmount,
              paymentsAmount: s.paymentsReceived,
              pendingBalance: s.netPendingBalance,
              issueEntries: s.issueEntries,
              paymentRecords: s.paymentRecords,
            ),
          )
          .toList();
      return PeriodReportData(
        periodType: ReportPeriodType.muster,
        periodLabel: AppFormatters.formatMusterRange(targetCycle, _language),
        totalOpeningBalance:
            rows.fold(0.0, (sum, r) => sum + r.openingBalance),
        totalFeedAmount: rows.fold(0.0, (sum, r) => sum + r.feedAmount),
        totalPaymentsAmount:
            rows.fold(0.0, (sum, r) => sum + r.paymentsAmount),
        totalPendingBalance:
            rows.fold(0.0, (sum, r) => sum + r.pendingBalance),
        memberRows: rows,
        startDate: targetCycle.startDate,
        endDate: targetCycle.endDate,
      );
    }

    final List<MusterCycle> matchingCycles;
    final String periodLabel;
    final DateTime periodStart;
    final bool Function(DateTime) dateMatches;

    if (periodType == ReportPeriodType.month) {
      final targetMonth = month ??
          (reportAvailableMonths.isNotEmpty
              ? reportAvailableMonths.first
              : DateTime.now());
      matchingCycles = orderedCycles
          .where(
            (c) =>
                c.startDate.year == targetMonth.year &&
                c.startDate.month == targetMonth.month,
          )
          .toList();
      periodLabel = AppFormatters.formatMonthYear(targetMonth, _language);
      periodStart = DateTime(targetMonth.year, targetMonth.month, 1);
      dateMatches = (d) =>
          d.year == targetMonth.year && d.month == targetMonth.month;
    } else {
      final targetYear = year ??
          (reportAvailableYears.isNotEmpty
              ? reportAvailableYears.first
              : DateTime.now().year);
      matchingCycles =
          orderedCycles.where((c) => c.startDate.year == targetYear).toList();
      periodLabel = '$targetYear';
      periodStart = DateTime(targetYear, 1, 1);
      dateMatches = (d) => d.year == targetYear;
    }

    final isMilkBillOnly = activeTenant?.paymentCollectionMode ==
        DairyPaymentCollectionMode.milkBillDeduction;
    final openingMap = <String, double>{};
    if (matchingCycles.isNotEmpty) {
      final firstSummaries = repository.computeFarmerMusterSummaries(
        _activeTenantId,
        matchingCycles.first.id,
      );
      for (final s in firstSummaries) {
        openingMap[s.farmer.id] = s.openingCarryForward;
      }
    }

    final rows = _tenantFarmersIncludingDeleted.map((farmer) {
      final issues = _snapshot.feedIssues
          .where(
            (i) =>
                i.tenantId == _activeTenantId &&
                i.farmerId == farmer.id &&
                dateMatches(i.issuedDate),
          )
          .toList()
        ..sort((a, b) => b.issuedDate.compareTo(a.issuedDate));
      final payments = _snapshot.payments
          .where(
            (p) =>
                p.tenantId == _activeTenantId &&
                p.farmerId == farmer.id &&
                dateMatches(p.paymentDate),
          )
          .toList()
        ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

      double opening;
      if (openingMap.containsKey(farmer.id)) {
        opening = openingMap[farmer.id]!;
      } else {
        opening = _computePriorBalanceForFarmer(
          farmer.id,
          periodStart,
          isMilkBillOnly,
        );
      }
      final cleanedOpening = opening.abs() < 0.01 ? 0.0 : opening;
      final feedAmt = issues.fold<double>(0.0, (sum, i) => sum + i.totalCost);
      final paidAmt = payments.fold<double>(0.0, (sum, p) => sum + p.amount);
      final rawPending = cleanedOpening + feedAmt - paidAmt;

      return MemberReportRow(
        farmer: farmer,
        openingBalance: cleanedOpening,
        feedAmount: feedAmt,
        paymentsAmount: paidAmt,
        pendingBalance: rawPending <= 0.01 ? 0.0 : rawPending,
        issueEntries: issues,
        paymentRecords: payments,
      );
    }).where(
      (r) =>
          !r.farmer.isDeleted ||
          r.openingBalance.abs() > 0.01 ||
          r.issueEntries.isNotEmpty ||
          r.paymentRecords.isNotEmpty,
    ).toList();

    return PeriodReportData(
      periodType: periodType,
      periodLabel: periodLabel,
      totalOpeningBalance: rows.fold(0.0, (sum, r) => sum + r.openingBalance),
      totalFeedAmount: rows.fold(0.0, (sum, r) => sum + r.feedAmount),
      totalPaymentsAmount: rows.fold(0.0, (sum, r) => sum + r.paymentsAmount),
      totalPendingBalance: rows.fold(0.0, (sum, r) => sum + r.pendingBalance),
      memberRows: rows,
    );
  }

  /// Computes prior opening balance strictly before [beforeDate]. In
  /// `milkBillDeduction` mode, groups entries by cycle so cycles with explicit
  /// payments never double-deduct non-deferred feed while unpaid legacy cycles
  /// continue carrying forward deferred items only.
  double _computePriorBalanceForFarmer(
    String farmerId,
    DateTime beforeDate,
    bool isMilkBillOnly,
  ) {
    final priorIssues = _snapshot.feedIssues.where(
      (i) =>
          i.tenantId == _activeTenantId &&
          i.farmerId == farmerId &&
          i.issuedDate.isBefore(beforeDate),
    );
    final priorPayments = _snapshot.payments.where(
      (p) =>
          p.tenantId == _activeTenantId &&
          p.farmerId == farmerId &&
          p.paymentDate.isBefore(beforeDate),
    );
    if (!isMilkBillOnly) {
      final totalFeed =
          priorIssues.fold<double>(0.0, (sum, e) => sum + e.totalCost);
      final totalPaid =
          priorPayments.fold<double>(0.0, (sum, p) => sum + p.amount);
      return totalFeed - totalPaid;
    }

    final cycleIds = <String>{
      for (final i in priorIssues) i.musterCycleId,
      for (final p in priorPayments) p.musterCycleId,
    };
    var carry = 0.0;
    for (final cid in cycleIds) {
      final cIssues = priorIssues.where((i) => i.musterCycleId == cid);
      final cPaid = priorPayments
          .where((p) => p.musterCycleId == cid)
          .fold<double>(0.0, (sum, p) => sum + p.amount);
      final allFeed = cIssues.fold<double>(0.0, (sum, e) => sum + e.totalCost);
      final deferredFeed = cIssues
          .where((e) => e.deferToNextMuster)
          .fold<double>(0.0, (sum, e) => sum + e.totalCost);
      final cycleFeed = cPaid > 0.01 ? allFeed : deferredFeed;
      carry += cycleFeed - cPaid;
    }
    return carry;
  }

  List<FeedIssueEntry> get recentTenantFeedIssues {
    if (_recentIssuesVersion != _cacheVersion) {
      _cachedRecentFeedIssues = _snapshot.feedIssues
          .where((i) => i.tenantId == _activeTenantId)
          .toList()
        ..sort((a, b) => b.issuedDate.compareTo(a.issuedDate));
      _recentIssuesVersion = _cacheVersion;
    }
    return _cachedRecentFeedIssues;
  }

  List<TenantAdminOverview> get adminOverviews {
    if (_adminOverviewsVersion == _cacheVersion) {
      return _cachedAdminOverviews;
    }
    _cachedAdminOverviews = tenants.map((tenant) {
      final tFeeds = _snapshot.feedItems
          .where((f) => !f.isDeleted && f.tenantId == tenant.id)
          .toList();
      final tFarmers = _snapshot.farmers
          .where((f) => !f.isDeleted && f.tenantId == tenant.id)
          .toList();
      final tManagers = _snapshot.managers
          .where((m) => !m.isDeleted && m.tenantId == tenant.id)
          .toList();
      final cycles = _snapshot.musterCycles
          .where((c) => c.tenantId == tenant.id)
          .toList()
        ..sort((a, b) => b.startDate.compareTo(a.startDate));
      final hasLoadedTenantScope =
          tFeeds.isNotEmpty || tFarmers.isNotEmpty || cycles.isNotEmpty;
      final pending = cycles.isNotEmpty
          ? (repository
                  .computeMusterCycleTotals(tenant.id, cycles.first.id)
                  ?.totalNetPendingBalance ??
              0.0)
          : (tenant.cachedPendingDues ?? 0.0);

      return TenantAdminOverview(
        tenant: tenant,
        managers: tManagers,
        stockValue: hasLoadedTenantScope
            ? tFeeds.fold(0.0, (sum, item) => sum + item.stockValue)
            : (tenant.cachedStockValue ?? 0.0),
        pendingDues: pending,
        farmerCount: hasLoadedTenantScope
            ? tFarmers.length
            : (tenant.cachedFarmerCount ?? 0),
      );
    }).toList();
    _adminOverviewsVersion = _cacheVersion;
    return _cachedAdminOverviews;
  }

  int get activeLicensesCount =>
      tenants.where((t) => t.license.status == LicenseStatus.active).length;

  int get expiringSoonLicensesCount =>
      tenants.where((t) => t.license.isExpiringSoon()).length;

  int get expiredLicensesCount =>
      tenants.where((t) => t.license.status == LicenseStatus.expired).length;

  int get activeManagersCount =>
      _snapshot.managers.where((m) => !m.isDeleted && m.isActive).length;

  double get crossDairyStockValue =>
      adminOverviews.fold(0.0, (sum, o) => sum + o.stockValue);

  double get crossDairyPendingDues =>
      adminOverviews.fold(0.0, (sum, o) => sum + o.pendingDues);

  Future<void> loadPreferences() async {
    _themeMode = await preferences.loadThemeMode();
    _themePreset = await preferences.loadThemePreset();
    _language = await preferences.loadLanguage();
    _adminName = await preferences.loadAdminName();
    _appLockEnabled = await preferences.loadAppLockEnabled();
    final loadedSession = await preferences.loadSession();
    final validTenant = loadedSession.activeTenantId.isNotEmpty &&
        tenants.any((t) => t.id == loadedSession.activeTenantId);
    final matchedManager = loadedSession.loginRole == UserRole.manager &&
            loadedSession.activeManagerId != null
        ? _snapshot.managers
            .where(
              (m) => !m.isDeleted && m.id == loadedSession.activeManagerId,
            )
            .firstOrNull
        : null;
    final passwordStillValid = matchedManager == null ||
        loadedSession.sessionPasswordVersion == null ||
        matchedManager.passwordVersion == loadedSession.sessionPasswordVersion;
    final validManager = loadedSession.loginRole != UserRole.manager ||
        (matchedManager != null && passwordStillValid);
    if (!validTenant || !validManager) {
      _session = loadedSession.copyWith(
        isAuthenticated: loadedSession.loginRole == UserRole.superAdmin &&
            loadedSession.isAuthenticated,
        activeTenantId: tenants.isNotEmpty ? tenants.first.id : '',
        clearManager: true,
        clearPasswordVersion: true,
      );
    } else {
      _session = loadedSession;
    }
    _isAppLocked = _appLockEnabled && _session.isAuthenticated;
    _syncRepositoryTenantScope();
    await _ensureNotifReadLoaded(_activeTenantId);
    _initialized = true;
    notifyListeners();
  }

  Future<AppLockCapability> getAppLockCapability() =>
      _appLockService.getCapability();

  Future<AppLockResult> setAppLockEnabled(bool enabled) async {
    if (_isAuthenticatingLock) return AppLockResult.cancelled;
    final capability = await _appLockService.getCapability();

    if (enabled) {
      if (!capability.supported) return AppLockResult.notAvailable;
      _isAuthenticatingLock = true;
      notifyListeners();
      AppLockResult result;
      try {
        result = await _appLockService.authenticate(
          localizedReason: strings.appLockAuthReasonEnable,
          biometricOnly: false,
        );
      } finally {
        _isAuthenticatingLock = false;
      }
      if (result == AppLockResult.authenticated) {
        _appLockEnabled = true;
        _isAppLocked = false;
        await preferences.saveAppLockEnabled(true);
      }
      notifyListeners();
      return result;
    } else {
      if (capability.supported) {
        _isAuthenticatingLock = true;
        notifyListeners();
        AppLockResult result;
        try {
          result = await _appLockService.authenticate(
            localizedReason: strings.appLockAuthReasonDisable,
            biometricOnly: false,
          );
        } finally {
          _isAuthenticatingLock = false;
        }
        if (result != AppLockResult.authenticated &&
            result != AppLockResult.notAvailable &&
            result != AppLockResult.notEnrolled) {
          notifyListeners();
          return result;
        }
      }
      _appLockEnabled = false;
      _isAppLocked = false;
      await preferences.saveAppLockEnabled(false);
      notifyListeners();
      return AppLockResult.authenticated;
    }
  }

  void lockAppNow() {
    if (!_appLockEnabled || !_session.isAuthenticated || _isAuthenticatingLock) {
      return;
    }
    if (!_isAppLocked) {
      _isAppLocked = true;
      notifyListeners();
    }
  }

  Future<AppLockResult> unlockWithDeviceAuth() async {
    if (!_isAppLocked) return AppLockResult.authenticated;
    if (_isAuthenticatingLock) return AppLockResult.cancelled;
    _isAuthenticatingLock = true;
    notifyListeners();
    AppLockResult result;
    try {
      result = await _appLockService.authenticate(
        localizedReason: strings.appLockAuthReasonUnlock,
        biometricOnly: false,
      );
    } finally {
      _isAuthenticatingLock = false;
    }
    if (result == AppLockResult.authenticated) {
      _isAppLocked = false;
    }
    notifyListeners();
    return result;
  }

  void _syncRepositoryTenantScope() {
    if (_session.isAuthenticated &&
        _session.role == UserRole.manager &&
        _activeTenantId.isNotEmpty) {
      repository.setActiveTenantScope(_activeTenantId);
    } else {
      repository.setActiveTenantScope(null);
    }
  }

  Future<void> toggleTheme() async {
    _themeMode =
        _themeMode == ThemeMode.light ? ThemeMode.dark : ThemeMode.light;
    notifyListeners();
    await preferences.saveThemeMode(_themeMode);
  }

  Future<void> setThemePreset(AppThemePreset preset) async {
    if (_themePreset == preset) return;
    _themePreset = preset;
    notifyListeners();
    await preferences.saveThemePreset(preset);
  }

  Future<void> toggleLanguage() async {
    _language = _language == AppLanguage.english
        ? AppLanguage.marathi
        : AppLanguage.english;
    notifyListeners();
    await preferences.saveLanguage(_language);
  }

  Future<void> updateAdminName(String name) async {
    final clean = name.trim();
    if (clean.isEmpty) return;
    final emailKey = _activeAdminEmailKey;
    _adminName = clean;
    repository.saveAdminName(email: emailKey, name: clean);
    notifyListeners();
    await preferences.saveAdminName(clean);
  }

  Future<AuthActionResult> login({
    required UserRole role,
    required String email,
    required String password,
  }) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      return (error: LoginError.emptyEmail, detail: null);
    }
    if (!normalizedEmail.contains('@') || !normalizedEmail.contains('.')) {
      return (error: LoginError.invalidEmailFormat, detail: null);
    }
    if (password.isEmpty) {
      return (error: LoginError.emptyPassword, detail: null);
    }

    var resolvedTenantId = tenants.isNotEmpty ? tenants.first.id : '';
    String? resolvedManagerId;
    int? resolvedPasswordVersion;

    if (role == UserRole.superAdmin) {
      final result = await _authService.signInSuperAdmin(
        email: normalizedEmail,
        password: password,
      );
      if (result.error != null) {
        return result;
      }
    } else {
      final matchedManager = _snapshot.managers
          .where(
            (m) =>
                !m.isDeleted &&
                m.email.trim().toLowerCase() == normalizedEmail &&
                m.password == password,
          )
          .firstOrNull;
      if (matchedManager == null) {
        return (error: LoginError.invalidCredentials, detail: null);
      }
      if (!matchedManager.isActive) {
        return (error: LoginError.managerAccessDisabled, detail: null);
      }
      resolvedTenantId = matchedManager.tenantId;
      resolvedManagerId = matchedManager.id;
      resolvedPasswordVersion = matchedManager.passwordVersion;
    }

    _selectedCycleIdOverride = null;
    _isAppLocked = false;
    if (role == UserRole.superAdmin) {
      _adminName = _snapshot.adminNames[normalizedEmail] ?? '';
    }
    _session = UserSession(
      isAuthenticated: true,
      role: role,
      loginRole: role,
      activeTenantId: resolvedTenantId,
      activeManagerId: resolvedManagerId,
      userEmail: normalizedEmail,
      sessionPasswordVersion: resolvedPasswordVersion,
    );
    _syncRepositoryTenantScope();
    notifyListeners();
    await preferences.saveSession(_session);
    return (error: null, detail: null);
  }

  Future<AuthActionResult> sendPasswordResetEmail(String email) async {
    final normalizedEmail = email.trim().toLowerCase();
    if (normalizedEmail.isEmpty) {
      return (error: LoginError.emptyEmail, detail: null);
    }
    if (!normalizedEmail.contains('@') || !normalizedEmail.contains('.')) {
      return (error: LoginError.invalidEmailFormat, detail: null);
    }
    return _authService.sendPasswordResetEmail(email: normalizedEmail);
  }

  Future<AuthActionResult> changeSuperAdminPassword({
    required String oldPassword,
    required String newPassword,
  }) async {
    if (oldPassword.isEmpty || newPassword.isEmpty) {
      return (error: LoginError.emptyPassword, detail: null);
    }
    if (newPassword.length < 6) {
      return (error: LoginError.weakPassword, detail: null);
    }
    if (newPassword == oldPassword) {
      return (error: LoginError.samePassword, detail: null);
    }
    return _authService.changeSuperAdminPassword(
      email: _session.userEmail,
      oldPassword: oldPassword,
      newPassword: newPassword,
    );
  }

  /// Verifies the currently signed-in user's login password before sensitive
  /// actions such as clearing all dairy data.
  Future<AuthActionResult> verifyCurrentLoginPassword(String password) async {
    if (password.isEmpty) {
      return (error: LoginError.emptyPassword, detail: null);
    }
    if (_session.loginRole == UserRole.superAdmin) {
      return _authService.verifySuperAdminPassword(
        email: _session.userEmail,
        password: password,
      );
    }
    final manager = activeManager ??
        _snapshot.managers
            .where(
              (m) =>
                  !m.isDeleted &&
                  m.email.trim().toLowerCase() ==
                      (_session.userEmail ?? '').trim().toLowerCase(),
            )
            .firstOrNull;
    if (manager != null && manager.password == password) {
      return (error: null, detail: null);
    }
    return (error: LoginError.invalidCredentials, detail: null);
  }

  /// Clears all business data for [tenantId] while preserving the dairy
  /// profile, license, and manager login credentials. Restricted to Super Admin.
  Future<void> clearAllTenantData(String tenantId) async {
    if (_session.loginRole != UserRole.superAdmin) {
      throw StateError('Only Super Admin can clear all dairy data');
    }
    if (tenantId.isEmpty) {
      throw StateError('No dairy selected');
    }
    await repository.clearAllTenantData(tenantId);
    if (_activeTenantId == tenantId) {
      _selectedCycleIdOverride = null;
    }
    _lastReadNotificationsByTenant.remove(tenantId);
    if (preferences is SharedPreferencesService) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove('dairy_notif_last_read_$tenantId');
      } catch (_) {}
    }
    notifyListeners();
  }

  /// Clears all business data for the active dairy tenant (Super Admin only).
  Future<void> clearAllActiveTenantData() =>
      clearAllTenantData(_activeTenantId);

  Future<void> _ensureNotifReadLoaded(String tenantId) async {
    if (tenantId.isEmpty || _loadedNotifReadTenants.contains(tenantId)) return;
    _loadedNotifReadTenants.add(tenantId);
    if (preferences is! SharedPreferencesService) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('dairy_notif_last_read_$tenantId');
      if (raw != null && raw.isNotEmpty) {
        final parsed = DateTime.tryParse(raw);
        if (parsed != null) {
          _lastReadNotificationsByTenant[tenantId] = parsed;
        }
      }
    } catch (_) {}
  }

  /// Chronological activity & alert notifications for the active dairy
  /// (feed bags issued, payments received/cut, muster settlements, restocks,
  /// and active low-stock alerts).
  List<AppNotificationItem> get tenantNotifications {
    final tenantId = _activeTenantId;
    if (tenantId.isEmpty) return const [];
    final isMr = _language == AppLanguage.marathi;
    final lastRead = _lastReadNotificationsByTenant[tenantId];
    final items = <AppNotificationItem>[];
    final bagsWord = isMr ? 'बॅग' : 'Bags';
    final farmersById = {
      for (final f in _snapshot.farmers.where((f) => f.tenantId == tenantId))
        f.id: f,
    };
    final feedsById = {
      for (final f in _snapshot.feedItems.where((f) => f.tenantId == tenantId))
        f.id: f,
    };

    String farmerLabel(String farmerId) {
      final f = farmersById[farmerId];
      if (f == null) return isMr ? 'सभासद' : 'Member';
      final name = isMr ? f.marathiName : f.name;
      return '$name (${f.cattleGroupCode})';
    }

    bool isItemUnread(DateTime ts) =>
        lastRead == null ? true : ts.isAfter(lastRead);

    // 1. Active low-stock alerts (always shown on top)
    for (final feed in tenantFeeds.where((f) => f.isLowStock)) {
      final feedName = isMr ? feed.nameMr : feed.nameEn;
      items.add(
        AppNotificationItem(
          id: 'low_${feed.id}',
          type: AppNotificationType.lowStock,
          title: isMr ? 'कमी साठा: $feedName' : 'Low Stock: $feedName',
          subtitle: isMr
              ? 'शिल्लक ${AppFormatters.formatQty(feed.stockQty)} • अलर्ट ${AppFormatters.formatQty(feed.lowStockThreshold)}'
              : 'Remaining ${AppFormatters.formatQty(feed.stockQty)} • Alert at ${AppFormatters.formatQty(feed.lowStockThreshold)}',
          timestamp: feed.updatedAt,
          badgeText: isMr ? 'कमी साठा' : 'Low Stock',
          isUnread: isItemUnread(feed.updatedAt),
        ),
      );
    }

    // 2. Feed bags issued
    for (final issue
        in _snapshot.feedIssues.where((i) => i.tenantId == tenantId)) {
      final feedName = isMr ? issue.feedNameMr : issue.feedNameEn;
      final who = farmerLabel(issue.farmerId);
      final qtyStr = AppFormatters.formatQty(issue.quantity);
      final statusTag = issue.isFullySettled
          ? (isMr ? 'सेटल' : 'Settled')
          : (issue.isPartiallySettled
              ? (isMr ? 'अंशतः' : 'Partial')
              : (issue.deferToNextMuster
                  ? (isMr ? 'पुढचे मस्टर' : 'Next Muster')
                  : (isMr ? 'बाकी' : 'Pending')));
      items.add(
        AppNotificationItem(
          id: 'iss_${issue.id}',
          type: AppNotificationType.feedIssued,
          title: isMr
              ? '$who यांना खाद्य बॅग दिली'
              : 'Feed issued to $who',
          subtitle: '$qtyStr $bagsWord • $feedName'
              '${issue.notes.trim().isNotEmpty ? ' • ${issue.notes.trim()}' : ''}',
          timestamp: issue.issuedDate,
          amountText: AppFormatters.formatInr(issue.totalCost),
          badgeText: statusTag,
          isUnread: isItemUnread(issue.issuedDate),
        ),
      );
    }

    // 3. Payments received / cut
    for (final p in _snapshot.payments.where((p) => p.tenantId == tenantId)) {
      final who = farmerLabel(p.farmerId);
      final modeLabel = strings.paymentModeLabelOf(p.mode);
      final isCut = p.mode == PaymentMode.adjustment;
      items.add(
        AppNotificationItem(
          id: 'pay_${p.id}',
          type: AppNotificationType.payment,
          title: isCut
              ? (isMr ? '$who यांचे पेमेंट कट केले' : 'Payment cut — $who')
              : (isMr ? '$who यांची जमा नोंदवली' : 'Payment received — $who'),
          subtitle: '$modeLabel'
              '${p.note.trim().isNotEmpty ? ' • ${p.note.trim()}' : ''}',
          timestamp: p.paymentDate,
          amountText: AppFormatters.formatInr(p.amount),
          badgeText: modeLabel,
          isUnread: isItemUnread(p.paymentDate),
        ),
      );
    }

    // 4. Muster settlements
    for (final rec
        in _snapshot.settlementRecords.where((s) => s.tenantId == tenantId)) {
      items.add(
        AppNotificationItem(
          id: 'settle_${rec.id}',
          type: AppNotificationType.settlement,
          title: isMr
              ? 'मस्टर सेटलमेंट • ${rec.periodLabel}'
              : 'Muster settled • ${rec.periodLabel}',
          subtitle: isMr
              ? 'कपात: ${AppFormatters.formatQty(rec.totalCutBags)} $bagsWord (${AppFormatters.formatInr(rec.totalCutAmount)}) • बाकी: ${AppFormatters.formatQty(rec.totalPendingBags)} $bagsWord'
              : 'Cut: ${AppFormatters.formatQty(rec.totalCutBags)} $bagsWord (${AppFormatters.formatInr(rec.totalCutAmount)}) • Pending: ${AppFormatters.formatQty(rec.totalPendingBags)} $bagsWord',
          timestamp: rec.settledAt,
          amountText: AppFormatters.formatInr(rec.totalCutAmount),
          badgeText: isMr ? 'अहवाल पहा' : 'View Report',
          isUnread: isItemUnread(rec.settledAt),
          settlementRecord: rec,
        ),
      );
    }

    // 5. Stock restocks (skip initial "Opening stock" entries so new catalog
    //    items do not spam the notification bell; they remain visible in each
    //    feed's Stock History dialog).
    for (final r
        in _snapshot.restockEntries.where((r) => r.tenantId == tenantId)) {
      if (r.note.trim().toLowerCase() == 'opening stock') continue;
      final feed = feedsById[r.feedItemId];
      final feedName = feed == null
          ? (isMr ? 'पशुखाद्य' : 'Feed')
          : (isMr ? feed.nameMr : feed.nameEn);
      final qtyStr = AppFormatters.formatQty(r.quantityAdded);
      final rateNote = r.unitPrice > 0
          ? ' @ ${AppFormatters.formatInr(r.unitPrice)}'
          : '';
      items.add(
        AppNotificationItem(
          id: 'restock_${r.id}',
          type: AppNotificationType.restock,
          title: isMr ? 'साठा जोडला: $feedName' : 'Stock added: $feedName',
          subtitle: '+$qtyStr $bagsWord$rateNote'
              '${r.note.trim().isNotEmpty ? ' • ${r.note.trim()}' : ''}',
          timestamp: r.restockDate,
          badgeText: isMr ? 'रीस्टॉक' : 'Restock',
          isUnread: isItemUnread(r.restockDate),
        ),
      );
    }

    items.sort((a, b) {
      if (a.type == AppNotificationType.lowStock &&
          b.type != AppNotificationType.lowStock) {
        return -1;
      }
      if (b.type == AppNotificationType.lowStock &&
          a.type != AppNotificationType.lowStock) {
        return 1;
      }
      return b.timestamp.compareTo(a.timestamp);
    });
    return items;
  }

  int get unreadNotificationCount =>
      tenantNotifications.where((n) => n.isUnread).length;

  /// Complete chronological activity log for the active dairy, including
  /// Opening stock entries, restocks (with rate, total & note), feed issues,
  /// payments, muster settlements, and backup timestamps.
  List<AppNotificationItem> get tenantActivityLogs {
    final tenantId = _activeTenantId;
    if (tenantId.isEmpty) return const [];
    final isMr = _language == AppLanguage.marathi;
    final bagsWord = isMr ? 'बॅग' : 'Bags';
    final feedsById = {for (final f in tenantFeeds) f.id: f};

    // Start from regular activity notifications (excluding pinned active low-stock duplicates).
    final logs = tenantNotifications
        .where((n) => n.type != AppNotificationType.lowStock)
        .toList();

    // Add initial Opening stock logs (kept out of unread bell notifications).
    for (final r
        in _snapshot.restockEntries.where((r) => r.tenantId == tenantId)) {
      final isOpening = r.note.trim().toLowerCase() == 'opening stock';
      if (!isOpening) continue;
      final feed = feedsById[r.feedItemId];
      final feedName = feed == null
          ? (isMr ? 'पशुखाद्य' : 'Feed')
          : (isMr ? feed.nameMr : feed.nameEn);
      final qtyStr = AppFormatters.formatQty(r.quantityAdded);
      final rate = r.unitPrice > 0 ? r.unitPrice : (feed?.unitPrice ?? 0);
      final totalStr =
          rate > 0 ? AppFormatters.formatInr(r.quantityAdded * rate) : '';
      logs.add(
        AppNotificationItem(
          id: 'open_${r.id}',
          type: AppNotificationType.restock,
          title: isMr ? 'सुरुवातीचा साठा: $feedName' : 'Opening stock: $feedName',
          subtitle:
              '+$qtyStr $bagsWord${rate > 0 ? ' @ ${AppFormatters.formatInr(rate)}' : ''}',
          timestamp: r.restockDate,
          amountText: totalStr,
          badgeText: isMr ? 'सुरुवात' : 'Opening',
          isUnread: false,
        ),
      );
    }

    // Add latest local / Google Drive backup timestamps if recorded.
    final lastLocal = _backupMetadata.lastLocalBackupAt;
    if (lastLocal != null) {
      logs.add(
        AppNotificationItem(
          id: 'bk_local_${lastLocal.millisecondsSinceEpoch}',
          type: AppNotificationType.settlement,
          title: isMr ? 'लोकल बॅकअप तयार केला' : 'Local backup created',
          subtitle: isMr ? 'डेटा JSON बॅकअप सेव्ह झाला' : 'UTF-8 JSON backup saved',
          timestamp: lastLocal,
          badgeText: isMr ? 'बॅकअप' : 'Backup',
          isUnread: false,
        ),
      );
    }
    final lastDrive = _backupMetadata.lastDriveBackupAt;
    if (lastDrive != null) {
      logs.add(
        AppNotificationItem(
          id: 'bk_drive_${lastDrive.millisecondsSinceEpoch}',
          type: AppNotificationType.settlement,
          title: isMr ? 'Google Drive बॅकअप पूर्ण' : 'Google Drive backup saved',
          subtitle: (_backupMetadata.connectedEmail ?? '').isNotEmpty
              ? _backupMetadata.connectedEmail!
              : (isMr ? 'DairyBook Backups फोल्डर' : 'DairyBook Backups folder'),
          timestamp: lastDrive,
          badgeText: isMr ? 'ड्राइव्ह' : 'Drive',
          isUnread: false,
        ),
      );
    }

    logs.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return logs;
  }

  Future<void> markAllNotificationsRead() async {
    final tenantId = _activeTenantId;
    if (tenantId.isEmpty) return;
    final items = tenantNotifications;
    var marker = _clockProvider();
    for (final item in items) {
      if (item.timestamp.isAfter(marker)) {
        marker = item.timestamp;
      }
    }
    _lastReadNotificationsByTenant[tenantId] = marker;
    _loadedNotifReadTenants.add(tenantId);
    if (preferences is SharedPreferencesService) {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(
          'dairy_notif_last_read_$tenantId',
          marker.toIso8601String(),
        );
      } catch (_) {}
    }
    notifyListeners();
  }

  Future<void> logout() async {
    await _authService.signOut();
    _selectedCycleIdOverride = null;
    _adminName = '';
    _isAppLocked = false;
    _session = _session.copyWith(
      isAuthenticated: false,
      clearUserEmail: true,
    );
    _syncRepositoryTenantScope();
    notifyListeners();
    await preferences.saveSession(_session);
  }

  Future<void> switchToSuperAdmin() async {
    _session = _session.copyWith(
      isAuthenticated: true,
      role: UserRole.superAdmin,
      loginRole: UserRole.superAdmin,
      clearManager: true,
    );
    _syncRepositoryTenantScope();
    notifyListeners();
    await preferences.saveSession(_session);
  }

  Future<void> switchToManagerTenant(
    String tenantId, {
    String? managerId,
  }) async {
    _selectedCycleIdOverride = null;
    final resolvedManager = managerId ??
        _snapshot.managers
            .where((m) => !m.isDeleted && m.tenantId == tenantId && m.isActive)
            .map((m) => m.id)
            .firstOrNull;
    _session = _session.copyWith(
      isAuthenticated: true,
      role: UserRole.manager,
      activeTenantId: tenantId,
      activeManagerId: resolvedManager,
    );
    _syncRepositoryTenantScope();
    notifyListeners();
    await preferences.saveSession(_session);
  }

  void selectMusterCycle(String cycleId) {
    _selectedCycleIdOverride = cycleId;
    notifyListeners();
  }

  /// Returns the selected cycle if it exists in recorded storage; otherwise
  /// falls back to the tenant's active (or latest) recorded cycle so writes
  /// never fail on virtual/historical report cycles (`hist_*`).
  ({MusterCycle? cycle, bool fellBack}) get _writableCycleInfo {
    final recorded = tenantCycles;
    if (recorded.isEmpty) return (cycle: null, fellBack: false);
    final selected = selectedCycle;
    if (selected != null && recorded.any((c) => c.id == selected.id)) {
      return (cycle: selected, fellBack: false);
    }
    final active = recorded.where((c) => c.status == MusterStatus.active);
    return (
      cycle: active.isNotEmpty ? active.first : recorded.first,
      fellBack: true,
    );
  }

  ({String? error, FeedIssueEntry? entry}) issueFeedWithReceipt({
    required String farmerId,
    required String feedItemId,
    required double quantity,
    String notes = '',
    bool deferToNextMuster = false,
  }) {
    final writable = _writableCycleInfo;
    final cycle = writable.cycle;
    if (cycle == null || _activeTenantId.isEmpty) {
      return (error: strings.invalidInputError, entry: null);
    }
    try {
      final entry = repository.issueFeed(
        tenantId: _activeTenantId,
        musterCycleId: cycle.id,
        farmerId: farmerId,
        feedItemId: feedItemId,
        quantity: quantity,
        issuedDate: _clockProvider(),
        notes: notes,
        deferToNextMuster: deferToNextMuster,
      );
      if (writable.fellBack) {
        _selectedCycleIdOverride = null;
      }
      notifyListeners();
      return (error: null, entry: entry);
    } on StateError {
      return (error: strings.stockInsufficientError, entry: null);
    } on ArgumentError {
      return (error: strings.invalidInputError, entry: null);
    }
  }

  String? issueFeed({
    required String farmerId,
    required String feedItemId,
    required double quantity,
    String notes = '',
    bool deferToNextMuster = false,
  }) {
    return issueFeedWithReceipt(
      farmerId: farmerId,
      feedItemId: feedItemId,
      quantity: quantity,
      notes: notes,
      deferToNextMuster: deferToNextMuster,
    ).error;
  }

  void toggleFeedIssueDeferToNextMuster(String issueId) {
    if (_activeTenantId.isEmpty) return;
    repository.toggleFeedIssueDeferToNextMuster(
      tenantId: _activeTenantId,
      issueId: issueId,
    );
    notifyListeners();
  }

  void markFeedIssueMessageSent({
    required String issueId,
    bool? whatsappSent,
    bool? smsSent,
  }) {
    if (_activeTenantId.isEmpty) return;
    repository.markFeedIssueMessageSent(
      tenantId: _activeTenantId,
      issueId: issueId,
      whatsappSent: whatsappSent,
      smsSent: smsSent,
    );
    notifyListeners();
  }

  FeedIssueEntry? deleteFeedIssue(String issueId) {
    if (_activeTenantId.isEmpty) return null;
    try {
      final deleted = repository.deleteFeedIssue(
        tenantId: _activeTenantId,
        issueId: issueId,
      );
      notifyListeners();
      return deleted;
    } on ArgumentError {
      return null;
    }
  }

  bool restockFeed({
    required String feedItemId,
    required double quantityToAdd,
    double? newUnitPrice,
    String note = '',
  }) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.restockFeed(
        tenantId: _activeTenantId,
        feedItemId: feedItemId,
        quantityToAdd: quantityToAdd,
        newUnitPrice: newUnitPrice,
        note: note,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool updateLowStockThreshold({
    required String feedItemId,
    required double lowStockThreshold,
  }) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.updateLowStockThreshold(
        tenantId: _activeTenantId,
        feedItemId: feedItemId,
        lowStockThreshold: lowStockThreshold,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  List<FeedCategory> get tenantFeedCategories =>
      activeTenant?.effectiveFeedCategories ?? FeedCategory.defaults;

  String categoryDisplayName(FeedCategory category) {
    final legacy = category.legacyType;
    if (legacy != null) {
      final defaultName = FeedCategory.defaults
          .where((d) => d.legacyType == legacy)
          .firstOrNull
          ?.name;
      if (category.name == defaultName) {
        return strings.feedTypeLabel(legacy);
      }
    }
    return category.name;
  }

  String feedCategoryLabelForItem(FeedItem feed) {
    final matched = tenantFeedCategories
        .where((c) => c.id == feed.effectiveCategoryId)
        .firstOrNull;
    if (matched != null) return categoryDisplayName(matched);
    if (feed.categoryName.trim().isNotEmpty) return feed.categoryName.trim();
    return strings.feedTypeLabel(feed.type);
  }

  bool addFeedCategory(String name) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.addFeedCategory(tenantId: _activeTenantId, name: name);
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool updateFeedCategory(String categoryId, String name) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.updateFeedCategory(
        tenantId: _activeTenantId,
        categoryId: categoryId,
        name: name,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void deleteFeedCategory(String categoryId) {
    if (_activeTenantId.isEmpty) return;
    repository.deleteFeedCategory(
      tenantId: _activeTenantId,
      categoryId: categoryId,
    );
    notifyListeners();
  }

  bool addFeedItem({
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
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.addFeedItem(
        tenantId: _activeTenantId,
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
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  FarmerAccount? findMemberByCode(
    String memberCode, {
    String? excludeFarmerId,
  }) {
    final normalized = memberCode.trim().toLowerCase();
    if (normalized.isEmpty) return null;
    for (final f in tenantFarmers) {
      if (excludeFarmerId != null && f.id == excludeFarmerId) continue;
      if (f.cattleGroupCode.trim().toLowerCase() == normalized) {
        return f;
      }
    }
    return null;
  }

  bool addFarmer({
    required String name,
    required String marathiName,
    required String cattleGroupCode,
    required String phone,
  }) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.addFarmer(
        tenantId: _activeTenantId,
        name: name,
        marathiName: marathiName,
        cattleGroupCode: cattleGroupCode,
        phone: phone,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool updateFarmer({
    required String farmerId,
    required String name,
    required String marathiName,
    required String cattleGroupCode,
    required String phone,
  }) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.updateFarmer(
        tenantId: _activeTenantId,
        farmerId: farmerId,
        name: name,
        marathiName: marathiName,
        cattleGroupCode: cattleGroupCode,
        phone: phone,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  MemberDeleteEligibility checkFarmerDeleteEligibility(String farmerId) {
    if (_activeTenantId.isEmpty) {
      return (
        canDelete: false,
        pendingBalance: 0.0,
        unsettledBags: 0.0,
        totalFeed: 0.0,
        totalPaid: 0.0,
      );
    }
    return repository.checkFarmerDeleteEligibility(
      tenantId: _activeTenantId,
      farmerId: farmerId,
    );
  }

  String? deleteFarmer(String farmerId) {
    if (_activeTenantId.isEmpty) return strings.invalidInputError;
    try {
      repository.deleteFarmer(
        tenantId: _activeTenantId,
        farmerId: farmerId,
      );
      notifyListeners();
      return null;
    } on StateError catch (e) {
      return e.message;
    }
  }

  bool recordPayment({
    required String farmerId,
    required double amount,
    required PaymentMode mode,
    String note = '',
  }) {
    final writable = _writableCycleInfo;
    final cycle = writable.cycle;
    if (cycle == null || _activeTenantId.isEmpty) return false;
    try {
      repository.recordPayment(
        tenantId: _activeTenantId,
        musterCycleId: cycle.id,
        farmerId: farmerId,
        amount: amount,
        paymentDate: _clockProvider(),
        mode: mode,
        note: note,
      );
      if (writable.fellBack) {
        _selectedCycleIdOverride = null;
      }
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  ({bool ok, int count, double totalAmount, bool closedCycle})
      recordBulkPayments({
    required List<BulkPaymentItem> entries,
    required PaymentMode mode,
    bool closeCycleAndStartNext = false,
  }) {
    final writable = _writableCycleInfo;
    final cycle = writable.cycle;
    if (cycle == null || _activeTenantId.isEmpty) {
      return (ok: false, count: 0, totalAmount: 0.0, closedCycle: false);
    }
    try {
      final positiveEntries =
          entries.where((e) => e.amount > 0.009).toList();
      final created = positiveEntries.isEmpty
          ? const <PaymentRecord>[]
          : repository.recordBulkPayments(
              tenantId: _activeTenantId,
              musterCycleId: cycle.id,
              entries: positiveEntries,
              paymentDate: _clockProvider(),
              mode: mode,
            );
      var closed = false;
      if (closeCycleAndStartNext) {
        final next = repository.settleAndStartNextMusterCycle(
          tenantId: _activeTenantId,
          currentCycleId: cycle.id,
        );
        _selectedCycleIdOverride = next.id;
        closed = true;
      } else if (writable.fellBack) {
        _selectedCycleIdOverride = null;
      }
      final total = created.fold<double>(0.0, (sum, p) => sum + p.amount);
      notifyListeners();
      return (
        ok: true,
        count: created.length,
        totalAmount: total,
        closedCycle: closed,
      );
    } catch (_) {
      return (ok: false, count: 0, totalAmount: 0.0, closedCycle: false);
    }
  }

  void settleAndStartNextCycle() {
    final cycle = _writableCycleInfo.cycle;
    if (cycle == null || _activeTenantId.isEmpty) return;
    final next = repository.settleAndStartNextMusterCycle(
      tenantId: _activeTenantId,
      currentCycleId: cycle.id,
    );
    _selectedCycleIdOverride = next.id;
    notifyListeners();
  }

  bool get isMilkBillDeductionOnly =>
      activeTenant?.paymentCollectionMode ==
      DairyPaymentCollectionMode.milkBillDeduction;

  List<int> get activeMusterPaymentDays =>
      activeTenant?.effectiveMusterPaymentDays ?? const [20, 5];

  List<PaymentMode> get allowedPaymentModes {
    final mode = activeTenant?.paymentCollectionMode ??
        DairyPaymentCollectionMode.both;
    return switch (mode) {
      DairyPaymentCollectionMode.milkBillDeduction => const [
          PaymentMode.adjustment,
        ],
      DairyPaymentCollectionMode.cashOnly => const [
          PaymentMode.cash,
          PaymentMode.upi,
        ],
      DairyPaymentCollectionMode.both => PaymentMode.values,
    };
  }

  MusterCuttingMode get activeCuttingMode =>
      activeTenant?.cuttingMode ?? MusterCuttingMode.bagWise;

  List<MusterSettlementRecord> get tenantSettlementRecords {
    final list = _snapshot.settlementRecords
        .where((s) => s.tenantId == _activeTenantId)
        .toList()
      ..sort((a, b) => b.settledAt.compareTo(a.settledAt));
    return list;
  }

  MusterSettlementRecord? recordMusterSettlement({
    required String periodLabel,
    required DateTime startDate,
    required DateTime endDate,
    required MusterCuttingMode cuttingMode,
    required PaymentMode paymentMode,
    required List<MusterSettlementMemberLine> memberLines,
  }) {
    final cycle = _writableCycleInfo.cycle;
    if (cycle == null || _activeTenantId.isEmpty) return null;
    try {
      final record = repository.recordMusterSettlement(
        tenantId: _activeTenantId,
        musterCycleId: cycle.id,
        periodLabel: periodLabel,
        startDate: startDate,
        endDate: endDate,
        cuttingMode: cuttingMode,
        paymentMode: paymentMode,
        memberLines: memberLines,
      );
      notifyListeners();
      return record;
    } catch (_) {
      return null;
    }
  }

  bool updateManagerSettings({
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
    SmsSendMode? smsSendMode,
    String? smsWebhookUrl,
    String? smsFestivalMessage,
  }) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.updateTenantSettings(
        tenantId: _activeTenantId,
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
        smsSendMode: smsSendMode,
        smsWebhookUrl: smsWebhookUrl,
        smsFestivalMessage: smsFestivalMessage,
        activeManagerId: activeManager?.id,
      );
      _selectedCycleIdOverride = null;
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Allows Super Admin to turn WhatsApp / SMS Festival Msg ON or OFF and
  /// set per-dairy delay seconds between messages.
  bool updateTenantFestivalAccess({
    required String tenantId,
    bool? whatsappFestivalEnabled,
    int? whatsappFestivalDelaySeconds,
    bool? smsFestivalEnabled,
    int? smsFestivalDelaySeconds,
  }) {
    final tenant = tenants.where((t) => t.id == tenantId).firstOrNull;
    if (tenant == null) return false;
    final owner = tenant.ownerName.isNotEmpty
        ? tenant.ownerName
        : (_snapshot.managers
                .where((m) => !m.isDeleted && m.tenantId == tenantId)
                .firstOrNull
                ?.fullName ??
            tenant.name);
    final phone = tenant.phone.isNotEmpty ? tenant.phone : '9800000000';
    try {
      repository.updateTenantSettings(
        tenantId: tenantId,
        ownerOrManagerName: owner,
        contactNo: phone,
        musterFrequency: tenant.musterFrequency,
        whatsappFestivalEnabled: whatsappFestivalEnabled,
        whatsappFestivalDelaySeconds: whatsappFestivalDelaySeconds,
        smsFestivalEnabled: smsFestivalEnabled,
        smsFestivalDelaySeconds: smsFestivalDelaySeconds,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Persists the separate Marathi festival message immediately for WhatsApp or SMS.
  bool saveFestivalMessage({
    required bool isSms,
    required String message,
  }) {
    final tenant = activeTenant;
    if (tenant == null) return false;
    final owner = tenant.ownerName.isNotEmpty
        ? tenant.ownerName
        : (activeManager?.fullName ?? tenant.name);
    final phone = tenant.phone.isNotEmpty
        ? tenant.phone
        : (activeManager?.phone ?? '9800000000');
    try {
      repository.updateTenantSettings(
        tenantId: tenant.id,
        ownerOrManagerName: owner,
        contactNo: phone,
        musterFrequency: tenant.musterFrequency,
        whatsappFestivalMessage: isSms ? null : message.trim(),
        smsFestivalMessage: isSms ? message.trim() : null,
        activeManagerId: activeManager?.id,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool isManagerEmailInUse(String email, {String? excludeManagerId}) {
    final normalized = email.trim().toLowerCase();
    if (normalized.isEmpty) return false;
    return _snapshot.managers.any(
      (m) =>
          !m.isDeleted &&
          m.id != excludeManagerId &&
          m.email.trim().toLowerCase() == normalized,
    );
  }

  bool createTenant({
    required String name,
    required String marathiName,
    required String location,
    required String phone,
    required String initialManagerName,
    required String initialManagerPhone,
    String initialManagerEmail = '',
    String initialManagerPassword = '',
  }) {
    try {
      repository.createTenant(
        name: name,
        marathiName: marathiName,
        location: location,
        phone: phone,
        initialManagerName: initialManagerName,
        initialManagerPhone: initialManagerPhone,
        initialManagerEmail: initialManagerEmail,
        initialManagerPassword: initialManagerPassword,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool addManager({
    required String tenantId,
    required String fullName,
    required String phone,
    String email = '',
    String password = '',
  }) {
    try {
      repository.addManager(
        tenantId: tenantId,
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  bool updateManager({
    required String managerId,
    required String fullName,
    required String phone,
    required String email,
    required String password,
  }) {
    try {
      repository.updateManager(
        managerId: managerId,
        fullName: fullName,
        phone: phone,
        email: email,
        password: password,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void toggleManagerActive(String managerId) {
    repository.toggleManagerActive(managerId);
    notifyListeners();
  }

  Future<void> deleteManager(String managerId) async {
    repository.deleteManager(managerId);
    if (_session.activeManagerId == managerId) {
      _session = _session.copyWith(clearManager: true);
      await preferences.saveSession(_session);
    }
    notifyListeners();
  }

  String generateUniqueLicenseKey() => repository.generateUniqueLicenseKey();

  bool updateTenantLicense({
    required String tenantId,
    required String licenseKey,
    required DateTime issueDate,
    required DateTime expiryDate,
    required LicenseStatus status,
  }) {
    try {
      repository.updateTenantLicense(
        tenantId: tenantId,
        licenseKey: licenseKey,
        issueDate: issueDate,
        expiryDate: expiryDate,
        status: status,
      );
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> deleteTenant(String tenantId) async {
    repository.deleteTenant(tenantId);
    if (_session.activeTenantId == tenantId) {
      _selectedCycleIdOverride = null;
      _session = _session.copyWith(
        activeTenantId: tenants.isNotEmpty ? tenants.first.id : '',
        clearManager: true,
      );
      _syncRepositoryTenantScope();
      await preferences.saveSession(_session);
    }
    notifyListeners();
  }

  Future<bool> loadMoreFeedIssues({int limit = 50}) async {
    if (_activeTenantId.isEmpty) return false;
    final loaded =
        await repository.loadMoreFeedIssues(_activeTenantId, limit: limit);
    if (loaded) notifyListeners();
    return loaded;
  }

  Future<bool> loadMorePayments({int limit = 50}) async {
    if (_activeTenantId.isEmpty) return false;
    final loaded =
        await repository.loadMorePayments(_activeTenantId, limit: limit);
    if (loaded) notifyListeners();
    return loaded;
  }

  Future<bool> loadMoreRestockEntries({int limit = 50}) async {
    if (_activeTenantId.isEmpty) return false;
    final loaded =
        await repository.loadMoreRestockEntries(_activeTenantId, limit: limit);
    if (loaded) notifyListeners();
    return loaded;
  }

  Future<bool> loadMoreMusterCycles({int limit = 24}) async {
    if (_activeTenantId.isEmpty) return false;
    final loaded =
        await repository.loadMoreMusterCycles(_activeTenantId, limit: limit);
    if (loaded) notifyListeners();
    return loaded;
  }

  void simulateLicenseExpiry(String tenantId, {required bool expired}) {
    repository.setLicenseExpiredSimulation(tenantId, expired: expired);
    notifyListeners();
  }

  LicenseActivationResult activateLicense(String tenantId, String licenseKey) {
    final result = repository.activateLicense(tenantId, licenseKey);
    if (result is LicenseActivationSuccess) {
      notifyListeners();
    }
    return result;
  }

  void updateBackupSettings({
    required BackupFrequency backupFrequency,
    required String backupEmail,
    DateTime? lastBackupAt,
  }) {
    if (_activeTenantId.isEmpty) return;
    repository.updateBackupSettings(
      tenantId: _activeTenantId,
      backupFrequency: backupFrequency,
      backupEmail: backupEmail,
      lastBackupAt: lastBackupAt,
    );
    notifyListeners();
  }

  String exportActiveTenantBackupJson() {
    if (_activeTenantId.isEmpty) return '{}';
    final map = repository.exportTenantBackupData(_activeTenantId);
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  /// Exports non-secret app display preferences for inclusion in backups.
  Map<String, dynamic> exportSafeAppSettings() => {
        'language': _language.name,
        'themeMode': _themeMode.name,
        'themePreset': _themePreset.name,
      };

  Future<BackupMetadata> loadBackupMetadata({bool force = false}) async {
    if (_activeTenantId.isEmpty) {
      _backupMetadata = const BackupMetadata();
      _loadedBackupMetaTenantId = null;
      return _backupMetadata;
    }
    if (!force && _loadedBackupMetaTenantId == _activeTenantId) {
      return _backupMetadata;
    }
    _backupMetadata = await _backupManager.loadMetadata(_activeTenantId);
    _loadedBackupMetaTenantId = _activeTenantId;
    notifyListeners();
    return _backupMetadata;
  }

  void _setBackupMetadata(BackupMetadata meta) {
    _backupMetadata = meta;
    _loadedBackupMetaTenantId = _activeTenantId;
    notifyListeners();
  }

  Future<LocalBackupFileResult> createLocalBackup() async {
    if (_activeTenantId.isEmpty) {
      throw const BackupException(
        BackupErrorCode.localStorageError,
        'No active dairy selected.',
      );
    }
    final res = await _backupManager.createLocalBackup(
      tenantId: _activeTenantId,
      fullTenantData: repository.exportFullTenantBackupData(_activeTenantId),
      appSettings: exportSafeAppSettings(),
    );
    _setBackupMetadata(res.metadata);
    return res.file;
  }

  Future<({bool shared, LocalBackupFileResult file})> shareLocalBackup() async {
    if (_activeTenantId.isEmpty) {
      throw const BackupException(
        BackupErrorCode.localStorageError,
        'No active dairy selected.',
      );
    }
    final res = await _backupManager.shareLocalBackup(
      tenantId: _activeTenantId,
      fullTenantData: repository.exportFullTenantBackupData(_activeTenantId),
      appSettings: exportSafeAppSettings(),
    );
    _setBackupMetadata(res.metadata);
    return (shared: res.shared, file: res.file);
  }

  Future<PickedBackupFile?> pickLocalBackupFile() =>
      _backupManager.pickLocalBackupFile();

  Future<GoogleDriveAuthAccount> connectGoogleDrive() async {
    final res = await _backupManager.connectGoogleDrive(_activeTenantId);
    _setBackupMetadata(res.metadata);
    return res.account;
  }

  Future<({GoogleDriveAuthAccount account, bool accountChanged})>
      switchGoogleDriveAccount() async {
    final res = await _backupManager.switchGoogleAccount(_activeTenantId);
    _setBackupMetadata(res.metadata);
    return (account: res.account, accountChanged: res.accountChanged);
  }

  Future<void> disconnectGoogleDrive() async {
    final meta = await _backupManager.disconnectGoogleDrive(_activeTenantId);
    _setBackupMetadata(meta);
  }

  Future<String?> testGoogleDriveConnection() async {
    try {
      final res = await _backupManager.testDriveConnection(_activeTenantId);
      _setBackupMetadata(res.metadata);
      return res.email;
    } catch (_) {
      final meta = await _backupManager.loadMetadata(_activeTenantId);
      _setBackupMetadata(meta);
      rethrow;
    }
  }

  Future<void> setAutoBackupEnabled(bool enabled) async {
    final meta =
        await _backupManager.setAutoBackupEnabled(_activeTenantId, enabled);
    _setBackupMetadata(meta);
  }

  Future<({DriveBackupFile file, bool updatedExisting})> backupNowToDrive({
    bool isAuto = false,
  }) async {
    if (_activeTenantId.isEmpty) {
      throw const BackupException(
        BackupErrorCode.notConnected,
        'No active dairy selected.',
      );
    }
    try {
      final res = await _backupManager.uploadBackupToDrive(
        tenantId: _activeTenantId,
        fullTenantData: repository.exportFullTenantBackupData(_activeTenantId),
        appSettings: exportSafeAppSettings(),
        isAuto: isAuto,
      );
      _setBackupMetadata(res.metadata);
      return (file: res.file, updatedExisting: res.updatedExisting);
    } catch (_) {
      final meta = await _backupManager.loadMetadata(_activeTenantId);
      _setBackupMetadata(meta);
      rethrow;
    }
  }

  /// Safe post-UI hook for automatic 2-day backup. Never throws or crashes.
  Future<void> runAutoBackupIfDue() async {
    if (!_session.isAuthenticated || _activeTenantId.isEmpty) return;
    try {
      final meta = await _backupManager.runAutoBackupIfDue(
        tenantId: _activeTenantId,
        exportFullTenantData: () =>
            repository.exportFullTenantBackupData(_activeTenantId),
        exportAppSettings: exportSafeAppSettings,
      );
      if (meta != null) {
        _setBackupMetadata(meta);
      }
    } catch (_) {
      // Never crash or close the app on background backup errors.
    }
  }

  Future<List<DriveBackupFile>> listDriveBackups() =>
      _backupManager.listDriveBackups(_activeTenantId);

  Future<DecodedBackupPackage> restoreBackupFromBytes({
    required Uint8List bytes,
    required String filename,
    required BackupSource source,
  }) async {
    if (_activeTenantId.isEmpty) {
      throw const BackupException(
        BackupErrorCode.restoreFailure,
        'No active dairy selected.',
      );
    }
    final res = await _backupManager.restoreFromBytes(
      tenantId: _activeTenantId,
      backupBytes: bytes,
      filename: filename,
      source: source,
      exportCurrentTenantData: () =>
          repository.exportFullTenantBackupData(_activeTenantId),
      exportCurrentAppSettings: exportSafeAppSettings,
      applyRestore: (pkg) => repository.restoreTenantBackupData(
        tenantId: _activeTenantId,
        backupMap: pkg.rawAppData,
      ),
      rollbackRestore: (safetyData) {
        repository.restoreTenantBackupData(
          tenantId: _activeTenantId,
          backupMap: safetyData,
        );
      },
    );

    // Apply safe display preferences if present in backup.
    final langRaw = res.package.settings['language']?.toString();
    if (langRaw == AppLanguage.marathi.name) {
      _language = AppLanguage.marathi;
      await preferences.saveLanguage(_language);
    } else if (langRaw == AppLanguage.english.name) {
      _language = AppLanguage.english;
      await preferences.saveLanguage(_language);
    }
    final modeRaw = res.package.settings['themeMode']?.toString();
    if (modeRaw == ThemeMode.dark.name) {
      _themeMode = ThemeMode.dark;
      await preferences.saveThemeMode(_themeMode);
    } else if (modeRaw == ThemeMode.light.name) {
      _themeMode = ThemeMode.light;
      await preferences.saveThemeMode(_themeMode);
    }
    final presetRaw = res.package.settings['themePreset']?.toString();
    if (presetRaw != null) {
      for (final p in AppThemePreset.values) {
        if (p.name == presetRaw) {
          _themePreset = p;
          await preferences.saveThemePreset(_themePreset);
          break;
        }
      }
    }

    _selectedCycleIdOverride = null;
    _setBackupMetadata(res.metadata);
    return res.package;
  }

  Future<DecodedBackupPackage> restoreBackupFromDrive(
    DriveBackupFile driveFile,
  ) async {
    final bytes = await _backupManager.downloadDriveBackupBytes(
      tenantId: _activeTenantId,
      fileId: driveFile.id,
    );
    return restoreBackupFromBytes(
      bytes: bytes,
      filename: driveFile.name,
      source: BackupSource.drive,
    );
  }

  bool restoreActiveTenantBackupJson(String rawJson) {
    if (_activeTenantId.isEmpty) return false;
    try {
      final decoded = jsonDecode(rawJson);
      if (decoded is! Map) return false;
      final ok = repository.restoreTenantBackupData(
        tenantId: _activeTenantId,
        backupMap: Map<String, dynamic>.from(decoded),
      );
      if (ok) {
        _selectedCycleIdOverride = null;
        notifyListeners();
      }
      return ok;
    } catch (_) {
      return false;
    }
  }
}

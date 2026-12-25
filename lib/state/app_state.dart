import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';
import '../repositories/dairy_repository.dart';
import '../services/auth_service.dart';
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
    DateTime Function()? clockProvider,
  })  : _authService = authService ?? InMemoryAuthService(),
        _clockProvider = clockProvider ?? DateTime.now;

  final DairyRepository repository;
  final PreferencesService preferences;
  final AuthService _authService;
  final DateTime Function() _clockProvider;

  ThemeMode _themeMode = ThemeMode.light;
  AppLanguage _language = AppLanguage.english;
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
  AppLanguage get language => _language;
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
    final list = _snapshot.farmers
        .where((f) => !f.isDeleted && f.tenantId == _activeTenantId)
        .toList();
    _cachedTenantFarmers = list;
    _cachedFarmersById = {for (final f in list) f.id: f};
    _farmersVersion = _cacheVersion;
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
      activeFarmerCount: summaries.length,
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
  }) {
    if (_periodReportsVersion != _cacheVersion) {
      _cachedPeriodReports.clear();
      _periodReportsVersion = _cacheVersion;
    }
    final cacheKey =
        '${periodType.name}|${cycleId ?? ''}|${month?.year ?? ''}-${month?.month ?? ''}|${year ?? ''}';
    final cached = _cachedPeriodReports[cacheKey];
    if (cached != null) return cached;

    final computed = _computePeriodReport(
      periodType: periodType,
      cycleId: cycleId,
      month: month,
      year: year,
    );
    _cachedPeriodReports[cacheKey] = computed;
    return computed;
  }

  PeriodReportData _computePeriodReport({
    required ReportPeriodType periodType,
    String? cycleId,
    DateTime? month,
    int? year,
  }) {
    final orderedCycles = List<MusterCycle>.from(tenantCycles)
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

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
        );
        final rows = tenantFarmers.map((farmer) {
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
          return MemberReportRow(
            farmer: farmer,
            openingBalance: 0,
            feedAmount: feedAmt,
            paymentsAmount: paidAmt,
            pendingBalance: math.max(0.0, feedAmt - paidAmt),
            issueEntries: issues,
            paymentRecords: payments,
          );
        }).toList();
        return PeriodReportData(
          periodType: ReportPeriodType.muster,
          periodLabel: AppFormatters.formatMusterRange(targetCycle, _language),
          totalOpeningBalance: 0,
          totalFeedAmount: rows.fold(0.0, (s, r) => s + r.feedAmount),
          totalPaymentsAmount: rows.fold(0.0, (s, r) => s + r.paymentsAmount),
          totalPendingBalance: rows.fold(0.0, (s, r) => s + r.pendingBalance),
          memberRows: rows,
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
      );
    }

    final List<MusterCycle> matchingCycles;
    final String periodLabel;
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
      dateMatches = (d) => d.year == targetYear;
    }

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

    final cycleIds = matchingCycles.map((c) => c.id).toSet();
    final rows = tenantFarmers.map((farmer) {
      final issues = _snapshot.feedIssues
          .where(
            (i) =>
                i.tenantId == _activeTenantId &&
                i.farmerId == farmer.id &&
                (cycleIds.contains(i.musterCycleId) ||
                    dateMatches(i.issuedDate)),
          )
          .toList()
        ..sort((a, b) => b.issuedDate.compareTo(a.issuedDate));
      final payments = _snapshot.payments
          .where(
            (p) =>
                p.tenantId == _activeTenantId &&
                p.farmerId == farmer.id &&
                (cycleIds.contains(p.musterCycleId) ||
                    dateMatches(p.paymentDate)),
          )
          .toList()
        ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

      final opening = openingMap[farmer.id] ?? 0.0;
      final feedAmt = issues.fold<double>(0.0, (sum, i) => sum + i.totalCost);
      final paidAmt = payments.fold<double>(0.0, (sum, p) => sum + p.amount);

      return MemberReportRow(
        farmer: farmer,
        openingBalance: math.max(0.0, opening),
        feedAmount: feedAmt,
        paymentsAmount: paidAmt,
        pendingBalance: math.max(0.0, opening + feedAmt - paidAmt),
        issueEntries: issues,
        paymentRecords: payments,
      );
    }).toList();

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
    _language = await preferences.loadLanguage();
    _adminName = await preferences.loadAdminName();
    final loadedSession = await preferences.loadSession();
    final validTenant = loadedSession.activeTenantId.isNotEmpty &&
        tenants.any((t) => t.id == loadedSession.activeTenantId);
    final validManager = loadedSession.loginRole != UserRole.manager ||
        (loadedSession.activeManagerId != null &&
            _snapshot.managers.any(
              (m) => !m.isDeleted && m.id == loadedSession.activeManagerId,
            ));
    if (!validTenant || !validManager) {
      _session = loadedSession.copyWith(
        isAuthenticated: loadedSession.loginRole == UserRole.superAdmin &&
            loadedSession.isAuthenticated,
        activeTenantId: tenants.isNotEmpty ? tenants.first.id : '',
        clearManager: true,
      );
    } else {
      _session = loadedSession;
    }
    _syncRepositoryTenantScope();
    _initialized = true;
    notifyListeners();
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
    }

    _selectedCycleIdOverride = null;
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

  Future<void> logout() async {
    await _authService.signOut();
    _selectedCycleIdOverride = null;
    _adminName = '';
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

  String? issueFeed({
    required String farmerId,
    required String feedItemId,
    required double quantity,
    String notes = '',
    bool deferToNextMuster = false,
  }) {
    final cycle = selectedCycle;
    if (cycle == null || _activeTenantId.isEmpty) {
      return strings.invalidInputError;
    }
    try {
      repository.issueFeed(
        tenantId: _activeTenantId,
        musterCycleId: cycle.id,
        farmerId: farmerId,
        feedItemId: feedItemId,
        quantity: quantity,
        issuedDate: _clockProvider(),
        notes: notes,
        deferToNextMuster: deferToNextMuster,
      );
      notifyListeners();
      return null;
    } on StateError {
      return strings.stockInsufficientError;
    } on ArgumentError {
      return strings.invalidInputError;
    }
  }

  void toggleFeedIssueDeferToNextMuster(String issueId) {
    if (_activeTenantId.isEmpty) return;
    repository.toggleFeedIssueDeferToNextMuster(
      tenantId: _activeTenantId,
      issueId: issueId,
    );
    notifyListeners();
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

  void deleteFarmer(String farmerId) {
    if (_activeTenantId.isEmpty) return;
    repository.deleteFarmer(
      tenantId: _activeTenantId,
      farmerId: farmerId,
    );
    notifyListeners();
  }

  bool recordPayment({
    required String farmerId,
    required double amount,
    required PaymentMode mode,
    String note = '',
  }) {
    final cycle = selectedCycle;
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
      notifyListeners();
      return true;
    } catch (_) {
      return false;
    }
  }

  void settleAndStartNextCycle() {
    final cycle = selectedCycle;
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

  bool updateManagerSettings({
    String? dairyNameEn,
    String? dairyNameMr,
    String? location,
    required String ownerOrManagerName,
    required String contactNo,
    required MusterFrequency musterFrequency,
    DairyPaymentCollectionMode? paymentCollectionMode,
    List<int>? musterPaymentDays,
  }) {
    if (_activeTenantId.isEmpty) return false;
    try {
      repository.updateTenantSettings(
        tenantId: _activeTenantId,
        dairyNameEn: dairyNameEn,
        dairyNameMr: dairyNameMr,
        location: location,
        ownerOrManagerName: ownerOrManagerName,
        contactNo: contactNo,
        musterFrequency: musterFrequency,
        paymentCollectionMode: paymentCollectionMode,
        musterPaymentDays: musterPaymentDays,
        activeManagerId: activeManager?.id,
      );
      _selectedCycleIdOverride = null;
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

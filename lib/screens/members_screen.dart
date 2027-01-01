import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/report_models.dart';
import '../models/tenant_models.dart';
import '../services/native_messaging_service.dart';
import '../services/share_service.dart';
import '../state/app_state.dart';
import '../widgets/action_dialogs.dart';
import '../widgets/animated_ui.dart';
import '../widgets/common_widgets.dart';
import '../widgets/period_picker_dialog.dart';

class MembersScreen extends StatefulWidget {
  const MembersScreen({super.key});

  @override
  State<MembersScreen> createState() => _MembersScreenState();
}

class _MembersScreenState extends State<MembersScreen> {
  final _searchController = TextEditingController();
  Timer? _searchDebounce;
  String _query = '';

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String val) {
    _searchDebounce?.cancel();
    _searchDebounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted) return;
      final trimmed = val.trim();
      if (_query != trimmed) {
        setState(() => _query = trimmed);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;
    final members = appState.tenantFarmers.where((m) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      return m.name.toLowerCase().contains(q) ||
          m.marathiName.toLowerCase().contains(q) ||
          m.cattleGroupCode.toLowerCase().contains(q) ||
          m.phone.toLowerCase().contains(q);
    }).toList();

    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionHeader(
                  title:
                      '${strings.membersTitle} (${appState.tenantFarmers.length})',
                  trailing: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 165),
                    child: AnimatedPressScale(
                      child: FilledButton.icon(
                        onPressed: () => showAddFarmerDialog(context),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                        ),
                        icon: const Icon(Icons.person_add_rounded, size: 17),
                        label: Text(
                          strings.addMemberAction,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: strings.searchMembersHint,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchDebounce?.cancel();
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                            icon: const Icon(Icons.clear_rounded),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    isDense: true,
                  ),
                  onChanged: _onSearchChanged,
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
        if (members.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverToBoxAdapter(
              child: Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Text(
                      strings.noMembersYet,
                      style: TextStyle(color: scheme.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            sliver: SliverList.builder(
              itemCount: members.length,
              itemBuilder: (context, index) {
                final member = members[index];
                final displayName = appState.language == AppLanguage.marathi
                    ? member.marathiName
                    : member.name;
                final summary = appState.activeSummaryForMember(member.id);
                final pending = summary?.netPendingBalance ?? 0.0;
                final feedInCycle = summary?.feedTakenAmount ?? 0.0;
                final isCleared = pending <= 0;

                final card = Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: AnimatedPressScale(
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => _openMemberProfile(context, member.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  CircleAvatar(
                                    radius: 17,
                                    backgroundColor: scheme.primaryContainer,
                                    foregroundColor: scheme.primary,
                                    child: Text(
                                      displayName.isNotEmpty
                                          ? displayName[0].toUpperCase()
                                          : 'M',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          displayName,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .titleSmall
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                        ),
                                        Text(
                                          '${member.cattleGroupCode} • ${member.phone}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelSmall
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  StatusPill(
                                    text: isCleared
                                        ? strings.settledBadge
                                        : AppFormatters.formatInr(pending),
                                    backgroundColor: isCleared
                                        ? scheme.secondaryContainer
                                        : scheme.tertiaryContainer,
                                    foregroundColor: isCleared
                                        ? scheme.onSecondaryContainer
                                        : scheme.onTertiaryContainer,
                                  ),
                                  IconButton(
                                    key: Key('edit_member_${member.id}'),
                                    onPressed: () =>
                                        showEditFarmerDialog(context, member),
                                    tooltip: strings.editMemberAction,
                                    icon: const Icon(
                                      Icons.edit_outlined,
                                      size: 17,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 30,
                                      minHeight: 30,
                                    ),
                                  ),
                                  IconButton(
                                    key: Key('delete_member_${member.id}'),
                                    onPressed: () => _confirmAndDeleteMember(
                                      context,
                                      appState: appState,
                                      member: member,
                                    ),
                                    tooltip: strings.deleteMemberAction,
                                    icon: Icon(
                                      Icons.delete_outline_rounded,
                                      size: 17,
                                      color: scheme.error,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 30,
                                      minHeight: 30,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Divider(
                                height: 1,
                                color: scheme.outlineVariant
                                    .withValues(alpha: 0.7),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    child: SummaryStatItem(
                                      label: strings.feedTakenInCycle,
                                      value:
                                          AppFormatters.formatInr(feedInCycle),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: SummaryStatItem(
                                      label: strings.netPendingCarryForward,
                                      value: AppFormatters.formatInr(pending),
                                      valueColor: isCleared
                                          ? scheme.secondary
                                          : scheme.tertiary,
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        _openMemberProfile(context, member.id),
                                    style: TextButton.styleFrom(
                                      visualDensity: VisualDensity.compact,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                    ),
                                    child: Text(
                                      strings.viewProfileBtn,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
                if (index < 8) {
                  return EntranceFadeSlide(
                    delayMs: index * 35,
                    durationMs: 320,
                    offsetY: 14,
                    child: card,
                  );
                }
                return card;
              },
            ),
          ),
      ],
    );
  }

  void _openMemberProfile(BuildContext context, String farmerId) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MemberProfileScreen(farmerId: farmerId),
      ),
    );
  }
}

class MemberProfileScreen extends StatefulWidget {
  const MemberProfileScreen({super.key, required this.farmerId});

  final String farmerId;

  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> {
  ReportPeriodType _periodType = ReportPeriodType.muster;
  String? _selectedCycleId;
  DateTime? _selectedMonth;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final appState = context.read<AppState>();
      appState.loadMoreFeedIssues();
      appState.loadMorePayments();
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final scheme = Theme.of(context).colorScheme;

    final member = appState.findFarmerById(widget.farmerId);
    if (member == null || member.isDeleted) {
      return Scaffold(
        appBar: AppBar(title: Text(strings.memberProfileTitle)),
        body: Center(child: Text(strings.noMembersYet)),
      );
    }

    final displayName = appState.language == AppLanguage.marathi
        ? member.marathiName
        : member.name;
    final cycles = appState.reportAvailableMusterCycles;
    final months = appState.reportAvailableMonths;
    final effectiveCycleId = (_selectedCycleId != null &&
            cycles.any((c) => c.id == _selectedCycleId))
        ? _selectedCycleId
        : (appState.selectedCycle?.id ?? cycles.firstOrNull?.id);
    final effectiveMonth = (_selectedMonth != null
            ? months
                .where(
                  (m) =>
                      m.year == _selectedMonth!.year &&
                      m.month == _selectedMonth!.month,
                )
                .firstOrNull
            : null) ??
        months.firstOrNull;

    final effectiveStart = _customStartDate ??
        (appState.selectedCycle != null
            ? DateTime(
                appState.selectedCycle!.startDate.year,
                appState.selectedCycle!.startDate.month,
                appState.selectedCycle!.startDate.day,
              )
            : DateTime(appState.currentDate.year, appState.currentDate.month, 1));
    final effectiveEnd = _customEndDate ??
        DateTime(
          appState.currentDate.year,
          appState.currentDate.month,
          appState.currentDate.day,
        );

    final periodReport = appState.buildPeriodReport(
      periodType: _periodType,
      cycleId: effectiveCycleId,
      month: effectiveMonth,
      startDate: effectiveStart,
      endDate: effectiveEnd,
    );
    final memberPeriodRow = periodReport.memberRows
        .where((r) => r.farmer.id == member.id)
        .firstOrNull;

    final activeSummary = appState.activeSummaryForMember(member.id);
    final allIssues = appState.feedIssuesForMember(member.id);
    final allPayments = appState.paymentsForMember(member.id);

    final periodOpening =
        memberPeriodRow?.openingBalance ?? activeSummary?.openingCarryForward ?? 0;
    final periodFeed =
        memberPeriodRow?.feedAmount ?? activeSummary?.feedTakenAmount ?? 0;
    final periodPaid =
        memberPeriodRow?.paymentsAmount ?? activeSummary?.paymentsReceived ?? 0;
    final periodPending =
        memberPeriodRow?.pendingBalance ?? activeSummary?.netPendingBalance ?? 0;
    final periodIssues = memberPeriodRow?.issueEntries ?? allIssues;

    final totalFeedAllTime =
        allIssues.fold<double>(0.0, (sum, e) => sum + e.totalCost);
    final totalPaidAllTime =
        allPayments.fold<double>(0.0, (sum, p) => sum + p.amount);

    // Group feed entries by feedItemId + unit so manager sees total qty & amount per feed
    final groupedFeeds = <String, _AggregatedMemberFeed>{};
    for (final entry in periodIssues) {
      final key = '${entry.feedItemId}_${entry.unit.name}_${entry.unitWeightKg}';
      final existing = groupedFeeds[key];
      final feedTitle = appState.language == AppLanguage.marathi
          ? entry.feedNameMr
          : entry.feedNameEn;
      if (existing == null) {
        groupedFeeds[key] = _AggregatedMemberFeed(
          name: feedTitle,
          unit: entry.unit,
          unitWeightKg: entry.unitWeightKg,
          totalQty: entry.quantity,
          totalCost: entry.totalCost,
        );
      } else {
        groupedFeeds[key] = _AggregatedMemberFeed(
          name: existing.name,
          unit: existing.unit,
          unitWeightKg: existing.unitWeightKg,
          totalQty: existing.totalQty + entry.quantity,
          totalCost: existing.totalCost + entry.totalCost,
        );
      }
    }

    final isCleared = periodPending <= 0;
    final activeCycle = appState.tenantCycles
            .where((c) => c.status == MusterStatus.active)
            .firstOrNull ??
        appState.tenantCycles.firstOrNull;

    Future<void> shareMemberHishob() async {
      final message = ShareService.buildMemberHishobText(
        tenant: appState.activeTenant,
        member: member,
        activeCycle: activeCycle,
        activeSummary: activeSummary,
        allIssues: allIssues,
        allPayments: allPayments,
        language: appState.language,
        strings: strings,
        periodLabel: periodReport.periodLabel,
        openingBalance: periodOpening,
        feedAmount: periodFeed,
        paymentsAmount: periodPaid,
        pendingBalance: periodPending,
        periodIssues: periodIssues,
      );
      final launched = await ShareService.shareOnWhatsApp(
        message: message,
        phoneNumber: member.phone,
      );
      if (!launched && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.whatsappUnavailableToast)),
        );
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(strings.memberProfileTitle),
        actions: [
          IconButton(
            key: const Key('profile_edit_member_btn'),
            onPressed: () => showEditFarmerDialog(context, member),
            tooltip: strings.editMemberAction,
            icon: const Icon(Icons.edit_outlined),
          ),
          IconButton(
            key: const Key('profile_delete_member_btn'),
            onPressed: () => _confirmAndDeleteMember(
              context,
              appState: appState,
              member: member,
              popOnDelete: true,
            ),
            tooltip: strings.deleteMemberAction,
            icon: Icon(Icons.delete_outline_rounded, color: scheme.error),
          ),
          IconButton(
            onPressed: shareMemberHishob,
            tooltip: strings.shareHishobWhatsAppBtn,
            icon: const Icon(Icons.share_rounded),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Member Identity Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: scheme.primaryContainer,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 28,
                  backgroundColor: scheme.surface,
                  foregroundColor: scheme.primary,
                  child: Text(
                    displayName.isNotEmpty
                        ? displayName[0].toUpperCase()
                        : 'M',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: scheme.onPrimaryContainer,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          StatusPill(
                            text: member.cattleGroupCode,
                            backgroundColor: scheme.primary,
                            foregroundColor: scheme.onPrimary,
                          ),
                          Text(
                            '${strings.whatsappNoLabel}: ${member.phone}',
                            style: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.copyWith(
                                  color: scheme.onPrimaryContainer,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Period selector (Muster / Month / Date to Date) for Member Hishob & Text Share
          SegmentedButton<ReportPeriodType>(
            key: const Key('member_period_type_toggle'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment<ReportPeriodType>(
                value: ReportPeriodType.muster,
                label: Text(strings.memberPeriodMuster),
              ),
              ButtonSegment<ReportPeriodType>(
                value: ReportPeriodType.month,
                label: Text(strings.memberPeriodMonth),
              ),
              ButtonSegment<ReportPeriodType>(
                value: ReportPeriodType.customRange,
                label: Text(strings.reportTypeDateRange),
              ),
            ],
            selected: {_periodType},
            onSelectionChanged: (sel) {
              final next = sel.first;
              setState(() {
                _periodType = next;
                if (next == ReportPeriodType.customRange) {
                  _customStartDate ??= effectiveStart;
                  _customEndDate ??= effectiveEnd;
                }
              });
            },
          ),
          const SizedBox(height: 10),
          if (_periodType == ReportPeriodType.muster && cycles.isNotEmpty)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final selection = await showReportPeriodPicker(
                  context: context,
                  cycles: cycles,
                  selectedCycleId: effectiveCycleId,
                  initialStartDate: effectiveStart,
                  initialEndDate: effectiveEnd,
                  today: appState.currentDate,
                  language: appState.language,
                  strings: strings,
                );
                if (selection == null || !mounted) return;
                setState(() {
                  switch (selection) {
                    case MusterCycleSelection(:final cycleId):
                      _periodType = ReportPeriodType.muster;
                      _selectedCycleId = cycleId;
                    case CustomDateRangeSelection(
                        :final startDate,
                        :final endDate
                      ):
                      _periodType = ReportPeriodType.customRange;
                      _customStartDate = startDate;
                      _customEndDate = endDate;
                  }
                });
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: strings.selectMusterCycle,
                  prefixIcon: const Icon(Icons.calendar_month_outlined),
                  suffixIcon: Icon(
                    Icons.keyboard_arrow_down_rounded,
                    color: scheme.onSurfaceVariant,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  () {
                    final cycle = cycles
                        .where((c) => c.id == effectiveCycleId)
                        .firstOrNull;
                    if (cycle == null) return '-';
                    return '${AppFormatters.formatMusterRange(cycle, appState.language)} (${strings.musterStatusLabel(cycle.status)})';
                  }(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
          else if (_periodType == ReportPeriodType.month && months.isNotEmpty)
            SearchableDropdownField<DateTime>(
              value: effectiveMonth,
              labelText: strings.selectMonthLabel,
              prefixIcon: const Icon(Icons.date_range_outlined),
              searchHintText: strings.searchDropdownHint,
              noResultsText: strings.noSearchResultsText,
              items: months.map((m) {
                return SearchableDropdownItem(
                  value: m,
                  label: AppFormatters.formatMonthYear(m, appState.language),
                );
              }).toList(),
              onChanged: (val) => setState(() => _selectedMonth = val),
            )
          else if (_periodType == ReportPeriodType.customRange)
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () async {
                final selection = await showReportPeriodPicker(
                  context: context,
                  cycles: cycles,
                  selectedCycleId: effectiveCycleId,
                  initialStartDate: effectiveStart,
                  initialEndDate: effectiveEnd,
                  today: appState.currentDate,
                  language: appState.language,
                  strings: strings,
                  startOnDateRange: true,
                );
                if (selection == null || !mounted) return;
                setState(() {
                  switch (selection) {
                    case MusterCycleSelection(:final cycleId):
                      _periodType = ReportPeriodType.muster;
                      _selectedCycleId = cycleId;
                    case CustomDateRangeSelection(
                        :final startDate,
                        :final endDate
                      ):
                      _periodType = ReportPeriodType.customRange;
                      _customStartDate = startDate;
                      _customEndDate = endDate;
                  }
                });
              },
              child: InputDecorator(
                decoration: InputDecoration(
                  labelText: strings.customDateRangeTitle,
                  prefixIcon: const Icon(Icons.date_range_rounded),
                  suffixIcon: Icon(
                    Icons.edit_calendar_rounded,
                    color: scheme.primary,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: Text(
                  AppFormatters.formatDateRange(
                    effectiveStart,
                    effectiveEnd,
                    appState.language,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          const SizedBox(height: 12),

          // Selected Period Account Summary
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${strings.currentMusterStatusLabel} (${periodReport.periodLabel})',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: scheme.primary,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.openingCarryForward,
                          value: AppFormatters.formatInr(periodOpening),
                        ),
                      ),
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.feedTakenInCycle,
                          value: AppFormatters.formatInr(periodFeed),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.paymentsReceived,
                          value: AppFormatters.formatInr(periodPaid),
                          valueColor: scheme.primary,
                        ),
                      ),
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.netPendingCarryForward,
                          value: AppFormatters.formatInr(periodPending),
                          valueColor:
                              isCleared ? scheme.primary : scheme.error,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.totalFeedAllTimeLabel,
                          value: AppFormatters.formatInr(totalFeedAllTime),
                        ),
                      ),
                      Expanded(
                        child: SummaryStatItem(
                          label: strings.totalPaidAllTimeLabel,
                          value: AppFormatters.formatInr(totalPaidAllTime),
                          valueColor: scheme.primary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Quick Actions for this Member
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: () => showIssueFeedDialog(
                    context,
                    preselectedFarmerId: member.id,
                  ),
                  icon: const Icon(Icons.add_shopping_cart_rounded, size: 18),
                  label: Text(
                    strings.issueFeedAction,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (!appState.isMilkBillDeductionOnly) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: () => showRecordPaymentDialog(
                      context,
                      preselectedFarmerId: member.id,
                    ),
                    icon: const Icon(Icons.payments_rounded, size: 18),
                    label: Text(
                      strings.recordPaymentAction,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: shareMemberHishob,
              icon: const Icon(Icons.share_rounded, size: 18),
              label: Text(strings.shareHishobWhatsAppBtn),
            ),
          ),
          const SizedBox(height: 16),

          // Item-wise Feed Taken Under Member Name
          SectionHeader(title: strings.feedSummaryByItemTitle),
          const SizedBox(height: 8),
          if (groupedFeeds.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  strings.noFeedIssuesYet,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            )
          else
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  children: groupedFeeds.values.map((agg) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Icon(
                            Icons.inventory_2_outlined,
                            size: 18,
                            color: scheme.primary,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  agg.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Text(
                                  '${strings.qtyShortLabel}: ${AppFormatters.formatQty(agg.totalQty)} (${strings.feedUnitDisplay(agg.unit, agg.unitWeightKg)})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            AppFormatters.formatInr(agg.totalCost),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: scheme.primary,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
          const SizedBox(height: 16),

          // All Feed Issued History
          SectionHeader(title: strings.allFeedEntriesTitle),
          const SizedBox(height: 8),
          if (allIssues.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  strings.noFeedIssuesYet,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            )
          else
            ...allIssues.map((entry) {
              final feedName = appState.language == AppLanguage.marathi
                  ? entry.feedNameMr
                  : entry.feedNameEn;
              final isMr = appState.language == AppLanguage.marathi;
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                feedName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                '${entry.formatRateDetails(strings.feedUnitDisplay(entry.unit, entry.unitWeightKg), AppFormatters.formatQty, AppFormatters.formatInr, qtyLabel: strings.qtyShortLabel)} • ${AppFormatters.formatDate(entry.issuedDate, appState.language)}',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(color: scheme.onSurfaceVariant),
                              ),
                              if (entry.notes.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  entry.notes,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                              if (entry.settledQty > 0.001 ||
                                  entry.anyMessageSent) ...[
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    if (entry.isFullySettled)
                                      StatusPill(
                                        text: isMr ? 'सेटल' : 'Settled',
                                        backgroundColor:
                                            scheme.primaryContainer,
                                        foregroundColor: scheme.primary,
                                      )
                                    else if (entry.isPartiallySettled)
                                      StatusPill(
                                        text: isMr
                                            ? 'अंशतः सेटल (${AppFormatters.formatQty(entry.settledQty)}/${AppFormatters.formatQty(entry.quantity)})'
                                            : 'Partial (${AppFormatters.formatQty(entry.settledQty)}/${AppFormatters.formatQty(entry.quantity)})',
                                        backgroundColor:
                                            scheme.secondaryContainer,
                                        foregroundColor: scheme.secondary,
                                      ),
                                    if (entry.whatsappSent)
                                      StatusPill(
                                        text: isMr ? 'WA मेसेज' : 'WA Sent',
                                        backgroundColor:
                                            scheme.secondaryContainer,
                                        foregroundColor:
                                            scheme.onSecondaryContainer,
                                      ),
                                    if (entry.smsSent)
                                      StatusPill(
                                        text: isMr ? 'SMS मेसेज' : 'SMS Sent',
                                        backgroundColor:
                                            scheme.surfaceContainerHighest,
                                        foregroundColor:
                                            scheme.onSurfaceVariant,
                                      ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 6),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text(
                                AppFormatters.formatInr(entry.totalCost),
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: scheme.primary,
                                ),
                              ),
                            ),
                            IconButton(
                              key: Key('delete_feed_issue_btn_${entry.id}'),
                              tooltip: isMr
                                  ? 'खाद्य नोंद डिलीट करा'
                                  : 'Delete feed entry',
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.all(6),
                              constraints: const BoxConstraints(
                                minWidth: 36,
                                minHeight: 36,
                              ),
                              onPressed: () => _confirmAndDeleteFeedIssue(
                                context,
                                appState: appState,
                                member: member,
                                entry: entry,
                              ),
                              icon: Icon(
                                Icons.delete_outline_rounded,
                                size: 20,
                                color: scheme.error,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          const SizedBox(height: 16),

          // All Payments History
          SectionHeader(title: strings.allPaymentEntriesTitle),
          const SizedBox(height: 8),
          if (allPayments.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  strings.noPaymentsInCycle,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              ),
            )
          else
            ...allPayments.map((payment) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    leading: Icon(
                      Icons.payments_outlined,
                      color: scheme.primary,
                    ),
                    title: Text(
                      strings.paymentModeLabelOf(payment.mode),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${AppFormatters.formatDate(payment.paymentDate, appState.language)}${payment.note.isNotEmpty ? ' • ${payment.note}' : ''}',
                    ),
                    trailing: Text(
                      AppFormatters.formatInr(payment.amount),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: scheme.primary,
                      ),
                    ),
                  ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _AggregatedMemberFeed {
  const _AggregatedMemberFeed({
    required this.name,
    required this.unit,
    required this.unitWeightKg,
    required this.totalQty,
    required this.totalCost,
  });

  final String name;
  final FeedUnit unit;
  final double unitWeightKg;
  final double totalQty;
  final double totalCost;
}

Future<void> _confirmAndDeleteMember(
  BuildContext context, {
  required AppState appState,
  required FarmerAccount member,
  bool popOnDelete = false,
}) async {
  final isMr = appState.language == AppLanguage.marathi;
  final strings = appState.strings;
  final scheme = Theme.of(context).colorScheme;
  final displayName = isMr ? member.marathiName : member.name;
  final titleLine = '$displayName (${member.cattleGroupCode})';

  // Enforce rule: all bags must be paid / settled before deleting a member.
  final eligibility = appState.checkFarmerDeleteEligibility(member.id);
  if (!eligibility.canDelete) {
    final pendingStr = AppFormatters.formatInr(eligibility.pendingBalance);
    final bagsStr = AppFormatters.formatQty(eligibility.unsettledBags);
    await showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          key: const Key('delete_member_blocked_dialog'),
          icon: Icon(Icons.block_rounded, color: scheme.error, size: 30),
          title: Text(
            isMr ? 'सभासद डिलीट करता येणार नाही' : 'Cannot Delete Member',
            textAlign: TextAlign.center,
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titleLine,
                  style: Theme.of(dialogCtx)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isMr
                            ? 'बाकी रक्कम: $pendingStr'
                            : 'Pending Balance: $pendingStr',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: scheme.onErrorContainer,
                        ),
                      ),
                      if (eligibility.unsettledBags > 0.001)
                        Text(
                          isMr
                              ? 'असेटल बॅग: $bagsStr'
                              : 'Unsettled Bags: $bagsStr',
                          style: Theme.of(dialogCtx)
                              .textTheme
                              .labelSmall
                              ?.copyWith(color: scheme.onErrorContainer),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  isMr
                      ? 'या सभासदाच्या सर्व बॅगचे पेमेंट/सेटल पूर्ण झाल्याशिवाय सभासद डिलीट करता येणार नाही. कृपया आधी पेमेंट नोंदवा किंवा मस्टरमध्ये सेटल करा.'
                      : 'All bags for this member must be paid or settled before deletion. Please record payment or settle in Muster first.',
                  style: Theme.of(dialogCtx).textTheme.bodySmall,
                ),
              ],
            ),
          ),
          actions: [
            FilledButton(
              key: const Key('delete_member_blocked_ok_btn'),
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: Text(isMr ? 'ठीक आहे' : 'OK'),
            ),
          ],
        );
      },
    );
    return;
  }

  final step1Confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: scheme.error),
            const SizedBox(width: 8),
            Expanded(child: Text(strings.deleteMemberStep1Title)),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titleLine,
                style: Theme.of(dialogContext)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Text(
                isMr
                    ? 'सर्व बॅग पेड/सेटल आहेत. हा सभासद फक्त अ‍ॅक्टिव्ह यादीतून हटवला जाईल (Soft Delete); त्याच्या जुन्या खाद्य, पेमेंट व रिपोर्ट नोंदी सुरक्षित राहतील.'
                    : 'All bags are paid/settled. This member will be safely archived (soft deleted) from active lists while all past feed, payment, and report records stay preserved.',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key('delete_member_step1_continue'),
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.continueBtn),
          ),
        ],
      );
    },
  );

  if (step1Confirmed != true || !context.mounted) return;

  final step2Confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeleteMemberPasswordDialog(
      appState: appState,
      isMr: isMr,
      titleLine: titleLine,
    ),
  );

  if (step2Confirmed != true || !context.mounted) return;

  final err = appState.deleteFarmer(member.id);
  if (err != null) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: scheme.error,
          content: Text(err),
        ),
      );
    return;
  }
  if (popOnDelete && context.mounted) {
    Navigator.of(context).pop();
  }
  if (context.mounted) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(strings.memberDeletedToast)),
      );
  }
}

class _DeleteMemberPasswordDialog extends StatefulWidget {
  const _DeleteMemberPasswordDialog({
    required this.appState,
    required this.isMr,
    required this.titleLine,
  });

  final AppState appState;
  final bool isMr;
  final String titleLine;

  @override
  State<_DeleteMemberPasswordDialog> createState() =>
      _DeleteMemberPasswordDialogState();
}

class _DeleteMemberPasswordDialogState
    extends State<_DeleteMemberPasswordDialog> {
  final _passwordController = TextEditingController();
  bool _understood = false;
  bool _obscure = true;
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_understood) return;
    final pwd = _passwordController.text;
    if (pwd.isEmpty) {
      setState(() {
        _error = widget.isMr
            ? 'कृपया लॉगिन पासवर्ड टाका.'
            : 'Please enter your login password.';
      });
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    final res = await widget.appState.verifyCurrentLoginPassword(pwd);
    if (!mounted) return;
    if (res.error != null) {
      setState(() {
        _verifying = false;
        _error = res.error == LoginError.invalidCredentials
            ? (widget.isMr
                ? 'चुकीचा पासवर्ड. कृपया बरोबर लॉगिन पासवर्ड टाका.'
                : 'Incorrect password. Please enter your login password.')
            : (widget.isMr
                ? 'पासवर्ड तपासता आला नाही. पुन्हा प्रयत्न करा.'
                : 'Could not verify password. Please try again.');
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isMr = widget.isMr;
    final strings = widget.appState.strings;
    return AlertDialog(
      icon: Icon(Icons.lock_person_rounded, color: scheme.error, size: 26),
      iconPadding: const EdgeInsets.only(top: 14, bottom: 4),
      titlePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      title: Text(
        strings.deleteMemberStep2Title,
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.titleLine,
              style: Theme.of(context)
                  .textTheme
                  .titleSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              isMr
                  ? 'सभासद फक्त अ‍ॅक्टिव्ह यादीतून हटवला जाईल; जुना हिशोब सुरक्षित राहील.'
                  : 'Member will be archived from active lists; past ledger history stays safe.',
              style: Theme.of(context).textTheme.bodySmall,
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              key: const Key('delete_member_step2_checkbox'),
              value: _understood,
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: _verifying
                  ? null
                  : (val) => setState(() => _understood = val ?? false),
              title: Text(
                isMr
                    ? 'मी या सभासदाला अ‍ॅक्टिव्ह यादीतून हटवण्यास सहमत आहे.'
                    : 'I confirm archiving this member from active lists.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('delete_member_password_field'),
              controller: _passwordController,
              obscureText: _obscure,
              enabled: !_verifying,
              decoration: InputDecoration(
                labelText: isMr ? 'लॉगिन पासवर्ड' : 'Login Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                suffixIcon: IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                ),
                isDense: true,
              ),
              onSubmitted: (_) => _verifying ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              Text(
                _error!,
                key: const Key('delete_member_password_error'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.error,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _verifying ? null : () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const Key('delete_member_step2_confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: (!_understood || _verifying) ? null : _submit,
          child: _verifying
              ? SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.onError,
                  ),
                )
              : Text(strings.deletePermanentlyBtn),
        ),
      ],
    );
  }
}

Future<void> _confirmAndDeleteFeedIssue(
  BuildContext context, {
  required AppState appState,
  required FarmerAccount member,
  required FeedIssueEntry entry,
}) async {
  final isMr = appState.language == AppLanguage.marathi;
  final strings = appState.strings;
  final scheme = Theme.of(context).colorScheme;
  final memberName = isMr ? member.marathiName : member.name;
  final feedName = isMr ? entry.feedNameMr : entry.feedNameEn;
  final unitLabel = strings.feedUnitDisplay(entry.unit, entry.unitWeightKg);
  final qtyStr = AppFormatters.formatQty(entry.quantity);
  final rateDetails = entry.formatRateDetails(
    unitLabel,
    AppFormatters.formatQty,
    AppFormatters.formatInr,
    qtyLabel: strings.qtyShortLabel,
  );
  final dateStr = AppFormatters.formatDate(entry.issuedDate, appState.language);
  final amountStr = AppFormatters.formatInr(entry.totalCost);
  final titleLine = '$memberName (${member.cattleGroupCode})';
  final sentChannels = [
    if (entry.whatsappSent) 'WhatsApp',
    if (entry.smsSent) 'SMS',
  ].join(' & ');

  // Step 1: Impact warning dialog.
  final step1Confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return AlertDialog(
        title: Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: scheme.error),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isMr ? 'खाद्य नोंद डिलीट करायची का?' : 'Delete Feed Entry?',
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                titleLine,
                style: Theme.of(dialogContext)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      feedName,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '$rateDetails\n$dateStr',
                      style: Theme.of(dialogContext).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      amountStr,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: scheme.error,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Text(
                isMr
                    ? 'ही नोंद डिलीट केल्यावर +$qtyStr ($unitLabel) साठा परत स्टॉकमध्ये जोडला जाईल आणि होम, मस्टर, रिपोर्ट्स व सभासद बाकी सर्वत्र आपोआप अपडेट होईल.'
                    : 'Deleting this entry will restore +$qtyStr ($unitLabel) back to stock and immediately update Home, Muster, Reports, and member balances everywhere.',
                style: Theme.of(dialogContext).textTheme.bodySmall,
              ),
              if (entry.settledQty > 0.001) ...[
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: scheme.errorContainer.withValues(alpha: 0.65),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isMr
                        ? 'सूचना: या नोंदीतील ${AppFormatters.formatQty(entry.settledQty)} ($unitLabel) आधीच सेटल झाले आहेत. डिलीट केल्यावर आधी घेतलेले पेमेंट लेजरमध्ये कायम राहील.'
                        : 'Note: ${AppFormatters.formatQty(entry.settledQty)} ($unitLabel) of this entry was already settled. Previously recorded payments will remain in the ledger.',
                    style: Theme.of(dialogContext).textTheme.bodySmall?.copyWith(
                          color: scheme.onErrorContainer,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
              ],
              if (entry.anyMessageSent) ...[
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.mark_chat_read_outlined,
                        size: 16, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        isMr
                            ? 'या नोंदीचा मेसेज आधी पाठवला होता, त्यामुळे डिलीट केल्यावर $sentChannels वर रद्द केल्याचा मेसेज पाठवला जाईल.'
                            : 'An issue message was previously sent, so a cancellation message will be sent via $sentChannels after deleting.',
                        style: Theme.of(dialogContext)
                            .textTheme
                            .bodySmall
                            ?.copyWith(color: scheme.primary),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            key: const Key('delete_issue_step1_continue'),
            style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(strings.continueBtn),
          ),
        ],
      );
    },
  );

  if (step1Confirmed != true || !context.mounted) return;

  // Step 2: Confirmation checkbox + login password verification.
  final step2Confirmed = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _DeleteFeedIssuePasswordDialog(
      appState: appState,
      isMr: isMr,
      summaryText: '$titleLine\n$feedName • $qtyStr ($unitLabel) • $amountStr',
    ),
  );

  if (step2Confirmed != true || !context.mounted) return;

  final tenant = appState.activeTenant;
  final language = appState.language;
  final waMode = appState.whatsappSendMode;
  final smsMode = appState.smsSendMode;
  final waWebhook = appState.whatsappWebhookUrl.trim().isNotEmpty
      ? appState.whatsappWebhookUrl.trim()
      : ShareService.defaultWhatsAppScriptUrl;
  final smsWebhook = appState.smsWebhookUrl.trim().isNotEmpty
      ? appState.smsWebhookUrl.trim()
      : ShareService.defaultSmsScriptUrl;
  final messenger = ScaffoldMessenger.of(context);
  final rootCtx = Navigator.of(context).context;

  final deleted = appState.deleteFeedIssue(entry.id);
  if (deleted == null) return;

  final updatedPending =
      appState.activeSummaryForMember(member.id)?.netPendingBalance;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(
          isMr
              ? 'खाद्य नोंद डिलीट केली. साठा व हिशोब सर्वत्र अपडेट झाला.'
              : 'Feed entry deleted. Stock & accounts updated everywhere.',
        ),
      ),
    );

  // Send cancellation notification only if the issue message was previously sent.
  if (!deleted.anyMessageSent) return;

  final waCancelText = ShareService.buildFeedIssueDeletedText(
    tenant: tenant,
    member: member,
    entry: deleted,
    updatedPendingBalance: updatedPending,
    language: language,
    strings: strings,
  );
  final smsCancelText = ShareService.buildFeedIssueDeletedText(
    tenant: tenant,
    member: member,
    entry: deleted,
    updatedPendingBalance: updatedPending,
    language: language,
    strings: strings,
    plainText: true,
  );
  final dairyDisplayName = tenant == null
      ? strings.appTitle
      : (isMr ? tenant.marathiName : tenant.name);
  final memberDisplayName = isMr ? member.marathiName : member.name;

  var waDirectSent = false;
  var smsDirectSent = false;

  if (deleted.whatsappSent && waMode == WhatsAppSendMode.direct) {
    waDirectSent = await NativeMessagingService.sendWhatsAppAuto(
      phoneNumber: ShareService.normalizeWhatsAppPhone(member.phone),
      message: waCancelText,
    );
    if (!waDirectSent && ShareService.isSecureWebhookUrl(waWebhook)) {
      waDirectSent = await ShareService.sendReceiptViaWebhook(
        webhookUrl: waWebhook,
        phoneNumber: member.phone,
        message: waCancelText,
        memberName: memberDisplayName,
        memberId: member.cattleGroupCode,
        dairyName: dairyDisplayName,
        totalAmount: -deleted.totalCost,
        pendingBalance: updatedPending,
        issuedDate: deleted.issuedDate,
      );
    }
  }

  if (deleted.smsSent && smsMode == SmsSendMode.direct) {
    smsDirectSent = await NativeMessagingService.sendSmsDirect(
      phoneNumber: ShareService.normalizeWhatsAppPhone(member.phone),
      message: smsCancelText,
    );
    if (!smsDirectSent && ShareService.isSecureWebhookUrl(smsWebhook)) {
      smsDirectSent = await ShareService.sendSmsReceiptViaWebhook(
        webhookUrl: smsWebhook,
        phoneNumber: member.phone,
        message: smsCancelText,
        memberName: memberDisplayName,
        memberId: member.cattleGroupCode,
        dairyName: dairyDisplayName,
        totalAmount: -deleted.totalCost,
        pendingBalance: updatedPending,
        issuedDate: deleted.issuedDate,
      );
    }
  }

  final waNeedsLaunch = deleted.whatsappSent && !waDirectSent;
  final smsNeedsLaunch = deleted.smsSent && !smsDirectSent;

  if (!waNeedsLaunch && !smsNeedsLaunch) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          content: Text(
            (waDirectSent && smsDirectSent)
                ? (isMr
                    ? 'रद्द केल्याचा WhatsApp व SMS मेसेज पाठवला!'
                    : 'Cancellation WhatsApp & SMS sent!')
                : (waDirectSent
                    ? (isMr
                        ? 'रद्द केल्याचा WhatsApp मेसेज पाठवला!'
                        : 'Cancellation WhatsApp message sent!')
                    : (isMr
                        ? 'रद्द केल्याचा SMS मेसेज पाठवला!'
                        : 'Cancellation SMS sent!')),
          ),
        ),
      );
    return;
  }

  if (waNeedsLaunch && smsNeedsLaunch && rootCtx.mounted) {
    await showDialog<void>(
      context: rootCtx,
      builder: (promptCtx) {
        final promptScheme = Theme.of(promptCtx).colorScheme;
        return AlertDialog(
          title: Row(
            children: [
              Icon(Icons.chat_rounded, color: promptScheme.secondary, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isMr ? 'रद्द केल्याचा मेसेज पाठवा' : 'Send Cancellation Message',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  '$memberDisplayName (${member.cattleGroupCode}) • ${member.phone}',
                  style: Theme.of(promptCtx)
                      .textTheme
                      .labelLarge
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: promptScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: promptScheme.outlineVariant),
                  ),
                  child: Text(
                    waCancelText,
                    style: Theme.of(promptCtx).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
          ),
          actionsOverflowButtonSpacing: 6,
          actions: [
            TextButton(
              key: const Key('delete_cancel_done_btn'),
              onPressed: () => Navigator.of(promptCtx).pop(),
              child: Text(strings.doneBtn),
            ),
            OutlinedButton.icon(
              key: const Key('delete_cancel_send_sms_btn'),
              onPressed: () async {
                final launched = await ShareService.openSms(
                  message: smsCancelText,
                  phoneNumber: member.phone,
                );
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(
                        launched
                            ? strings.smsOpenedToast
                            : strings.smsUnavailableToast,
                      ),
                    ),
                  );
              },
              icon: const Icon(Icons.sms_rounded, size: 17),
              label: Text(strings.sendSmsBtn),
            ),
            FilledButton.icon(
              key: const Key('delete_cancel_send_wa_btn'),
              onPressed: () async {
                Navigator.of(promptCtx).pop();
                final launched = await ShareService.shareOnWhatsApp(
                  message: waCancelText,
                  phoneNumber: member.phone,
                );
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(
                    SnackBar(
                      content: Text(
                        launched
                            ? strings.whatsappOpenedToast
                            : strings.whatsappUnavailableToast,
                      ),
                    ),
                  );
              },
              icon: const Icon(Icons.send_rounded, size: 17),
              label: Text(strings.sendWhatsAppBtn),
            ),
          ],
        );
      },
    );
    return;
  }

  if (waNeedsLaunch) {
    final launched = await ShareService.shareOnWhatsApp(
      message: waCancelText,
      phoneNumber: member.phone,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            launched
                ? strings.whatsappOpenedToast
                : strings.whatsappUnavailableToast,
          ),
        ),
      );
  } else if (smsNeedsLaunch) {
    final launched = await ShareService.openSms(
      message: smsCancelText,
      phoneNumber: member.phone,
    );
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            launched ? strings.smsOpenedToast : strings.smsUnavailableToast,
          ),
        ),
      );
  }
}

class _DeleteFeedIssuePasswordDialog extends StatefulWidget {
  const _DeleteFeedIssuePasswordDialog({
    required this.appState,
    required this.isMr,
    required this.summaryText,
  });

  final AppState appState;
  final bool isMr;
  final String summaryText;

  @override
  State<_DeleteFeedIssuePasswordDialog> createState() =>
      _DeleteFeedIssuePasswordDialogState();
}

class _DeleteFeedIssuePasswordDialogState
    extends State<_DeleteFeedIssuePasswordDialog> {
  final _passwordController = TextEditingController();
  bool _confirmedCheck = false;
  bool _obscure = true;
  bool _verifying = false;
  String? _error;

  @override
  void dispose() {
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_confirmedCheck) return;
    final pwd = _passwordController.text;
    if (pwd.isEmpty) {
      setState(() {
        _error = widget.isMr
            ? 'कृपया लॉगिन पासवर्ड टाका.'
            : 'Please enter your login password.';
      });
      return;
    }
    setState(() {
      _verifying = true;
      _error = null;
    });
    final res = await widget.appState.verifyCurrentLoginPassword(pwd);
    if (!mounted) return;
    if (res.error != null) {
      setState(() {
        _verifying = false;
        _error = res.error == LoginError.invalidCredentials
            ? (widget.isMr
                ? 'चुकीचा पासवर्ड. कृपया बरोबर लॉगिन पासवर्ड टाका.'
                : 'Incorrect password. Please enter your login password.')
            : (widget.isMr
                ? 'पासवर्ड तपासता आला नाही. पुन्हा प्रयत्न करा.'
                : 'Could not verify password. Please try again.');
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isMr = widget.isMr;
    final strings = widget.appState.strings;
    return AlertDialog(
      icon: Icon(Icons.lock_person_rounded, color: scheme.error, size: 26),
      iconPadding: const EdgeInsets.only(top: 14, bottom: 4),
      titlePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
      contentPadding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
      title: Text(
        isMr ? 'डिलीट निश्चिती व पासवर्ड' : 'Confirm Delete & Password',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.summaryText,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 6),
            CheckboxListTile(
              key: const Key('delete_issue_step2_checkbox'),
              value: _confirmedCheck,
              dense: true,
              visualDensity: VisualDensity.compact,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: _verifying
                  ? null
                  : (val) => setState(() => _confirmedCheck = val ?? false),
              title: Text(
                isMr
                    ? 'ही खाद्य नोंद डिलीट करून साठा व हिशोब सर्वत्र अपडेट करण्यास मी सहमत आहे.'
                    : 'I confirm deleting this entry and updating stock & accounts everywhere.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('delete_issue_password_field'),
              controller: _passwordController,
              obscureText: _obscure,
              enabled: !_verifying,
              decoration: InputDecoration(
                labelText: isMr ? 'लॉगिन पासवर्ड' : 'Login Password',
                prefixIcon: const Icon(Icons.lock_outline_rounded, size: 18),
                suffixIcon: IconButton(
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _obscure = !_obscure),
                  icon: Icon(
                    _obscure
                        ? Icons.visibility_outlined
                        : Icons.visibility_off_outlined,
                    size: 18,
                  ),
                ),
                isDense: true,
              ),
              onSubmitted: (_) => _verifying ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                key: const Key('delete_issue_password_error'),
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: scheme.error,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed:
              _verifying ? null : () => Navigator.of(context).pop(false),
          child: Text(strings.cancel),
        ),
        FilledButton(
          key: const Key('delete_issue_step2_confirm'),
          style: FilledButton.styleFrom(
            backgroundColor: scheme.error,
            foregroundColor: scheme.onError,
          ),
          onPressed: (!_confirmedCheck || _verifying) ? null : _submit,
          child: _verifying
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(isMr ? 'नोंद डिलीट करा' : 'Delete Entry'),
        ),
      ],
    );
  }
}

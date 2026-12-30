import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../models/report_models.dart';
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
    if (member == null) {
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
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: ListTile(
                    title: Text(
                      feedName,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      '${entry.formatRateDetails(strings.feedUnitDisplay(entry.unit, entry.unitWeightKg), AppFormatters.formatQty, AppFormatters.formatInr, qtyLabel: strings.qtyShortLabel)} • ${AppFormatters.formatDate(entry.issuedDate, appState.language)}${entry.notes.isNotEmpty ? '\n${entry.notes}' : ''}',
                    ),
                    isThreeLine: entry.notes.isNotEmpty,
                    trailing: Text(
                      AppFormatters.formatInr(entry.totalCost),
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: scheme.primary,
                      ),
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
  final strings = appState.strings;
  final scheme = Theme.of(context).colorScheme;
  final displayName = appState.language == AppLanguage.marathi
      ? member.marathiName
      : member.name;
  final titleLine = '$displayName (${member.cattleGroupCode})';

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
        content: Column(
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
            Text(strings.deleteMemberStep1Message),
          ],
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

  var understood = false;
  final step2Confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) {
      return StatefulBuilder(
        builder: (ctx, setDialogState) {
          return AlertDialog(
            title: Row(
              children: [
                Icon(Icons.delete_forever_rounded, color: scheme.error),
                const SizedBox(width: 8),
                Expanded(child: Text(strings.deleteMemberStep2Title)),
              ],
            ),
            content: Column(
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
                const SizedBox(height: 6),
                Text(strings.deleteMemberStep2Message),
                const SizedBox(height: 12),
                CheckboxListTile(
                  key: const Key('delete_member_step2_checkbox'),
                  value: understood,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (val) =>
                      setDialogState(() => understood = val ?? false),
                  title: Text(
                    strings.deleteMemberConfirmCheckbox,
                    style: Theme.of(dialogContext).textTheme.bodySmall,
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(false),
                child: Text(strings.cancel),
              ),
              FilledButton(
                key: const Key('delete_member_step2_confirm'),
                style: FilledButton.styleFrom(
                  backgroundColor: scheme.error,
                  foregroundColor: scheme.onError,
                ),
                onPressed: understood
                    ? () => Navigator.of(dialogContext).pop(true)
                    : null,
                child: Text(strings.deletePermanentlyBtn),
              ),
            ],
          );
        },
      );
    },
  );

  if (step2Confirmed != true || !context.mounted) return;

  appState.deleteFarmer(member.id);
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

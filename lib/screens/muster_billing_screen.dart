import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/feed_models.dart';
import '../models/muster_models.dart';
import '../state/app_state.dart';
import '../widgets/common_widgets.dart';
import '../widgets/member_bags_details_dialog.dart';
import '../widgets/muster_settlement_preview_dialog.dart';
import '../widgets/period_picker_dialog.dart';

/// Clean, uncluttered Muster Cutting & Settlement screen supporting:
/// - Unified Muster / Date-to-Date period picker
/// - Bag-wise OR Money-wise cutting (controlled from Settings)
/// - Live mini-dashboard (Total Taken / Cutting Now / Pending)
/// - Member list with strictly clamped cut controls
/// - Sticky final totals + Preview & Confirm Tick -> Save -> Print/Share A4
class MusterBillingScreen extends StatefulWidget {
  const MusterBillingScreen({super.key});

  @override
  State<MusterBillingScreen> createState() => _MusterBillingScreenState();
}

class _MusterBillingScreenState extends State<MusterBillingScreen> {
  final _searchController = TextEditingController();
  final Map<String, TextEditingController> _inputControllers = {};
  final Map<String, double> _cutValueByFarmer = {};
  final Map<String, Map<String, double>> _selectedIssueCutsByFarmer = {};
  String _query = '';
  bool _isCustomDateRange = false;
  DateTime? _customStart;
  DateTime? _customEnd;
  String? _lastPeriodKey;

  @override
  void dispose() {
    _searchController.dispose();
    for (final c in _inputControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  double _round2(double v) => (v * 100).roundToDouble() / 100;

  String _formatEditable(double v, {bool isMoney = false}) {
    if ((v - v.roundToDouble()).abs() < 0.005) return '${v.round()}';
    return isMoney ? v.toStringAsFixed(2) : v.toStringAsFixed(1);
  }

  /// Sums valid explicit per-issue cuts against currently unsettled [entries],
  /// ignoring any stale issue IDs already settled elsewhere.
  double _qtyForExplicitCuts(
    List<FeedIssueEntry> entries,
    Map<String, double> issueCuts,
  ) {
    var qty = 0.0;
    for (final e in entries) {
      final sel = (issueCuts[e.id] ?? 0.0).clamp(0.0, e.remainingUnsettledQty);
      if (sel > 0.001) qty += sel;
    }
    return _round2(qty);
  }

  /// Builds an oldest-first (FIFO) per-issue cut map covering [bagsToCut],
  /// breaking same-timestamp ties deterministically by ID.
  Map<String, double> _fifoIssueCuts(
    List<FeedIssueEntry> entries,
    double bagsToCut,
  ) {
    final result = <String, double>{};
    if (bagsToCut <= 0.001) return result;
    final sorted = List<FeedIssueEntry>.from(entries)
      ..sort((a, b) {
        final cmp = a.issuedDate.compareTo(b.issuedDate);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    var remaining = bagsToCut;
    for (final e in sorted) {
      if (remaining <= 0.001) break;
      final avail = e.remainingUnsettledQty;
      if (avail <= 0.001) continue;
      final take = math.min(remaining, avail);
      result[e.id] = take;
      remaining -= take;
    }
    return result;
  }

  /// Calculates exact rupee total for an explicit per-issue cut map using
  /// each bag's original rate.
  double _costForExplicitCuts(
    List<FeedIssueEntry> entries,
    Map<String, double> issueCuts,
  ) {
    var cost = 0.0;
    for (final e in entries) {
      final qty = (issueCuts[e.id] ?? 0.0).clamp(0.0, e.remainingUnsettledQty);
      if (qty <= 0.001) continue;
      final unitAmt = e.quantity > 0 ? e.totalCost / e.quantity : e.unitPrice;
      cost += qty * unitAmt;
    }
    return _round2(cost);
  }

  /// Calculates FIFO rupee cost of cutting [bagsToCut] from unsettled [entries].
  double _costForCutBags(List<FeedIssueEntry> entries, double bagsToCut) {
    return _costForExplicitCuts(entries, _fifoIssueCuts(entries, bagsToCut));
  }

  /// Builds an oldest-first per-issue cut map covering [moneyToCut].
  Map<String, double> _fifoMoneyIssueCuts(
    List<FeedIssueEntry> entries,
    double moneyToCut,
  ) {
    final result = <String, double>{};
    if (moneyToCut <= 0.01) return result;
    final sorted = List<FeedIssueEntry>.from(entries)
      ..sort((a, b) {
        final cmp = a.issuedDate.compareTo(b.issuedDate);
        return cmp != 0 ? cmp : a.id.compareTo(b.id);
      });
    var remaining = moneyToCut;
    for (final e in sorted) {
      if (remaining <= 0.01) break;
      final availAmt = e.remainingUnsettledAmount;
      if (availAmt <= 0.001) continue;
      final takeAmt = math.min(remaining, availAmt);
      final takeQty = e.remainingUnsettledQty * (takeAmt / availAmt);
      if (takeQty > 0.001) {
        result[e.id] = takeQty;
      }
      remaining -= takeAmt;
    }
    return result;
  }

  /// Calculates equivalent bags covered when cutting [moneyToCut] oldest-first.
  double _bagsForCutMoney(List<FeedIssueEntry> entries, double moneyToCut) {
    final map = _fifoMoneyIssueCuts(entries, moneyToCut);
    return _round2(map.values.fold<double>(0.0, (s, v) => s + v));
  }

  List<_MemberCuttingData> _buildMemberData({
    required AppState appState,
    required DateTime startDay,
    required DateTime endDay,
    required MusterCycle? selectedCycle,
  }) {
    final result = <_MemberCuttingData>[];
    final tenantId = appState.activeTenant?.id ?? '';
    final allIssues = appState.repository.snapshot.feedIssues
        .where((i) => i.tenantId == tenantId && !i.isFullySettled)
        .toList();

    for (final farmer in appState.tenantFarmers) {
      final matchedIssues = allIssues.where((i) {
        if (i.farmerId != farmer.id) return false;
        if (_isCustomDateRange) {
          return !i.issuedDate.isBefore(startDay) &&
              !i.issuedDate.isAfter(endDay);
        }
        final inDates = !i.issuedDate.isBefore(startDay) &&
            !i.issuedDate.isAfter(endDay);
        final inCycle =
            selectedCycle != null && i.musterCycleId == selectedCycle.id;
        return inDates || inCycle;
      }).toList()
        ..sort((a, b) {
          final cmp = a.issuedDate.compareTo(b.issuedDate);
          return cmp != 0 ? cmp : a.id.compareTo(b.id);
        });

      // Muster-only fallback: if a member has no unsettled bags inside the
      // selected period, show their earlier pending unsettled bags instead.
      final isPendingFallback = matchedIssues.isEmpty;
      final effectiveIssues = isPendingFallback
          ? (allIssues.where((i) => i.farmerId == farmer.id).toList()
            ..sort((a, b) {
              final cmp = a.issuedDate.compareTo(b.issuedDate);
              return cmp != 0 ? cmp : a.id.compareTo(b.id);
            }))
          : matchedIssues;

      final totalBags = effectiveIssues.fold<double>(
        0.0,
        (sum, e) => sum + e.remainingUnsettledQty,
      );
      final totalAmount = _round2(
        effectiveIssues.fold<double>(
          0.0,
          (sum, e) => sum + e.remainingUnsettledAmount,
        ),
      );
      if (totalBags <= 0.001 && totalAmount <= 0.01) continue;

      result.add(
        _MemberCuttingData(
          farmer: farmer,
          unsettledEntries: effectiveIssues,
          totalBags: totalBags,
          totalAmount: totalAmount,
          isPendingFallback: isPendingFallback,
        ),
      );
    }
    return result;
  }

  void _syncDefaultsIfPeriodChanged(
    String periodKey,
    List<_MemberCuttingData> members,
    MusterCuttingMode cuttingMode,
  ) {
    final isMoney = cuttingMode == MusterCuttingMode.moneyWise;
    if (_lastPeriodKey != periodKey) {
      _lastPeriodKey = periodKey;
      _cutValueByFarmer.clear();
      _selectedIssueCutsByFarmer.clear();
      for (final m in members) {
        final def = isMoney ? m.totalAmount : m.totalBags;
        _cutValueByFarmer[m.farmer.id] = def;
        final ctrl = _inputControllers.putIfAbsent(
          m.farmer.id,
          () => TextEditingController(),
        );
        final formatted = _formatEditable(def, isMoney: isMoney);
        if (ctrl.text != formatted) {
          ctrl.text = formatted;
        }
      }
      return;
    }

    // Reconcile existing member inputs whenever issues are added or deleted
    // within the same period so stale deleted issue IDs or values above the
    // updated max bags/amount never remain in the editable text fields.
    final activeIds = {for (final m in members) m.farmer.id};
    _cutValueByFarmer.removeWhere((id, _) => !activeIds.contains(id));
    _selectedIssueCutsByFarmer.removeWhere((id, _) => !activeIds.contains(id));
    for (final m in members) {
      final id = m.farmer.id;
      final maxVal = isMoney ? m.totalAmount : m.totalBags;
      final liveIssueIds = {for (final e in m.unsettledEntries) e.id};
      final explicit = _selectedIssueCutsByFarmer[id];
      if (explicit != null) {
        final pruned = <String, double>{
          for (final e in m.unsettledEntries)
            if ((explicit[e.id] ?? 0.0) > 0.001)
              e.id: (explicit[e.id]!).clamp(0.0, e.remainingUnsettledQty),
        };
        if (pruned.length != explicit.length ||
            explicit.keys.any((k) => !liveIssueIds.contains(k))) {
          if (pruned.isEmpty) {
            _selectedIssueCutsByFarmer.remove(id);
          } else {
            _selectedIssueCutsByFarmer[id] = pruned;
          }
          final nextVal = isMoney
              ? _costForExplicitCuts(m.unsettledEntries, pruned)
              : _qtyForExplicitCuts(m.unsettledEntries, pruned);
          _cutValueByFarmer[id] = nextVal;
          final ctrl = _inputControllers.putIfAbsent(
            id,
            () => TextEditingController(),
          );
          final formatted = _formatEditable(nextVal, isMoney: isMoney);
          if (ctrl.text != formatted) {
            ctrl.text = formatted;
          }
          continue;
        }
      }
      final existingVal = _cutValueByFarmer[id];
      if (existingVal == null || existingVal > maxVal + 0.001) {
        _cutValueByFarmer[id] = maxVal;
        final ctrl = _inputControllers.putIfAbsent(
          id,
          () => TextEditingController(),
        );
        final formatted = _formatEditable(maxVal, isMoney: isMoney);
        if (ctrl.text != formatted) {
          ctrl.text = formatted;
        }
      }
    }
  }

  Future<void> _openUnifiedPicker(
    BuildContext context,
    AppState appState,
    DateTime startDate,
    DateTime endDate,
  ) async {
    final selection = await showReportPeriodPicker(
      context: context,
      cycles: appState.reportAvailableMusterCycles,
      selectedCycleId: appState.selectedCycle?.id,
      initialStartDate: startDate,
      initialEndDate: endDate,
      today: appState.currentDate,
      language: appState.language,
      strings: appState.strings,
      startOnDateRange: _isCustomDateRange,
    );
    if (selection == null || !mounted) return;
    setState(() {
      switch (selection) {
        case MusterCycleSelection(:final cycleId):
          _isCustomDateRange = false;
          appState.selectMusterCycle(cycleId);
        case CustomDateRangeSelection(:final startDate, :final endDate):
          _isCustomDateRange = true;
          _customStart = startDate;
          _customEnd = endDate;
      }
      _lastPeriodKey = null;
    });
  }

  Future<void> _confirmSettleCycle(BuildContext context) async {
    final appState = context.read<AppState>();
    final strings = appState.strings;
    final frequency = appState.activeMusterFrequency;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(strings.settleConfirmTitleFor(frequency)),
        content: Text(strings.settleConfirmMessageFor(frequency)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(strings.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(strings.confirm),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      appState.settleAndStartNextCycle();
      setState(() {
        _isCustomDateRange = false;
        _lastPeriodKey = null;
      });
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(content: Text(strings.cycleSettledSuccessFor(frequency))),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final strings = appState.strings;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMr = appState.language == AppLanguage.marathi;
    final cuttingMode = appState.activeCuttingMode;
    final isBagWise = cuttingMode == MusterCuttingMode.bagWise;
    final visibleCycles = appState.reportAvailableMusterCycles;
    final selectedCycle = appState.selectedCycle;

    final startDay = _isCustomDateRange && _customStart != null
        ? DateTime(_customStart!.year, _customStart!.month, _customStart!.day)
        : (selectedCycle != null
            ? DateTime(
                selectedCycle.startDate.year,
                selectedCycle.startDate.month,
                selectedCycle.startDate.day,
              )
            : DateTime(
                appState.currentDate.year,
                appState.currentDate.month,
                1,
              ));
    final endBase = _isCustomDateRange && _customEnd != null
        ? _customEnd!
        : (selectedCycle?.endDate ?? appState.currentDate);
    final endDay = DateTime(endBase.year, endBase.month, endBase.day, 23, 59, 59, 999);

    final periodLabel = _isCustomDateRange
        ? AppFormatters.formatDateRange(startDay, endBase, appState.language)
        : (selectedCycle != null
            ? AppFormatters.formatMusterRange(selectedCycle, appState.language)
            : '-');
    final periodKey =
        '${_isCustomDateRange ? 'date' : 'cycle'}_${startDay.toIso8601String()}_${endBase.toIso8601String()}_${cuttingMode.name}';

    final allMembers = _buildMemberData(
      appState: appState,
      startDay: startDay,
      endDay: endDay,
      selectedCycle: selectedCycle,
    );
    _syncDefaultsIfPeriodChanged(periodKey, allMembers, cuttingMode);

    final filteredMembers = _query.isEmpty
        ? allMembers
        : allMembers.where((m) {
            final q = _query.toLowerCase();
            return m.farmer.name.toLowerCase().contains(q) ||
                m.farmer.marathiName.toLowerCase().contains(q) ||
                m.farmer.cattleGroupCode.toLowerCase().contains(q) ||
                m.farmer.phone.toLowerCase().contains(q);
          }).toList();

    // Compute live totals across all unsettled members
    var grandTotalBags = 0.0;
    var grandTotalAmt = 0.0;
    var grandCutBags = 0.0;
    var grandCutAmt = 0.0;
    var grandPendingBags = 0.0;
    var grandPendingAmt = 0.0;
    var membersWithCut = 0;
    final previewLines = <MusterSettlementMemberLine>[];

    for (final m in allMembers) {
      final explicitCuts = _selectedIssueCutsByFarmer[m.farmer.id];
      final rawVal = _cutValueByFarmer[m.farmer.id] ?? 0.0;
      double cutBags;
      double cutAmt;
      if (explicitCuts != null) {
        cutBags = _qtyForExplicitCuts(m.unsettledEntries, explicitCuts);
        cutAmt = _costForExplicitCuts(m.unsettledEntries, explicitCuts);
      } else if (isBagWise) {
        cutBags = rawVal.clamp(0.0, m.totalBags);
        cutAmt = _costForCutBags(m.unsettledEntries, cutBags);
      } else {
        cutAmt = rawVal.clamp(0.0, m.totalAmount);
        cutBags = _bagsForCutMoney(m.unsettledEntries, cutAmt);
      }
      final pendBags = (m.totalBags - cutBags).clamp(0.0, m.totalBags);
      final pendAmt = _round2((m.totalAmount - cutAmt).clamp(0.0, m.totalAmount));

      grandTotalBags += m.totalBags;
      grandTotalAmt += m.totalAmount;
      grandCutBags += cutBags;
      grandCutAmt += cutAmt;
      grandPendingBags += pendBags;
      grandPendingAmt += pendAmt;
      if (cutBags > 0.001 || cutAmt > 0.01) membersWithCut++;

      final resolvedIssueCuts = explicitCuts != null
          ? <String, double>{
              for (final e in m.unsettledEntries)
                if ((explicitCuts[e.id] ?? 0.0) > 0.001)
                  e.id: (explicitCuts[e.id] ?? 0.0)
                      .clamp(0.0, e.remainingUnsettledQty),
            }
          : ((cutBags > 0.001 || cutAmt > 0.01)
              ? (isBagWise
                  ? _fifoIssueCuts(m.unsettledEntries, cutBags)
                  : _fifoMoneyIssueCuts(m.unsettledEntries, cutAmt))
              : const <String, double>{});

      previewLines.add(
        MusterSettlementMemberLine(
          farmerId: m.farmer.id,
          farmerNameEn: m.farmer.name,
          farmerNameMr: m.farmer.marathiName,
          memberCode: m.farmer.cattleGroupCode,
          totalBags: m.totalBags,
          totalAmount: m.totalAmount,
          cutBags: cutBags,
          cutAmount: cutAmt,
          pendingBags: pendBags,
          pendingAmount: pendAmt,
          selectedIssueCuts: resolvedIssueCuts,
        ),
      );
    }

    final selectedIndex = selectedCycle == null
        ? -1
        : visibleCycles.indexWhere((c) => c.id == selectedCycle.id);
    final canGoPrev =
        !_isCustomDateRange && selectedIndex >= 0 && selectedIndex + 1 < visibleCycles.length;
    final canGoNext = !_isCustomDateRange && selectedIndex > 0;
    final bagsWord = isMr ? 'बॅग' : 'Bags';

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            children: [
              Row(
                children: [
                  Expanded(
                    child: SectionHeader(
                      title: strings.musterLedgerTitleFor(
                        appState.activeMusterFrequency,
                      ),
                    ),
                  ),
                  if (!_isCustomDateRange &&
                      selectedCycle != null &&
                      selectedCycle.status == MusterStatus.active)
                    TextButton.icon(
                      key: const Key('muster_close_cycle_btn'),
                      style: TextButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => _confirmSettleCycle(context),
                      icon: const Icon(Icons.event_repeat_rounded, size: 17),
                      label: Text(
                        isMr ? 'पुढील मस्टर' : 'Next Cycle',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),

              // Unified Muster / Date-wise selector
              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      key: const Key('muster_unified_period_btn'),
                      borderRadius: BorderRadius.circular(14),
                      onTap: () => _openUnifiedPicker(
                        context,
                        appState,
                        startDay,
                        endBase,
                      ),
                      child: InputDecorator(
                        decoration: InputDecoration(
                          labelText: _isCustomDateRange
                              ? (isMr ? 'तारीख निवड' : 'Date Range')
                              : strings.selectMusterCycle,
                          prefixIcon: Icon(
                            _isCustomDateRange
                                ? Icons.date_range_rounded
                                : Icons.calendar_month_rounded,
                            size: 20,
                          ),
                          suffixIcon: const Icon(Icons.keyboard_arrow_down_rounded),
                          isDense: true,
                        ),
                        child: Text(
                          periodLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (!_isCustomDateRange && visibleCycles.length > 1) ...[
                    const SizedBox(width: 6),
                    SizedBox(
                      width: 46,
                      height: 46,
                      child: OutlinedButton(
                        key: const Key('muster_prev_btn'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(46, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: canGoPrev
                            ? () {
                                appState.selectMusterCycle(
                                  visibleCycles[selectedIndex + 1].id,
                                );
                                setState(() => _lastPeriodKey = null);
                              }
                            : null,
                        child: const Icon(Icons.chevron_left_rounded),
                      ),
                    ),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 46,
                      height: 46,
                      child: OutlinedButton(
                        key: const Key('muster_next_btn'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(46, 46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14),
                          ),
                        ),
                        onPressed: canGoNext
                            ? () {
                                appState.selectMusterCycle(
                                  visibleCycles[selectedIndex - 1].id,
                                );
                                setState(() => _lastPeriodKey = null);
                              }
                            : null,
                        child: const Icon(Icons.chevron_right_rounded),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 12),

              // Compact Mini-Dashboard: Total Taken / Cutting / Pending
              Card(
                key: const Key('muster_mini_dashboard'),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              isMr ? 'मस्टर सारांश' : 'Muster Summary',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          StatusPill(
                            text: isBagWise
                                ? (isMr ? 'बॅगनुसार' : 'Bag-wise')
                                : (isMr ? 'रकमेनुसार' : 'Money-wise'),
                            backgroundColor: scheme.primaryContainer,
                            foregroundColor: scheme.onPrimaryContainer,
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _MiniStatTile(
                              label: isMr ? 'एकूण घेतले' : 'Total Taken',
                              bagsText:
                                  '${AppFormatters.formatQty(grandTotalBags)} $bagsWord',
                              amountText:
                                  AppFormatters.formatInr(grandTotalAmt),
                              accent: scheme.primary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MiniStatTile(
                              label: isMr ? 'कपात' : 'Cutting',
                              bagsText:
                                  '${AppFormatters.formatQty(grandCutBags)} $bagsWord',
                              amountText: AppFormatters.formatInr(grandCutAmt),
                              accent: scheme.secondary,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _MiniStatTile(
                              label: isMr ? 'बाकी' : 'Pending',
                              bagsText:
                                  '${AppFormatters.formatQty(grandPendingBags)} $bagsWord',
                              amountText:
                                  AppFormatters.formatInr(grandPendingAmt),
                              accent: grandPendingAmt > 0.01
                                  ? scheme.error
                                  : scheme.secondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 10),

              if (allMembers.length > 3) ...[
                TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: strings.searchMemberOrIdHint,
                    prefixIcon: const Icon(Icons.search_rounded, size: 19),
                    isDense: true,
                    suffixIcon: _query.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear_rounded, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _query = '');
                            },
                          )
                        : null,
                  ),
                  onChanged: (v) => setState(() => _query = v.trim()),
                ),
                const SizedBox(height: 8),
              ],

              if (allMembers.isNotEmpty) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        isMr
                            ? 'सभासद यादी (${filteredMembers.length})'
                            : 'Members (${filteredMembers.length})',
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                    ActionChip(
                      key: const Key('muster_cut_all_btn'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text(isMr ? 'सर्व कट' : 'Cut All'),
                      onPressed: () {
                        setState(() {
                          _selectedIssueCutsByFarmer.clear();
                          for (final m in allMembers) {
                            final maxVal =
                                isBagWise ? m.totalBags : m.totalAmount;
                            _cutValueByFarmer[m.farmer.id] = maxVal;
                            _inputControllers[m.farmer.id]?.text =
                                _formatEditable(maxVal, isMoney: !isBagWise);
                          }
                        });
                      },
                    ),
                    const SizedBox(width: 6),
                    ActionChip(
                      key: const Key('muster_clear_all_btn'),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      label: Text(isMr ? 'सर्व 0' : 'Clear'),
                      onPressed: () {
                        setState(() {
                          _selectedIssueCutsByFarmer.clear();
                          for (final m in allMembers) {
                            _cutValueByFarmer[m.farmer.id] = 0.0;
                            _inputControllers[m.farmer.id]?.text = '0';
                          }
                        });
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],

              if (filteredMembers.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(22),
                    child: Center(
                      child: Text(
                        isMr
                            ? 'या कालावधीत कपातीसाठी कोणतीही बाकी बॅग नाही.'
                            : 'No pending bags to cut in this period.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                )
              else
                for (final m in filteredMembers) ...[
                  Builder(
                    builder: (_) {
                      final id = m.farmer.id;
                      final name = isMr ? m.farmer.marathiName : m.farmer.name;
                      final explicitCuts = _selectedIssueCutsByFarmer[id];
                      final maxVal = isBagWise ? m.totalBags : m.totalAmount;
                      final currentVal =
                          (_cutValueByFarmer[id] ?? 0.0).clamp(0.0, maxVal);
                      final cutBags = explicitCuts != null
                          ? _qtyForExplicitCuts(m.unsettledEntries, explicitCuts)
                          : (isBagWise
                              ? currentVal
                              : _bagsForCutMoney(m.unsettledEntries, currentVal));
                      final cutAmt = explicitCuts != null
                          ? _costForExplicitCuts(m.unsettledEntries, explicitCuts)
                          : (isBagWise
                              ? _costForCutBags(m.unsettledEntries, currentVal)
                              : currentVal);
                      final pendBags =
                          (m.totalBags - cutBags).clamp(0.0, m.totalBags);
                      final pendAmt = _round2(
                        (m.totalAmount - cutAmt).clamp(0.0, m.totalAmount),
                      );
                      final ctrl = _inputControllers.putIfAbsent(
                        id,
                        () => TextEditingController(
                          text: _formatEditable(currentVal, isMoney: !isBagWise),
                        ),
                      );

                      Future<void> openDetails() async {
                        final initialMap = explicitCuts ??
                            _fifoIssueCuts(m.unsettledEntries, cutBags);
                        final chosen = await showMemberBagsDetailsDialog(
                          context,
                          farmer: m.farmer,
                          entries: m.unsettledEntries,
                          initialSelectedCuts: initialMap,
                          isMr: isMr,
                        );
                        if (chosen == null || !mounted) return;
                        final newCutBags =
                            chosen.values.fold<double>(0.0, (s, v) => s + v);
                        final newCutAmt =
                            _costForExplicitCuts(m.unsettledEntries, chosen);
                        setState(() {
                          _selectedIssueCutsByFarmer[id] = chosen;
                          final displayVal = isBagWise ? newCutBags : newCutAmt;
                          _cutValueByFarmer[id] = displayVal;
                          ctrl.text = _formatEditable(
                            displayVal,
                            isMoney: !isBagWise,
                          );
                        });
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    OutlinedButton(
                                      key: Key('muster_details_$id'),
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        minimumSize: const Size(0, 32),
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                      ),
                                      onPressed: openDetails,
                                      child: Text(
                                        isMr ? 'तपशील' : 'Details',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    if (isBagWise)
                                      Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          IconButton.outlined(
                                            key: Key('muster_dec_$id'),
                                            visualDensity:
                                                VisualDensity.compact,
                                            constraints: const BoxConstraints(
                                              minWidth: 32,
                                              minHeight: 32,
                                            ),
                                            padding: EdgeInsets.zero,
                                            icon: const Icon(
                                              Icons.remove_rounded,
                                              size: 16,
                                            ),
                                            onPressed: currentVal <= 0
                                                ? null
                                                : () {
                                                    final next = (currentVal - 1)
                                                        .clamp(0.0, m.totalBags);
                                                    setState(() {
                                                      _selectedIssueCutsByFarmer
                                                          .remove(id);
                                                      _cutValueByFarmer[id] =
                                                          next;
                                                      ctrl.text =
                                                          _formatEditable(next);
                                                    });
                                                  },
                                          ),
                                          SizedBox(
                                            width: 46,
                                            child: TextField(
                                              key: Key('muster_cut_input_$id'),
                                              controller: ctrl,
                                              keyboardType: const TextInputType
                                                  .numberWithOptions(
                                                decimal: true,
                                              ),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13.5,
                                              ),
                                              decoration: const InputDecoration(
                                                isDense: true,
                                                contentPadding:
                                                    EdgeInsets.symmetric(
                                                  horizontal: 4,
                                                  vertical: 6,
                                                ),
                                              ),
                                              onChanged: (text) {
                                                final parsed =
                                                    double.tryParse(text.trim()) ??
                                                        0.0;
                                                final clamped = parsed.clamp(
                                                  0.0,
                                                  m.totalBags,
                                                );
                                                setState(() {
                                                  _selectedIssueCutsByFarmer
                                                      .remove(id);
                                                  _cutValueByFarmer[id] =
                                                      clamped;
                                                  if (parsed > m.totalBags) {
                                                    ctrl.text = _formatEditable(
                                                      m.totalBags,
                                                    );
                                                    ctrl.selection =
                                                        TextSelection.collapsed(
                                                      offset: ctrl.text.length,
                                                    );
                                                  }
                                                });
                                              },
                                            ),
                                          ),
                                          IconButton.outlined(
                                            key: Key('muster_inc_$id'),
                                            visualDensity:
                                                VisualDensity.compact,
                                            constraints: const BoxConstraints(
                                              minWidth: 32,
                                              minHeight: 32,
                                            ),
                                            padding: EdgeInsets.zero,
                                            icon: const Icon(
                                              Icons.add_rounded,
                                              size: 16,
                                            ),
                                            onPressed: currentVal >= m.totalBags
                                                ? null
                                                : () {
                                                    final next = (currentVal + 1)
                                                        .clamp(0.0, m.totalBags);
                                                    setState(() {
                                                      _selectedIssueCutsByFarmer
                                                          .remove(id);
                                                      _cutValueByFarmer[id] =
                                                          next;
                                                      ctrl.text =
                                                          _formatEditable(next);
                                                    });
                                                  },
                                          ),
                                        ],
                                      )
                                    else
                                      SizedBox(
                                        width: 98,
                                        child: TextField(
                                          key: Key('muster_cut_input_$id'),
                                          controller: ctrl,
                                          keyboardType: const TextInputType
                                              .numberWithOptions(
                                            decimal: true,
                                          ),
                                          textAlign: TextAlign.right,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w800,
                                          ),
                                          decoration: InputDecoration(
                                            isDense: true,
                                            prefixText: '₹',
                                            labelText: isMr ? 'कपात' : 'Cut',
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 7,
                                            ),
                                          ),
                                          onChanged: (text) {
                                            final parsed =
                                                double.tryParse(text.trim()) ??
                                                    0.0;
                                            final clamped = parsed.clamp(
                                              0.0,
                                              m.totalAmount,
                                            );
                                            setState(() {
                                              _selectedIssueCutsByFarmer
                                                  .remove(id);
                                              _cutValueByFarmer[id] = clamped;
                                              if (parsed > m.totalAmount) {
                                                ctrl.text = _formatEditable(
                                                  m.totalAmount,
                                                  isMoney: true,
                                                );
                                                ctrl.selection =
                                                    TextSelection.collapsed(
                                                  offset: ctrl.text.length,
                                                );
                                              }
                                            });
                                          },
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${m.farmer.cattleGroupCode} • ${isMr ? 'एकूण' : 'Total'}: ${AppFormatters.formatQty(m.totalBags)} $bagsWord (${AppFormatters.formatInr(m.totalAmount)})'
                                  '${m.isPendingFallback ? (isMr ? ' • जुनी बाकी' : ' • Old Pending') : ''}'
                                  '${explicitCuts != null ? (isMr ? ' • निवडक' : ' • Selected') : ''}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: m.isPendingFallback
                                        ? scheme.error
                                        : scheme.onSurfaceVariant,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: Wrap(
                                    spacing: 10,
                                    runSpacing: 2,
                                    alignment: WrapAlignment.spaceBetween,
                                    children: [
                                      Text(
                                        '${isMr ? 'कपात' : 'Cut'}: ${AppFormatters.formatQty(cutBags)} $bagsWord • ${AppFormatters.formatInr(cutAmt)}',
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: scheme.secondary,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        '${isMr ? 'बाकी' : 'Pending'}: ${AppFormatters.formatQty(pendBags)} $bagsWord • ${AppFormatters.formatInr(pendAmt)}',
                                        style: theme.textTheme.labelSmall?.copyWith(
                                          color: pendAmt > 0.01
                                              ? scheme.error
                                              : scheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
            ],
          ),
        ),

        // Sticky Final Totals + Preview & Save bar
        if (allMembers.isNotEmpty)
          Material(
            elevation: 8,
            color: scheme.surface,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: scheme.outlineVariant)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${isMr ? 'एकूण कपात' : 'Final Cut'}: ${AppFormatters.formatQty(grandCutBags)} $bagsWord • ${AppFormatters.formatInr(grandCutAmt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelMedium?.copyWith(
                            color: scheme.secondary,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${isMr ? 'बाकी' : 'Pend'}: ${AppFormatters.formatInr(grandPendingAmt)}',
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: grandPendingAmt > 0.01
                              ? scheme.error
                              : scheme.secondary,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    key: const Key('muster_preview_save_btn'),
                    onPressed: membersWithCut == 0
                        ? null
                        : () async {
                            final preview = MusterSettlementRecord(
                              id: 'preview',
                              tenantId: appState.activeTenant?.id ?? '',
                              musterCycleId: selectedCycle?.id ?? '',
                              periodLabel: periodLabel,
                              startDate: startDay,
                              endDate: endBase,
                              settledAt: appState.currentDate,
                              cuttingMode: cuttingMode,
                              paymentMode: appState.allowedPaymentModes.contains(
                                PaymentMode.adjustment,
                              )
                                  ? PaymentMode.adjustment
                                  : appState.allowedPaymentModes.first,
                              totalMembers: previewLines.length,
                              totalBags: grandTotalBags,
                              totalAmount: grandTotalAmt,
                              totalCutBags: grandCutBags,
                              totalCutAmount: grandCutAmt,
                              totalPendingBags: grandPendingBags,
                              totalPendingAmount: grandPendingAmt,
                              memberLines: previewLines,
                            );

                            final saved =
                                await showMusterSettlementPreviewDialog(
                              context,
                              previewRecord: preview,
                              onConfirmSave: () async {
                                return appState.recordMusterSettlement(
                                  periodLabel: preview.periodLabel,
                                  startDate: preview.startDate,
                                  endDate: preview.endDate,
                                  cuttingMode: preview.cuttingMode,
                                  paymentMode: preview.paymentMode,
                                  memberLines: preview.memberLines,
                                );
                              },
                            );
                            if (saved != null && mounted) {
                              setState(() {
                                _lastPeriodKey = null;
                                _selectedIssueCutsByFarmer.clear();
                              });
                            }
                          },
                    icon: const Icon(Icons.preview_rounded, size: 18),
                    label: Text(
                      isMr
                          ? 'प्रीव्ह्यू आणि जतन करा ($membersWithCut)'
                          : 'Preview & Save ($membersWithCut)',
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _MemberCuttingData {
  const _MemberCuttingData({
    required this.farmer,
    required this.unsettledEntries,
    required this.totalBags,
    required this.totalAmount,
    this.isPendingFallback = false,
  });

  final FarmerAccount farmer;
  final List<FeedIssueEntry> unsettledEntries;
  final double totalBags;
  final double totalAmount;
  final bool isPendingFallback;
}

class _MiniStatTile extends StatelessWidget {
  const _MiniStatTile({
    required this.label,
    required this.bagsText,
    required this.amountText,
    required this.accent,
  });

  final String label;
  final String bagsText;
  final String amountText;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            bagsText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          Text(
            amountText,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelMedium?.copyWith(
              color: accent,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}

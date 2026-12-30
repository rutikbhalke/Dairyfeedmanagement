import 'package:flutter/material.dart';

import '../localization/app_strings.dart';
import '../localization/formatters.dart';
import '../models/app_preferences.dart';
import '../models/muster_models.dart';
import 'animated_ui.dart';
import 'common_widgets.dart';

/// Result returned from [showReportPeriodPicker].
sealed class ReportPeriodSelection {
  const ReportPeriodSelection();
}

final class MusterCycleSelection extends ReportPeriodSelection {
  const MusterCycleSelection(this.cycleId);

  final String cycleId;
}

final class CustomDateRangeSelection extends ReportPeriodSelection {
  const CustomDateRangeSelection({
    required this.startDate,
    required this.endDate,
  });

  final DateTime startDate;
  final DateTime endDate;
}

enum _PickerTab { muster, customDates }

/// Shows a polished, smoothly animated modal dialog combining Muster Cycle
/// search/selection AND a custom Date-to-Date range picker in one place.
Future<ReportPeriodSelection?> showReportPeriodPicker({
  required BuildContext context,
  required List<MusterCycle> cycles,
  required String? selectedCycleId,
  required DateTime initialStartDate,
  required DateTime initialEndDate,
  required DateTime today,
  required AppLanguage language,
  required AppStrings strings,
  bool startOnDateRange = false,
}) {
  return showGeneralDialog<ReportPeriodSelection>(
    context: context,
    barrierDismissible: true,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.48),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (dialogCtx, _, _) => _ReportPeriodPickerDialog(
      cycles: cycles,
      selectedCycleId: selectedCycleId,
      initialStartDate: initialStartDate,
      initialEndDate: initialEndDate,
      today: today,
      language: language,
      strings: strings,
      startOnDateRange: startOnDateRange,
    ),
    transitionBuilder: (context, animation, _, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: curved,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.93, end: 1.0).animate(curved),
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, 0.04),
              end: Offset.zero,
            ).animate(curved),
            child: child,
          ),
        ),
      );
    },
  );
}

class _ReportPeriodPickerDialog extends StatefulWidget {
  const _ReportPeriodPickerDialog({
    required this.cycles,
    required this.selectedCycleId,
    required this.initialStartDate,
    required this.initialEndDate,
    required this.today,
    required this.language,
    required this.strings,
    required this.startOnDateRange,
  });

  final List<MusterCycle> cycles;
  final String? selectedCycleId;
  final DateTime initialStartDate;
  final DateTime initialEndDate;
  final DateTime today;
  final AppLanguage language;
  final AppStrings strings;
  final bool startOnDateRange;

  @override
  State<_ReportPeriodPickerDialog> createState() =>
      _ReportPeriodPickerDialogState();
}

class _ReportPeriodPickerDialogState extends State<_ReportPeriodPickerDialog> {
  final _searchController = TextEditingController();
  late _PickerTab _activeTab;
  late DateTime _fromDate;
  late DateTime _toDate;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _activeTab =
        widget.startOnDateRange ? _PickerTab.customDates : _PickerTab.muster;
    _fromDate = _dateOnly(widget.initialStartDate);
    _toDate = _dateOnly(widget.initialEndDate);
    if (_toDate.isBefore(_fromDate)) {
      final tmp = _fromDate;
      _fromDate = _toDate;
      _toDate = tmp;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  DateTime _dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

  int get _daySpan => _toDate.difference(_fromDate).inDays + 1;

  DateTime get _latestSelectableDate {
    final today = _dateOnly(widget.today);
    final candidate = DateTime(today.year + 1, today.month, today.day);
    return _toDate.isAfter(candidate) ? _toDate : candidate;
  }

  Future<void> _pickSingleDate({required bool isStart}) async {
    final initial = isStart ? _fromDate : _toDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020, 1, 1),
      lastDate: _latestSelectableDate,
      helpText:
          isStart ? widget.strings.fromDateLabel : widget.strings.toDateLabel,
    );
    if (picked == null || !mounted) return;
    final clean = _dateOnly(picked);
    setState(() {
      if (isStart) {
        _fromDate = clean;
        if (_toDate.isBefore(_fromDate)) {
          _toDate = _fromDate;
        }
      } else {
        if (clean.isBefore(_fromDate)) {
          _toDate = _fromDate;
          _fromDate = clean;
        } else {
          _toDate = clean;
        }
      }
    });
  }

  Future<void> _pickDateRangeOnCalendar() async {
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020, 1, 1),
      lastDate: _latestSelectableDate,
      initialDateRange: DateTimeRange(start: _fromDate, end: _toDate),
      helpText: widget.strings.selectDateRangeLabel,
      saveText: widget.strings.applyRangeBtn,
    );
    if (range == null || !mounted) return;
    setState(() {
      _fromDate = _dateOnly(range.start);
      _toDate = _dateOnly(range.end);
    });
  }

  void _applyPreset(DateTime start, DateTime end) {
    setState(() {
      _fromDate = _dateOnly(start);
      _toDate = _dateOnly(end);
    });
  }

  bool _isPresetSelected(DateTime start, DateTime end) {
    return _fromDate == _dateOnly(start) && _toDate == _dateOnly(end);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final strings = widget.strings;
    final media = MediaQuery.of(context);
    final maxDialogHeight = (media.size.height * 0.80).clamp(360.0, 620.0);

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 400,
              maxHeight: maxDialogHeight,
            ),
            child: Material(
              color: scheme.surface,
              elevation: 12,
              shadowColor: Colors.black.withValues(alpha: 0.22),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
                side: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.75),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            Icons.date_range_rounded,
                            color: scheme.primary,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                strings.selectMusterCycle,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                strings.choosePeriodSubtitle,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(context).pop(),
                          icon: const Icon(Icons.close_rounded),
                          tooltip: strings.cancel,
                        ),
                      ],
                    ),
                  ),

                  // Animated 2-tab pill switcher (Muster Cycles / Date to Date)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: _AnimatedTwoTabSwitch(
                      activeTab: _activeTab,
                      musterLabel: strings.musterTabLabel,
                      dateRangeLabel: strings.customDateRangeTitle,
                      onChanged: (tab) => setState(() => _activeTab = tab),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Animated content panel
                  Flexible(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      switchInCurve: Curves.easeOutCubic,
                      switchOutCurve: Curves.easeInCubic,
                      transitionBuilder: (child, animation) => FadeTransition(
                        opacity: animation,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.03),
                            end: Offset.zero,
                          ).animate(animation),
                          child: child,
                        ),
                      ),
                      child: _activeTab == _PickerTab.muster
                          ? _buildMusterList(context, key: const ValueKey('muster'))
                          : _buildDateRangePanel(
                              context,
                              key: const ValueKey('dates'),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMusterList(BuildContext context, {required Key key}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final strings = widget.strings;
    final isDark = theme.brightness == Brightness.dark;

    final filtered = widget.cycles.where((cycle) {
      if (_query.isEmpty) return true;
      final q = _query.toLowerCase();
      final label =
          AppFormatters.formatMusterRange(cycle, widget.language).toLowerCase();
      final status = strings.musterStatusLabel(cycle.status).toLowerCase();
      return label.contains(q) || status.contains(q);
    }).toList();

    return Column(
      key: key,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            key: const Key('dropdown_search_field'),
            controller: _searchController,
            decoration: InputDecoration(
              hintText: strings.searchDropdownHint,
              prefixIcon: const Icon(Icons.search_rounded, size: 20),
              suffixIcon: _query.isNotEmpty
                  ? IconButton(
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                      icon: const Icon(Icons.clear_rounded, size: 18),
                    )
                  : null,
              filled: true,
              fillColor: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide(color: scheme.primary, width: 1.5),
              ),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 11,
              ),
            ),
            onChanged: (val) => setState(() => _query = val.trim()),
          ),
        ),
        const SizedBox(height: 10),
        Flexible(
          child: filtered.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 28,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.search_off_rounded,
                        size: 32,
                        color: scheme.onSurfaceVariant.withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        strings.noSearchResultsText,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
                  shrinkWrap: true,
                  itemCount: filtered.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 6),
                  itemBuilder: (context, index) {
                    final cycle = filtered[index];
                    final isSelected = cycle.id == widget.selectedCycleId;
                    final isActive = cycle.status == MusterStatus.active;
                    final label =
                        AppFormatters.formatMusterRange(cycle, widget.language);
                    final statusText = strings.musterStatusLabel(cycle.status);

                    final pillBg = isActive
                        ? (isDark
                            ? const Color(0xFF1B3A24)
                            : const Color(0xFFE8F5E9))
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.7);
                    final pillFg = isActive
                        ? (isDark
                            ? const Color(0xFFA5D6A7)
                            : const Color(0xFF1B5E20))
                        : scheme.onSurfaceVariant;

                    final card = AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOutCubic,
                      decoration: BoxDecoration(
                        color: isSelected
                            ? scheme.primaryContainer.withValues(alpha: 0.45)
                            : scheme.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected
                              ? scheme.primary.withValues(alpha: 0.65)
                              : scheme.outlineVariant.withValues(alpha: 0.6),
                          width: isSelected ? 1.3 : 1.0,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(14),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(14),
                          onTap: () => Navigator.of(context)
                              .pop(MusterCycleSelection(cycle.id)),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 11,
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: isActive
                                        ? (isDark
                                            ? const Color(0xFF81C784)
                                            : const Color(0xFF2E7D32))
                                        : scheme.outline,
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    label,
                                    style:
                                        theme.textTheme.bodyMedium?.copyWith(
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w600,
                                      color: isSelected
                                          ? scheme.primary
                                          : scheme.onSurface,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                StatusPill(
                                  text: statusText,
                                  backgroundColor: pillBg,
                                  foregroundColor: pillFg,
                                ),
                                const SizedBox(width: 6),
                                AnimatedScale(
                                  duration: const Duration(milliseconds: 180),
                                  scale: isSelected ? 1.0 : 0.0,
                                  child: isSelected
                                      ? Icon(
                                          Icons.check_circle_rounded,
                                          size: 20,
                                          color: scheme.primary,
                                        )
                                      : const SizedBox(width: 20),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                    if (index < 8) {
                      return EntranceFadeSlide(
                        delayMs: index * 30,
                        durationMs: 280,
                        offsetY: 12,
                        beginScale: 0.985,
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

  Widget _buildDateRangePanel(BuildContext context, {required Key key}) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final strings = widget.strings;
    final today = _dateOnly(widget.today);
    final thisMonthStart = DateTime(today.year, today.month, 1);
    final lastMonthStart = DateTime(today.year, today.month - 1, 1);
    final lastMonthEnd = DateTime(today.year, today.month, 0);

    final presets = <({String label, DateTime start, DateTime end})>[
      (label: strings.presetToday, start: today, end: today),
      (
        label: strings.presetLast7Days,
        start: today.subtract(const Duration(days: 6)),
        end: today,
      ),
      (
        label: strings.presetLast15Days,
        start: today.subtract(const Duration(days: 14)),
        end: today,
      ),
      (
        label: strings.presetLast30Days,
        start: today.subtract(const Duration(days: 29)),
        end: today,
      ),
      (
        label: strings.presetThisMonth,
        start: thisMonthStart,
        end: today,
      ),
      (
        label: strings.presetLastMonth,
        start: lastMonthStart,
        end: lastMonthEnd,
      ),
    ];

    final daySummary = _daySpan == 1
        ? strings.singleDaySelectedLabel
        : '$_daySpan ${strings.daysSelectedSuffix}';

    return SingleChildScrollView(
      key: key,
      padding: const EdgeInsets.fromLTRB(20, 2, 20, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Quick presets
          Text(
            strings.quickPresetsLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: presets.map((preset) {
              final selected = _isPresetSelected(preset.start, preset.end);
              return AnimatedPressScale(
                pressedScale: 0.93,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  curve: Curves.easeOutCubic,
                  decoration: BoxDecoration(
                    color: selected
                        ? scheme.primary
                        : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: selected
                          ? scheme.primary
                          : scheme.outlineVariant.withValues(alpha: 0.7),
                    ),
                  ),
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(20),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => _applyPreset(preset.start, preset.end),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 7,
                        ),
                        child: Text(
                          preset.label,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? scheme.onPrimary
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),

          // From Date -> To Date selector cards
          Row(
            children: [
              Expanded(
                child: _DateCardButton(
                  key: const Key('from_date_picker_card'),
                  label: strings.fromDateLabel,
                  date: _fromDate,
                  language: widget.language,
                  onTap: () => _pickSingleDate(isStart: true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.arrow_forward_rounded,
                    size: 16,
                    color: scheme.primary,
                  ),
                ),
              ),
              Expanded(
                child: _DateCardButton(
                  key: const Key('to_date_picker_card'),
                  label: strings.toDateLabel,
                  date: _toDate,
                  language: widget.language,
                  onTap: () => _pickSingleDate(isStart: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Live selected duration summary pill
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 200),
            child: Container(
              key: ValueKey('$_fromDate|$_toDate'),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.4),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: scheme.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.event_available_rounded,
                    size: 18,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      AppFormatters.formatDateRange(
                        _fromDate,
                        _toDate,
                        widget.language,
                      ),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: scheme.onPrimaryContainer,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  StatusPill(
                    text: daySummary,
                    backgroundColor: scheme.primary,
                    foregroundColor: scheme.onPrimary,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),

          // Full visual calendar range button
          OutlinedButton.icon(
            key: const Key('open_range_calendar_btn'),
            onPressed: _pickDateRangeOnCalendar,
            icon: const Icon(Icons.calendar_month_rounded, size: 18),
            label: Text(strings.openCalendarBtn),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Footer actions
          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Text(strings.cancel),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: FilledButton.icon(
                  key: const Key('apply_date_range_btn'),
                  onPressed: () {
                    Navigator.of(context).pop(
                      CustomDateRangeSelection(
                        startDate: _fromDate,
                        endDate: _toDate,
                      ),
                    );
                  },
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(strings.applyRangeBtn),
                  style: FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AnimatedTwoTabSwitch extends StatelessWidget {
  const _AnimatedTwoTabSwitch({
    required this.activeTab,
    required this.musterLabel,
    required this.dateRangeLabel,
    required this.onChanged,
  });

  final _PickerTab activeTab;
  final String musterLabel;
  final String dateRangeLabel;
  final ValueChanged<_PickerTab> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isMuster = activeTab == _PickerTab.muster;

    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.7),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment:
                isMuster ? Alignment.centerLeft : Alignment.centerRight,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1.0,
              child: Container(
                decoration: BoxDecoration(
                  color: scheme.surface,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const Key('picker_tab_muster'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onChanged(_PickerTab.muster),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.view_list_rounded,
                          size: 16,
                          color: isMuster
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            musterLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: isMuster
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: InkWell(
                  key: const Key('picker_tab_custom_dates'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => onChanged(_PickerTab.customDates),
                  child: Center(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.date_range_rounded,
                          size: 16,
                          color: !isMuster
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            dateRangeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: !isMuster
                                  ? scheme.primary
                                  : scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _DateCardButton extends StatelessWidget {
  const _DateCardButton({
    super.key,
    required this.label,
    required this.date,
    required this.language,
    required this.onTap,
  });

  final String label;
  final DateTime date;
  final AppLanguage language;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return AnimatedPressScale(
      child: Material(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: scheme.outline.withValues(alpha: 0.8),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.calendar_today_rounded,
                      size: 12,
                      color: scheme.primary,
                    ),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        label.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                          letterSpacing: 0.3,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  AppFormatters.formatDate(date, language),
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: scheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

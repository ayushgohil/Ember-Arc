import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/history.dart';
import '../../core/habit_icons.dart';
import '../../core/streak.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/ember_theme.dart';
import '../add_habit/add_habit_screen.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../timer/timer_screen.dart';
import '../share/progress_card_data.dart';
import '../share/progress_card_screen.dart';
import 'habit_day_summary.dart';
import '../../theme/ember_design.dart';
import '../common/text_dialogs.dart';
import '../common/ember_navigation.dart';
import 'bar_chart.dart';
import 'habit_calendar.dart';
import 'insights_screen.dart';
import 'insight_progress.dart';

enum _Range { week, month, year }

class HabitStatsScreen extends ConsumerStatefulWidget {
  const HabitStatsScreen({super.key, required this.habitId, this.heroTag, this.initialHabit, this.initialDay});
  final int habitId;
  final HabitHeroTag? heroTag;
  final Habit? initialHabit;
  final DateTime? initialDay;

  @override
  ConsumerState<HabitStatsScreen> createState() => _HabitStatsScreenState();
}

class _HabitStatsScreenState extends ConsumerState<HabitStatsScreen> {
  DateTime? _month;
  late DateTime? _selectedDay = widget.initialDay;
  bool _saving = false;
  _Range _range = _Range.week;

  Widget _title(Habit habit) => HabitNavigationTitle(
    name: habit.name,
    icon: habitIconFor(habit.iconKey),
    color: Color(habit.colorValue),
    tag: widget.heroTag,
  );

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(habitHistoryProvider(widget.habitId));
    if (history == null) {
      final initial = widget.initialHabit;
      return Scaffold(
        appBar: AppBar(title: initial == null ? Text(strings.stats) : _title(initial)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final habit = history.habit;
    final color = Color(habit.colorValue);
    final now = currentDay();
    final today = hasEndedBefore(habit.endDate, now) ? startOfDay(habit.endDate!) : now;

    final requested = _selectedDay ?? today;
    final selected = requested.isAfter(today) ||
        !hasStartedBy(habit.createdAt, requested) ? today : startOfDay(requested);
    final summary = HabitDaySummary(history, selected, through: today);
    final timer = ref.watch(timersProvider).valueOrNull?.where((t) => t.habitId == habit.id).firstOrNull;
    final timerActive = timer?.day == dayKey(selected);

    return Scaffold(
      appBar: AppBar(
        actions: [
          IconButton(
            key: const Key('habit-share-card'),
            tooltip: strings.shareCardTitle,
            icon: const Icon(Icons.share_outlined),
            onPressed: () => openProgressCard(context, ProgressCardData.streak(history)),
          ),
          IconButton(
            key: const Key('habit-detail-edit'),
            tooltip: strings.editHabit,
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => AddHabitScreen(habit: habit),
            )),
          ),
          IconButton(
            tooltip: strings.habitInsights,
            icon: const Icon(Icons.insights_rounded),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => InsightsScreen(through: today, habitId: habit.id),
            )),
          ),
        ],
        title: _title(habit),
      ),
      body: SingleChildScrollView(
        padding: EmberSpace.pagePadding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            HabitDayProgressCard(
              summary: summary,
              actions: _detailActions(summary, timerActive: timerActive,
                  canOpenTimer: summary.active && summary.timed && habit.healthMetric == 0 &&
                      (selected == now || timerActive) &&
                      (summary.canLog || timerActive),
                  canReturnToToday: selected != now && today == now),
            ),
            const SizedBox(height: EmberSpace.lg),
            _StatsGrid(history: history, color: color),
            const SizedBox(height: EmberSpace.xl),
            HabitCalendar(
              history: history,
              month: _month ?? DateTime(selected.year, selected.month),
              today: today,
              color: color,
              onMonthChanged: (m) => setState(() => _month = m),
              onDayTap: (day) => _onDayTap(history, day),
            ),
            const SizedBox(height: EmberSpace.xl),
            _ChartCard(
              history: history,
              range: _range,
              today: today,
              color: color,
              onRange: (r) => setState(() => _range = r),
            ),
          ],
        ),
      ),
    );
  }

  Widget? _detailActions(HabitDaySummary summary, {
    required bool timerActive,
    required bool canOpenTimer,
    required bool canReturnToToday,
  }) {
    final habit = summary.history.habit;
    final done = summary.amount >= summary.target;
    final binary = summary.target == 1 && habit.stepSize == 1 && habit.unitLabel.trim().isEmpty;
    final label = summary.timed
        ? strings.habitDetailLogTime
        : done
            ? (binary ? strings.undoCompletion : strings.quickCheckReset)
            : binary
                ? strings.markComplete
                : '+${summary.amountLabel(habit.stepSize)}';
    final children = <Widget>[
      if (summary.canLog && !timerActive)
        FilledButton.icon(
          key: const Key('habit-detail-log'),
          onPressed: _saving ? null : () => _quickLog(summary),
          icon: Icon(summary.timed ? Icons.edit_calendar_outlined :
              done ? Icons.undo_rounded : Icons.add_rounded),
          label: Text(label),
        ),
      if (canOpenTimer)
        OutlinedButton.icon(
          key: const Key('habit-detail-timer'),
          onPressed: _saving ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(
            // The shared icon belongs to the original Home/library route.
            builder: (_) => TimerScreen(habitId: habit.id, initialHabit: habit),
          )),
          icon: const Icon(Icons.timer_outlined),
          label: Text(strings.timer),
        ),
      if (canReturnToToday)
        TextButton.icon(
          key: const Key('habit-detail-today'),
          onPressed: _saving ? null : () => setState(() {
            _selectedDay = null;
            _month = null;
          }),
          icon: const Icon(Icons.today_rounded),
          label: Text(strings.backToToday),
        ),
    ];
    final hint = habit.healthMetric != 0
        ? strings.quickCheckHealthReadOnly
        : habit.archivedAt != null
            ? strings.archived
            : habit.pausedAt != null
                ? strings.paused
                : timerActive
                    ? strings.quickCheckTimerActive
                    : null;
    if (children.isEmpty && hint == null) return null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (children.isNotEmpty)
          Wrap(spacing: EmberSpace.sm, runSpacing: EmberSpace.xs, children: children),
        if (hint != null)
          Text(hint, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }

  /// The displayed summary is a snapshot. Resolve the latest view again after
  /// any dialog so a widget, timer or Health Connect update isn't overwritten.
  Future<void> _quickLog(HabitDaySummary summary) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final db = ref.read(databaseProvider);
      int? minutes;
      if (summary.timed) {
        minutes = await showLogTimeDialog(context, habitName: summary.history.habit.name,
            canClear: summary.amount > 0);
        if (minutes == null || !mounted) return;
      }
      final day = summary.day;
      final fresh = (await loadViewsOn(db, day))
          .where((v) => v.habit.id == widget.habitId).firstOrNull;
      if (!mounted) return;
      final hasTimer = summary.timed && (await db.getTimer(widget.habitId))?.day == dayKey(day);
      if (!mounted) return;
      if (fresh == null || hasTimer || day.isAfter(currentDay()) ||
          !fresh.isDueOn(day) || fresh.habit.healthMetric != 0 ||
          fresh.countToday != summary.amount || fresh.target != summary.target ||
          fresh.habit.taskType != summary.history.habit.taskType ||
          fresh.habit.stepSize != summary.history.habit.stepSize ||
          fresh.habit.limitMode != summary.limit) {
        _showMessage(strings.quickCheckUnavailable);
        return;
      }
      final amount = minutes == null
          ? fresh.amountAfterTap
          : minutes == clearLoggedTime ? 0 : fresh.countToday + minutes * 60;
      if (amount < 0 || amount > 0x7fffffff) {
        _showMessage(strings.quickCheckInvalidAmount);
        return;
      }
      await ref.read(habitActionsProvider).setAmount(fresh, day, amount);
      if (mounted) EmberHaptics.selection(context);
    } catch (_) {
      if (mounted) _showMessage(strings.saveFailed);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _onDayTap(HabitHistory history, DateTime day) async {
    final today = currentDay();
    if (_saving || history.habit.healthMetric != 0 || day.isAfter(today) ||
        day.isBefore(startOfDay(history.habit.createdAt)) ||
        hasEndedBefore(history.habit.endDate, day)) {
      return;
    }
    final actions = ref.read(habitActionsProvider);
    final current = history.amounts[dayKey(day)] ?? 0;
    final timed = history.habit.taskType == HabitTaskType.timed.index;
    if (timed) {
      final timer = await ref.read(databaseProvider).getTimer(history.habit.id);
      if (!mounted) return;
      if (timer?.day == dayKey(day)) {
        _showMessage(strings.quickCheckTimerActive);
        return;
      }
      final minutes = await showLogTimeDialog(
        context,
        habitName: history.habit.name,
        canClear: current > 0,
      );
      if (minutes == null || !mounted) return;
      await actions.setDayAmount(
        history.habit.id,
        day,
        minutes == clearLoggedTime ? 0 : current + minutes * 60,
      );
    } else {
      final done = current >= history.targetOn(day);
      await actions.setDayAmount(history.habit.id, day, done ? 0 : current + history.habit.stepSize);
    }
  }
}

class _StatsGrid extends StatelessWidget {
  const _StatsGrid({required this.history, required this.color});
  final HabitHistory history;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final stats = history.stats;
    final tiles = <(String, String, IconData)>[
      (strings.currentStreak, stats.currentStreak.longLabel, Icons.local_fire_department_rounded),
      (strings.bestStreak, stats.bestStreak.longLabel, Icons.emoji_events_rounded),
      (strings.completion, '${(stats.completionRate * 100).round()}%', Icons.pie_chart_rounded),
      (strings.totalDone, '${history.totalDone}', Icons.check_circle_rounded),
    ];
    return GridView(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: MediaQuery.textScalerOf(context).scale(14) > 21 ? 1 : 2,
        mainAxisSpacing: EmberSpace.md,
        crossAxisSpacing: EmberSpace.md,
        mainAxisExtent: 96 * (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1.0, 2.5),
      ),
      children: [
        for (final t in tiles)
          EmberSurface(
            padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(t.$1, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: EmberColors.textMuted)),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(t.$2, style: Theme.of(context).textTheme.titleLarge),
                      ),
                      if (t.$3 == Icons.pie_chart_rounded ||
                          (t.$3 == Icons.local_fire_department_rounded &&
                              stats.bestStreak.length > 0 &&
                              stats.currentStreak.unit == stats.bestStreak.unit)) ...[
                        const SizedBox(height: EmberSpace.xs),
                        InsightProgress(
                          value: t.$3 == Icons.pie_chart_rounded
                              ? stats.completionRate
                              : stats.currentStreak.length / stats.bestStreak.length,
                          color: color,
                          height: 4,
                          semanticLabel: t.$3 == Icons.pie_chart_rounded
                              ? strings.completion
                              : strings.streakBestComparison,
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(t.$3, color: color.withValues(alpha: .85), size: 22),
              ],
            ),
          ),
      ],
    );
  }
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.history,
    required this.range,
    required this.today,
    required this.color,
    required this.onRange,
  });

  final HabitHistory history;
  final _Range range;
  final DateTime today;
  final Color color;
  final ValueChanged<_Range> onRange;

  static String _days(int n) => n == 1 ? strings.dayLabel : strings.daysValue(n);

  @override
  Widget build(BuildContext context) {
    final List<double> values;
    final List<String> labels;
    final List<String> tooltips;
    final List<String> figures;
    final String summary;
    final String title;
    final double maxValue;
    final String axisTop;
    final String? axisMid;
    var every = 1;

    String percent(double v) => v >= 0.999 ? strings.done : '${(v * 100).round()}%';

    switch (range) {
      case _Range.week:
      case _Range.month:
        final n = range == _Range.week ? 7 : 30;
        final dates = [for (var i = n - 1; i >= 0; i--) addDays(today, -i)];
        values = history.habit.limitMode
            ? [for (final d in dates) history.doneDays.contains(dayKey(d)) ? 1.0 : 0.0]
            : dailyProgress(amounts: history.amounts, targetOf: history.targetOn, end: today, days: n);
        labels = [
          for (final d in dates) range == _Range.week ? DateFormat('E').format(d) : '${d.day}',
        ];
        tooltips = [
          for (var i = 0; i < n; i++)
            '${DateFormat(range == _Range.week ? 'EEE d MMM' : 'd MMM').format(dates[i])} · ${percent(values[i])}',
        ];
        figures = range == _Range.week
            ? [for (final v in values) v <= 0 ? '' : '${(v * 100).round()}%']
            : const <String>[];
        final done = values.where((v) => v >= 0.999).length;
        final average = (values.fold<double>(0, (a, b) => a + b) / n * 100).round();
        summary = strings.chartSummary(_days(done), n, average);
        title = strings.progressPerDay;
        maxValue = 1;
        axisTop = '100%';
        axisMid = '50%';
        every = range == _Range.week ? 1 : 5;
      case _Range.year:
        final counts = doneDaysPerMonth(doneDays: history.doneDays, end: today, months: 12);
        values = [for (final c in counts) c.toDouble()];
        final months = [for (var i = 11; i >= 0; i--) DateTime(today.year, today.month - i)];
        labels = [for (final m in months) DateFormat('MMM').format(m)];
        tooltips = [for (var i = 0; i < 12; i++) '${DateFormat('MMM yyyy').format(months[i])} · ${_days(counts[i])}'];
        figures = [for (final c in counts) c > 0 ? '$c' : ''];
        final top = counts.fold<int>(0, math.max);
        final nice = top <= 4 ? 4 : (top <= 8 ? 8 : (top <= 16 ? 16 : 31));
        maxValue = nice.toDouble();
        axisTop = '$nice';
        axisMid = '${nice ~/ 2}';
        final total = counts.fold<int>(0, (a, b) => a + b);
        summary = strings.yearSummary(_days(total));
        title = strings.daysDonePerMonth;
    }
    return EmberSurface(
      padding: const EdgeInsets.all(EmberSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            summary,
            key: const Key('chart-summary'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: EmberColors.textMuted),
          ),
          const SizedBox(height: 12),
          SegmentedButton<_Range>(
            segments: [
              ButtonSegment(value: _Range.week, label: Text(strings.weekLabel)),
              ButtonSegment(value: _Range.month, label: Text(strings.monthLabel)),
              ButtonSegment(value: _Range.year, label: Text(strings.yearLabel)),
            ],
            selected: {range},
            showSelectedIcon: false,
            onSelectionChanged: (s) => onRange(s.first),
          ),
          const SizedBox(height: 12),
          EmberBarChart(
            key: Key('chart-${range.name}'),
            values: values,
            labels: labels,
            maxValue: maxValue,
            color: color,
            labelEvery: every,
            axisTop: axisTop,
            axisMid: axisMid,
            valueTexts: figures,
            tooltips: tooltips,
            highlightLast: range != _Range.month,
            seriesId: (history.habit.id, today),
            emptyLabel: strings.chartInteractionHint,
          ),
        ],
      ),
    );
  }
}

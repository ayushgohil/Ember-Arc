import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/history.dart';
import '../../core/streak.dart';
import '../../core/timer.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';

/// Use the same historical goal, status and units as the calendar. In
/// particular, a limit is usage of a budget, not progress towards a reward.
class HabitDaySummary {
  const HabitDaySummary(this.history, this.day, {required this.through});

  final HabitHistory history;
  final DateTime day;
  final DateTime through;

  int get amount => history.amounts[dayKey(day)] ?? 0;
  int get target => history.targetOn(day);
  bool get limit => history.habit.limitMode;
  bool get timed => history.habit.taskType == HabitTaskType.timed.index;
  bool get available => state != DayState.beforeStart && state != DayState.future;
  bool get active => history.habit.archivedAt == null &&
      history.habit.pausedAt == null &&
      !hasEndedBefore(history.habit.endDate, currentDay());

  DayState get state {
    if (day.isAfter(through) && hasStartedBy(history.habit.createdAt, day)) {
      return DayState.future;
    }
    return dayStateFor(
      schedule: history.scheduleOn(day),
      amount: amount,
      target: target,
      day: day,
      today: currentDay(),
      start: history.habit.createdAt,
      limit: limit,
      protected: history.protectedDays.contains(dayKey(day)),
    );
  }

  String statusFor(DayState value) => switch (value) {
    DayState.done => limit ? strings.withinLimit : strings.completed,
    DayState.partial => strings.calendarPartial,
    DayState.missed => limit ? strings.overLimitLabel : strings.calendarMissed,
    DayState.protected => strings.streakProtected,
    DayState.notScheduled => strings.offDay,
    DayState.open => strings.toDo,
    DayState.none => strings.calendarNoLog,
    DayState.beforeStart => strings.calendarBeforeStart,
    DayState.future => hasEndedBefore(history.habit.endDate, day)
        ? strings.calendarAfterEnd
        : strings.calendarFuture,
  };

  String get status => statusFor(state);

  String amountLabel(int value) {
    if (timed) return formatClock(value);
    final unit = history.habit.unitLabel.trim();
    return unit.isEmpty ? '$value' : '$value $unit';
  }

  double get fraction => !available || target <= 0
      ? 0
      : (amount / target).clamp(0.0, 1.0).toDouble();

  String get progressLabel => !available
      ? '—'
      : limit
          ? strings.usedOf(amountLabel(amount), amountLabel(target))
          : '${timed ? formatClock(amount) : amount} / ${amountLabel(target)}';

  /// New quick actions follow the same eligibility as Home check-in.
  bool get canLog => available && active && history.habit.healthMetric == 0 &&
      !history.protectedDays.contains(dayKey(day)) &&
      history.scheduleOn(day).isDue(day);
}

/// A compact daily progress overview, reused in the menu and detail page.
class HabitDayProgressCard extends StatelessWidget {
  const HabitDayProgressCard({
    super.key,
    required this.summary,
    this.actions,
    this.compact = false,
  });

  final HabitDaySummary summary;
  final Widget? actions;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final theme = Theme.of(context).textTheme;
    final state = summary.state;
    final color = emberReadableForeground(
      summary.limit && state == DayState.missed
          ? colors.error
          : Color(summary.history.habit.colorValue),
      [colors.surface],
      minimum: 3,
    );
    final date = MaterialLocalizations.of(context).formatFullDate(summary.day);
    final isToday = dayKey(summary.day) == currentDayKey();
    final fraction = summary.fraction;
    final icon = switch (state) {
      DayState.protected => Icons.ac_unit_rounded,
      DayState.notScheduled => Icons.remove_rounded,
      DayState.done => summary.limit ? Icons.shield_outlined : Icons.check_rounded,
      DayState.missed => summary.limit ? Icons.warning_amber_rounded : Icons.close_rounded,
      _ => summary.timed ? Icons.schedule_rounded : Icons.flag_outlined,
    };

    Widget ring(double progress) => SizedBox.square(
      dimension: compact ? 58 : 78,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: progress,
            strokeWidth: compact ? 5 : 7,
            strokeCap: StrokeCap.round,
            backgroundColor: EmberColors.track,
            color: color,
          ),
          Center(child: Icon(icon, color: color, size: compact ? 23 : 30)),
        ],
      ),
    );

    final caption = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(isToday ? '${strings.today} · $date' : date,
            key: const Key('habit-day-date'), style: theme.labelMedium),
        const SizedBox(height: EmberSpace.xs),
        Text(summary.progressLabel,
            key: const Key('habit-day-progress'),
            style: compact ? theme.titleMedium : theme.headlineSmall),
        const SizedBox(height: EmberSpace.xs),
        Text(summary.status,
            key: const Key('habit-day-status'),
            style: theme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
      ],
    );
    final indicator = ExcludeSemantics(
      child: EmberMotion.reduced(context)
          ? ring(fraction)
          : TweenAnimationBuilder<double>(
              // Start at the saved amount. Only actual live changes animate.
              key: ValueKey((summary.history.habit.id, dayKey(summary.day), summary.target)),
              tween: Tween(begin: fraction, end: fraction),
              duration: EmberMotion.progress,
              curve: EmberMotion.curve,
              builder: (_, value, __) => ring(value),
            ),
    );

    return EmberSurface(
      key: const Key('habit-day-card'),
      padding: EdgeInsets.all(compact ? EmberSpace.md : EmberSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(builder: (context, constraints) {
            if (constraints.maxWidth < 210 || MediaQuery.textScalerOf(context).scale(14) > 23) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [indicator, const SizedBox(height: EmberSpace.sm), caption],
              );
            }
            return Row(children: [
              indicator,
              const SizedBox(width: EmberSpace.lg),
              Expanded(child: caption),
            ]);
          }),
          if (actions != null) ...[
            const SizedBox(height: EmberSpace.md),
            actions!,
          ],
        ],
      ),
    );
  }
}

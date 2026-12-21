import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/habit_icons.dart';
import '../../core/insights.dart';
import '../../core/streak.dart';
import '../../core/timer.dart';
import '../../data/database.dart';
import '../../theme/ember_theme.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';
import 'insight_progress.dart';

String goalLabel(DailyGoal? goal, Habit habit) {
  if (goal == null) return '—';
  final timed = habit.taskType == HabitTaskType.timed.index;
  final unit = habit.unitLabel.trim();
  final amount = timed
      ? '${formatClock(goal.amount)} / ${formatClock(goal.target)}'
      : '${goal.amount} / ${goal.target}${unit.isEmpty ? '' : ' $unit'}';
  if (goal.limit) return '$amount · ${goal.met ? strings.withinLimit : strings.overLimitLabel}';
  return amount;
}

/// Each column is one calendar week. Blank cells after the selected day are
/// outside the report. The outlined cells have no eligible goals.
class ActivityHeatmap extends StatelessWidget {
  const ActivityHeatmap({super.key, required this.report, required this.habits});
  final InsightReport report;
  final List<Habit> habits;

  Color _color(double strength) {
    if (strength <= 0) return EmberColors.track;
    final level = strength >= 1 ? 4 : (strength * 3).ceil();
    return Color.lerp(EmberColors.track, EmberColors.accentText, level / 4)!;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final label = text.labelSmall?.copyWith(color: EmberColors.textMuted);
    final days = report.days;
    final first = days.first.date;
    final start = DateFormat('d MMM').format(first);
    final end = DateFormat('d MMM').format(days.last.date);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.activityHeatmap, style: text.titleMedium),
        Text(strings.heatmapDates(start, end), style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
        const SizedBox(height: 14),
        LayoutBuilder(builder: (context, constraints) {
          const gutter = 34.0;
          final width = (constraints.maxWidth - gutter) / insightWeeks;
          final height = width.clamp(18.0, 34.0).toDouble();
          final monthStarts = <int>[
            for (var i = 1; i < insightWeeks; i++)
              if (days[i * 7].date.month != days[(i - 1) * 7].date.month) i,
          ];
          return Column(
            children: [
              SizedBox(
                height: 22,
                child: Stack(
                  children: [
                    for (final i in [if (monthStarts.isEmpty || monthStarts.first >= 2) 0, ...monthStarts])
                      if (i < insightWeeks - 1)
                        Positioned(
                          left: gutter + i * width,
                          width: width * 2,
                          child: FittedBox(
                            alignment: Alignment.centerLeft,
                            fit: BoxFit.scaleDown,
                            child: Text(DateFormat.MMM().format(days[i * 7].date), style: label),
                          ),
                        ),
                  ],
                ),
              ),
              for (var row = 0; row < 7; row++)
                SizedBox(
                  height: height,
                  child: Row(
                    children: [
                      SizedBox(
                        width: gutter,
                        child: row.isOdd ? null : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(weekdayShortNames[row], style: label),
                        ),
                      ),
                      for (var column = 0; column < insightWeeks; column++)
                        Expanded(child: _cell(context, column * 7 + row)),
                    ],
                  ),
                ),
            ],
          );
        }),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _swatch(null),
                const SizedBox(width: EmberSpace.xs),
                Flexible(child: Text(strings.noGoal, style: label)),
              ],
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _swatch(_color(0)),
                const SizedBox(width: EmberSpace.xs),
                Flexible(child: Text(strings.heatmapNoProgress, style: label)),
              ],
            ),
            Text(strings.less, style: label),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [for (var level = 1; level <= 4; level++) _swatch(Color.lerp(EmberColors.track, EmberColors.accentText, level / 4))],
            ),
            Text(strings.more, style: label),
          ],
        ),
        const SizedBox(height: EmberSpace.sm),
        Text(strings.heatmapScaleHint, style: label),
      ],
    );
  }

  Widget _swatch(Color? color) => Container(
        width: 12,
        height: 12,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
          border: color == null ? Border.all(color: EmberColors.textMuted.withValues(alpha: .65)) : null,
        ),
      );

  Widget _cell(BuildContext context, int index) {
    if (index >= report.days.length) return const SizedBox.shrink();
    final day = report.days[index];
    final empty = day.goals.isEmpty;
    final status = empty ? strings.noGoal : strings.dailyProgress(day.met, day.partial);
    final latest = index == report.days.length - 1;
    void openDay() {
      EmberHaptics.selection(context);
      showModalBottomSheet<void>(
        context: context,
        sheetAnimationStyle: EmberMotion.sheetStyle(context),
        useSafeArea: true,
        showDragHandle: true,
        backgroundColor: EmberColors.surfaceHigh,
        builder: (_) => _DaySheet(days: report.days, habits: habits, initialIndex: index),
      );
    }
    return Semantics(
      button: true,
      label: '${DateFormat.yMMMMEEEEd().format(day.date)}, $status',
      onTap: openDay,
      child: InkWell(
        key: Key('heat-${dayKey(day.date)}'),
        onTap: openDay,
        excludeFromSemantics: true,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.all(1.5),
          child: AnimatedContainer(
            duration: EmberMotion.duration(context, EmberMotion.standard),
            curve: EmberMotion.curve,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              color: empty ? null : _color(day.credit / report.peak),
              border: latest
                  ? Border.all(color: EmberColors.text, width: 1.5)
                  : empty
                      ? Border.all(color: EmberColors.textMuted.withValues(alpha: .65))
                      : null,
            ),
          ),
        ),
      ),
    );
  }
}

class _DaySheet extends StatefulWidget {
  const _DaySheet({required this.days, required this.habits, required this.initialIndex});
  final List<InsightDay> days;
  final List<Habit> habits;
  final int initialIndex;

  @override
  State<_DaySheet> createState() => _DaySheetState();
}

class _DaySheetState extends State<_DaySheet> {
  late int index = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final day = widget.days[index];
    final entries = widget.habits.where((h) => day.goals.containsKey(h.id)).toList();
    return SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              IconButton(
                tooltip: strings.previousDay,
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: index == 0 ? null : () => setState(() => index--),
              ),
              Expanded(
                child: Text(DateFormat.yMMMEd().format(day.date), textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium),
              ),
              IconButton(
                tooltip: strings.nextDay,
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: index == widget.days.length - 1 ? null : () => setState(() => index++),
              ),
            ],
          ),
          if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(EmberSpace.lg, 0, EmberSpace.lg, EmberSpace.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(strings.dailyProgress(day.met, day.partial),
                      style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: EmberSpace.sm),
                  InsightProgress(
                    value: day.met / day.goals.length,
                    partial: day.partial / day.goals.length,
                    height: 10,
                  ),
                ],
              ),
            ),
          if (entries.isEmpty)
            Padding(padding: const EdgeInsets.all(24), child: Text(strings.noGoalsOnThisDay))
          else
            Flexible(
              child: ListView.builder(
                key: ValueKey(day.date),
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: 12),
                itemCount: entries.length,
                itemBuilder: (context, i) {
                  final habit = entries[i];
                  final goal = day.goals[habit.id]!;
                  return ListTile(
                    leading: Icon(habitIconFor(habit.iconKey), color: Color(habit.colorValue)),
                    title: Text(habit.name),
                    subtitle: Text(goalLabel(goal, habit)),
                    trailing: goal.met
                        ? Icon(Icons.check_circle_rounded, color: EmberColors.glow, semanticLabel: strings.goalMet)
                        : Text(goal.limit ? strings.over : '${(goal.credit * 100).floor()}%'),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

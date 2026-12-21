import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/history.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import 'insight_progress.dart';
import 'habit_day_summary.dart';

DateTime _monthOf(DateTime day) => DateTime(day.year, day.month);

DayState _stateFor(HabitHistory history, DateTime day, DateTime through) =>
    HabitDaySummary(history, day, through: through).state;

bool _inactive(DayState state) =>
    state == DayState.beforeStart || state == DayState.future;

String _status(DayState state, HabitHistory history, DateTime day) =>
    HabitDaySummary(history, day, through: day).statusFor(state);

IconData? _marker(DayState state) => switch (state) {
      DayState.done => Icons.check_rounded,
      DayState.partial => Icons.timelapse_rounded,
      DayState.protected => Icons.ac_unit_rounded,
      DayState.missed => Icons.close_rounded,
      DayState.notScheduled => Icons.remove_rounded,
      DayState.open => Icons.circle_outlined,
      _ => null,
    };

String _amountLabel(HabitHistory history, int amount) =>
    HabitDaySummary(history, currentDay(), through: currentDay()).amountLabel(amount);

/// Quick logging still takes one tap. Review mode and long press provide a
/// separate, read-only path through history, including the goal in force then.
class HabitCalendar extends StatefulWidget {
  const HabitCalendar({
    super.key,
    required this.history,
    required this.month,
    required this.today,
    required this.color,
    required this.onMonthChanged,
    required this.onDayTap,
  });

  final HabitHistory history;
  final DateTime month;
  final DateTime today;
  final Color color;
  final ValueChanged<DateTime> onMonthChanged;
  final ValueChanged<DateTime> onDayTap;

  @override
  State<HabitCalendar> createState() => _HabitCalendarState();
}

class _HabitCalendarState extends State<HabitCalendar> {
  bool _review = false;
  bool _listView = false;

  void _inspect(DateTime day) {
    EmberHaptics.selection(context);
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      showDragHandle: true,
      sheetAnimationStyle: EmberMotion.sheetStyle(context),
      builder: (_) => _CalendarDaySheet(
        habitId: widget.history.habit.id,
        initialDay: day,
        through: widget.today,
      ),
    );
  }

  void _navigate(DateTime month) {
    EmberHaptics.selection(context);
    widget.onMonthChanged(month);
  }

  @override
  Widget build(BuildContext context) {
    final history = widget.history;
    final readOnly = history.habit.healthMetric != 0;
    final review = _review || readOnly;
    final month = _monthOf(widget.month);
    final latest = _monthOf(widget.today);
    final canGoBack = month.isAfter(_monthOf(history.habit.createdAt));
    final canGoForward = month.isBefore(latest);
    final grid = monthGrid(month);
    final states = {
      for (final day in grid.expand((week) => week).whereType<DateTime>())
        day: _stateFor(history, day, widget.today),
    };
    int count(DayState state) => states.values.where((s) => s == state).length;
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final labelStyle = theme.textTheme.labelMedium?.copyWith(color: EmberColors.textMuted);
    void tap(DateTime day) {
      if (review) {
        _inspect(day);
      } else {
        EmberHaptics.selection(context);
        widget.onDayTap(day);
      }
    }
    final controls = Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: EmberSpace.sm,
      runSpacing: EmberSpace.xs,
      children: [
        FilterChip(
          key: const Key('calendar-list-mode'),
          avatar: const Icon(Icons.view_list_rounded, size: 18),
          label: Text(strings.calendarListView),
          selected: _listView,
          onSelected: (value) {
            EmberHaptics.selection(context);
            setState(() => _listView = value);
          },
        ),
        FilterChip(
          key: const Key('calendar-review-mode'),
          avatar: const Icon(Icons.event_note_rounded, size: 18),
          label: Text(strings.calendarReviewDays),
          selected: review,
          onSelected: readOnly ? null : (value) {
            EmberHaptics.selection(context);
            setState(() => _review = value);
          },
        ),
        TextButton.icon(
          key: const Key('calendar-latest'),
          onPressed: canGoForward ? () => _navigate(latest) : null,
          icon: const Icon(Icons.today_rounded, size: 18),
          label: Text(strings.calendarLatestMonth),
        ),
      ],
    );

    return EmberSurface(
      padding: const EdgeInsets.all(EmberSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              IconButton(
                key: const Key('calendar-prev'),
                tooltip: strings.calendarPreviousMonth,
                onPressed: canGoBack ? () => _navigate(DateTime(month.year, month.month - 1)) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Expanded(
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    localizations.formatMonthYear(month),
                    key: const Key('calendar-month-title'),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                ),
              ),
              IconButton(
                key: const Key('calendar-next'),
                tooltip: strings.calendarNextMonth,
                onPressed: canGoForward ? () => _navigate(DateTime(month.year, month.month + 1)) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: EmberSpace.md,
            runSpacing: EmberSpace.xs,
            children: [
              _MonthCount(state: DayState.done, count: count(DayState.done), label: history.habit.limitMode
                  ? strings.calendarWithinCount(count(DayState.done))
                  : strings.doneCount(count(DayState.done)), color: widget.color),
              if (!history.habit.limitMode)
                _MonthCount(state: DayState.partial, count: count(DayState.partial),
                    label: strings.calendarPartialCount(count(DayState.partial)), color: widget.color),
              _MonthCount(state: DayState.missed, count: count(DayState.missed), label: history.habit.limitMode
                  ? strings.calendarOverCount(count(DayState.missed))
                  : strings.calendarMissedCount(count(DayState.missed)), color: widget.color),
              if (count(DayState.protected) > 0)
                _MonthCount(state: DayState.protected, count: count(DayState.protected),
                    label: strings.calendarProtectedCount(count(DayState.protected)), color: widget.color),
            ],
          ),
          const SizedBox(height: EmberSpace.md),
          controls,
          Text(
            review ? strings.calendarReviewHint : strings.calendarQuickLogHint,
            style: theme.textTheme.bodySmall,
          ),
          const SizedBox(height: EmberSpace.sm),
          if (!_listView) ...[
            Row(
              children: [
                for (final name in strings.dayInitials)
                  Expanded(
                    child: Center(child: Text(name, style: theme.textTheme.labelSmall)),
                  ),
              ],
            ),
            const SizedBox(height: EmberSpace.xs),
          ],
          // The list and grid use identical day states and actions. List rows
          // provide a full-width alternative to the seven small calendar cells.
          TweenAnimationBuilder<double>(
            key: ValueKey((month, _listView)),
            tween: Tween(begin: 0, end: 1),
            duration: EmberMotion.duration(context, EmberMotion.standard),
            curve: EmberMotion.curve,
            builder: (_, opacity, child) => Opacity(opacity: opacity, child: child),
            child: _listView
                ? Column(
                    children: [
                      for (final day in states.keys.where((day) => !_inactive(states[day]!)))
                        _DayListRow(
                          day: day,
                          summary: HabitDaySummary(history, day, through: widget.today),
                          color: widget.color,
                          review: review,
                          onTap: () => tap(day),
                          onInspect: () => _inspect(day),
                        ),
                    ],
                  )
                : Column(
                    children: [
                      for (final week in grid)
                        Row(
                          children: [
                            for (final day in week)
                              Expanded(
                                child: day == null
                                    ? const SizedBox(height: 48)
                                    : _DayCell(
                                        day: day,
                                        state: states[day]!,
                                        status: _status(states[day]!, history, day),
                                        isToday: day == currentDay(),
                                        color: widget.color,
                                        review: review,
                                        onTap: () => tap(day),
                                        onInspect: () => _inspect(day),
                                      ),
                              ),
                          ],
                        ),
                    ],
                  ),
          ),
          const SizedBox(height: EmberSpace.sm),
          Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: EmberSpace.sm,
            runSpacing: EmberSpace.xs,
            children: [
              if (states.containsValue(DayState.notScheduled))
                _LegendItem(icon: Icons.remove_rounded, label: strings.offDay),
              if (states.containsValue(DayState.open))
                _LegendItem(icon: Icons.circle_outlined, label: strings.toDo),
              if (states.containsValue(DayState.none))
                _LegendItem(label: strings.calendarNoLog),
              if (!_listView && month == _monthOf(currentDay()))
                _LegendItem(icon: Icons.crop_square_rounded, label: strings.today),
              if (!_listView && states.values.any(_inactive))
                Text(strings.calendarUnavailableHint, style: labelStyle, textAlign: TextAlign.center),
            ],
          ),
        ],
      ),
    );
  }
}

Color _markerColor(DayState state, Color habitColor) => switch (state) {
      DayState.done || DayState.partial => emberReadableForeground(habitColor, [EmberColors.surface]),
      DayState.protected => EmberColors.glow,
      _ => EmberColors.textMuted,
    };

class _MonthCount extends StatelessWidget {
  const _MonthCount({required this.state, required this.count, required this.label, required this.color});
  final DayState state;
  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(_marker(state), size: 15, color: count == 0 ? EmberColors.textMuted : _markerColor(state, color)),
          const SizedBox(width: EmberSpace.xs),
          Flexible(child: Text(label, style: Theme.of(context).textTheme.labelMedium)),
        ],
      );
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({this.icon, required this.label});
  final IconData? icon;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: EmberColors.textMuted),
            const SizedBox(width: 2),
          ],
          Flexible(child: Text(label, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: EmberColors.textMuted))),
        ],
      );
}

class _DayListRow extends StatelessWidget {
  const _DayListRow({
    required this.day,
    required this.summary,
    required this.color,
    required this.review,
    required this.onTap,
    required this.onInspect,
  });

  final DateTime day;
  final HabitDaySummary summary;
  final Color color;
  final bool review;
  final VoidCallback onTap;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final formatted = MaterialLocalizations.of(context).formatFullDate(day);
    final date = day == currentDay() ? '${strings.today} · $formatted' : formatted;
    final status = '${summary.status} · ${summary.progressLabel}';
    return Semantics(
      button: true,
      label: '$date · $status',
      hint: review ? strings.calendarReviewHint : strings.calendarQuickLogHint,
      onTap: onTap,
      onLongPress: onInspect,
      excludeSemantics: true,
      child: ListTile(
        key: Key('day-${dayKey(day)}'),
        minTileHeight: 56,
        contentPadding: const EdgeInsets.symmetric(horizontal: EmberSpace.sm),
        leading: Icon(_marker(summary.state) ?? Icons.event_outlined,
            color: _markerColor(summary.state, color)),
        title: Text(date),
        subtitle: Text(status),
        trailing: Icon(review ? Icons.chevron_right_rounded : Icons.edit_calendar_outlined),
        onTap: onTap,
        onLongPress: onInspect,
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.state,
    required this.status,
    required this.isToday,
    required this.color,
    required this.review,
    required this.onTap,
    required this.onInspect,
  });

  final DateTime day;
  final DayState state;
  final String status;
  final bool isToday;
  final Color color;
  final bool review;
  final VoidCallback onTap;
  final VoidCallback onInspect;

  @override
  Widget build(BuildContext context) {
    final inactive = _inactive(state);
    final surface = EmberColors.surface;
    final fill = switch (state) {
      DayState.done => color,
      DayState.partial => Color.alphaBlend(color.withValues(alpha: .27), surface),
      DayState.protected => Color.alphaBlend(EmberColors.glow.withValues(alpha: .13), surface),
      DayState.missed => EmberColors.surfaceHigh,
      _ => surface,
    };
    final foreground = inactive
        ? EmberColors.textMuted.withValues(alpha: .55)
        : emberReadableForeground(state == DayState.done ? EmberColors.onEmber : EmberColors.text, [fill]);
    final outline = emberReadableForeground(color, [fill, surface], minimum: 3);
    final marker = _marker(state);
    final date = MaterialLocalizations.of(context).formatFullDate(day);

    return Semantics(
      button: !inactive,
      enabled: !inactive,
      label: '$date, $status${isToday ? ', ${strings.today}' : ''}',
      hint: inactive ? null : review ? strings.calendarReviewHint : strings.calendarQuickLogHint,
      onTap: inactive ? null : onTap,
      onLongPress: inactive ? null : onInspect,
      child: ExcludeSemantics(
        child: InkWell(
          key: Key('day-${dayKey(day)}'),
          borderRadius: EmberRadius.controlBorder,
          onTap: inactive ? null : onTap,
          onLongPress: inactive ? null : onInspect,
          enableFeedback: false,
          child: SizedBox(
            height: 48,
            child: Padding(
              padding: const EdgeInsets.all(2),
              child: AnimatedContainer(
                duration: EmberMotion.duration(context, EmberMotion.quick),
                curve: EmberMotion.curve,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(10),
                  border: isToday ? Border.all(color: outline, width: 2) : null,
                ),
                padding: const EdgeInsets.all(2),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${day.day}', style: TextStyle(color: foreground, fontWeight: state == DayState.done ? FontWeight.w700 : FontWeight.w500)),
                        if (marker != null)
                          Icon(marker, size: 12, color: foreground)
                        else
                          const SizedBox(height: 12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CalendarDaySheet extends ConsumerStatefulWidget {
  const _CalendarDaySheet({required this.habitId, required this.initialDay, required this.through});
  final int habitId;
  final DateTime initialDay;
  final DateTime through;

  @override
  ConsumerState<_CalendarDaySheet> createState() => _CalendarDaySheetState();
}

class _CalendarDaySheetState extends ConsumerState<_CalendarDaySheet> {
  late DateTime _day = widget.initialDay;

  void _move(int delta) {
    EmberHaptics.selection(context);
    setState(() => _day = addDays(_day, delta));
  }

  @override
  Widget build(BuildContext context) {
    final history = ref.watch(habitHistoryProvider(widget.habitId));
    final theme = Theme.of(context);
    if (history == null) {
      return SafeArea(child: Padding(
        padding: EmberSpace.cardPadding,
        child: Text(strings.couldNotLoadHabitHistory),
      ));
    }
    final amount = history.amounts[dayKey(_day)] ?? 0;
    final target = history.targetOn(_day);
    final state = _stateFor(history, _day, widget.through);
    final status = _status(state, history, _day);
    final color = Color(history.habit.colorValue);
    final note = ref.watch(allNotesProvider).valueOrNull
        ?.where((n) => n.day == dayKey(_day)).firstOrNull;
    final date = MaterialLocalizations.of(context).formatFullDate(_day);
    final limit = history.habit.limitMode;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(EmberSpace.lg, 0, EmberSpace.lg, EmberSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  key: const Key('calendar-detail-prev'),
                  tooltip: strings.previousDay,
                  onPressed: _day.isAfter(startOfDay(history.habit.createdAt)) ? () => _move(-1) : null,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                Expanded(
                  child: Semantics(
                    header: true,
                    liveRegion: true,
                    child: Text(date, key: const Key('calendar-detail-date'), style: theme.textTheme.titleMedium, textAlign: TextAlign.center),
                  ),
                ),
                IconButton(
                  key: const Key('calendar-detail-next'),
                  tooltip: strings.nextDay,
                  onPressed: _day.isBefore(widget.through) ? () => _move(1) : null,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: EmberSpace.md),
            EmberSurface(
              raised: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(history.habit.name, style: theme.textTheme.titleMedium),
                  const SizedBox(height: EmberSpace.xs),
                  Row(
                    children: [
                      if (_marker(state) != null) ...[
                        Icon(_marker(state), color: _markerColor(state, color), size: 18),
                        const SizedBox(width: EmberSpace.xs),
                      ],
                      Expanded(child: Text(status, key: const Key('calendar-detail-status'), style: theme.textTheme.titleSmall)),
                    ],
                  ),
                  const SizedBox(height: EmberSpace.lg),
                  _DetailValue(label: strings.calendarLogged, value: _amountLabel(history, amount), valueKey: const Key('calendar-detail-amount')),
                  const SizedBox(height: EmberSpace.sm),
                  _DetailValue(label: limit ? strings.calendarDailyLimit : strings.calendarGoalThatDay,
                      value: _amountLabel(history, target), valueKey: const Key('calendar-detail-target')),
                  if (!limit && target > 0) ...[
                    const SizedBox(height: EmberSpace.md),
                    InsightProgress(
                      key: ValueKey(_day),
                      value: amount / target,
                      color: color,
                      semanticLabel: strings.completion,
                    ),
                  ],
                  const SizedBox(height: EmberSpace.md),
                  Text(strings.schedule, style: theme.textTheme.labelMedium),
                  Text(history.scheduleOn(_day).describe(), key: const Key('calendar-detail-schedule'), style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            if (note != null && note.note.trim().isNotEmpty) ...[
              const SizedBox(height: EmberSpace.md),
              Text(strings.dayNote, style: theme.textTheme.titleSmall),
              const SizedBox(height: EmberSpace.xs),
              Text(note.note, key: const Key('calendar-detail-note')),
            ],
            const SizedBox(height: EmberSpace.md),
            Text(strings.calendarReadOnlyHint, style: theme.textTheme.bodySmall),
            const SizedBox(height: EmberSpace.sm),
            OutlinedButton(onPressed: () => Navigator.of(context).pop(), child: Text(strings.close)),
          ],
        ),
      ),
    );
  }
}

class _DetailValue extends StatelessWidget {
  const _DetailValue({required this.label, required this.value, required this.valueKey});
  final String label;
  final String value;
  final Key valueKey;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          Text(value, key: valueKey, style: Theme.of(context).textTheme.titleLarge),
        ],
      );
}

/// What the card-style home-screen widgets show about one habit, worked out
/// from its history. Pure data, so it can be tested without drawing anything.
library;

import '../l10n/strings.dart';
import '../core/day.dart';
import '../core/history.dart';
import '../core/streak.dart';
import '../core/timer.dart';
import '../data/providers.dart';

/// The kinds of card widget, in the order they are offered.
enum CardKind { streak, ring, week, trend, month, grid }

/// One day in the month calendar.
enum DotState { done, missed, today, upcoming, off, partial, protected, unavailable, noLog }

List<String> get _months => [strings.jan, strings.feb, strings.mar, strings.apr, strings.may, strings.jun, strings.jul, strings.aug, strings.sep, strings.oct, strings.nov, strings.dec];

/// Days shown on the trend chart.
const trendDays = 30;

class CardHabit {
  const CardHabit({
    required this.id,
    required this.name,
    required this.iconKey,
    required this.colorValue,
    required this.progress,
    required this.done,
    required this.tappable,
    required this.streakLength,
    required this.streakNoun,
    required this.countText,
    required this.week,
    required this.trend,
    required this.trendFrom,
    required this.month,
    required this.weekdayIndex,
    required this.monthLabel,
    required this.monthTodayIndex,
    required this.status,
    required this.limit,
  });

  final int id;
  final String name;
  final String iconKey;
  final int colorValue;

  /// Today's progress from 0 to 1, and whether the day is done.
  final double progress;
  final bool done;

  /// Whether tapping the widget can log the habit without opening the app.
  final bool tappable;

  final int streakLength;

  /// "day", "week", ... the unit the streak is counted in.
  final String streakNoun;

  /// "750/2000", or empty for a plain habit.
  final String countText;

  /// Monday to Sunday of this week: the share of the goal reached, or null for
  /// ineligible days (before start, off, protected or future).
  final List<double?> week;

  /// The last [trendDays] days ending today, with null gaps for ineligible days.
  final List<double?> trend;

  /// Label for the first day of [trend], like "22 Oct 26".
  final String trendFrom;

  /// This month laid out in Monday-first weeks. Null cells are outside the month.
  final List<DotState?> month;
  final int weekdayIndex;
  final String monthLabel;
  final int monthTodayIndex;
  final String status;
  final bool limit;

  int get weekDone => week.where((share) => share == 1).length;
  int get trendDone => trend.where((share) => share == 1).length;
  int get monthDone => month.where((state) => state == DotState.done).length;

  String get streakLabel => strings.streakUnit(streakNoun, streakLength);
  String get everydaySummary => [status, if (countText.isNotEmpty) countText].join(' · ');

  /// Android uses this text for accessibility instead of exposing a silent bitmap.
  String description(CardKind kind) => switch (kind) {
        CardKind.streak => '${strings.currentStreak} · $streakLength $streakLabel',
        CardKind.ring => everydaySummary,
        CardKind.week => '${strings.weekLabel} · ${strings.doneCount(weekDone)}',
        CardKind.trend => '${strings.widgetLast30Days} · ${strings.doneCount(trendDone)}',
        CardKind.month => '$monthLabel · ${strings.doneCount(monthDone)}',
        CardKind.grid => everydaySummary,
      };

  /// Everything that changes what is drawn, so a redraw can be skipped when it is the same.
  String get fingerprint => [
        id, name, iconKey, colorValue, progress.toStringAsFixed(3), done, tappable, streakLength, streakNoun,
        countText, week.map((v) => v?.toStringAsFixed(2) ?? '-').join(','),
        trend.map((v) => v?.toStringAsFixed(2) ?? '-').join(','), trendFrom, month.map((s) => s?.index ?? -1).join(','),
        weekdayIndex, monthLabel, monthTodayIndex, status, limit,
      ].join('|');
}

String _dayLabel(DateTime d) => '${d.day} ${_months[d.month - 1]} ${(d.year % 100).toString().padLeft(2, '0')}';

CardHabit buildCardHabit(HabitView view, HabitHistory history, DateTime today) {
  final habit = view.habit;
  final amounts = history.amounts;

  DayState stateOn(DateTime day) => dayStateFor(
        schedule: history.scheduleOn(day),
        amount: amounts[dayKey(day)] ?? 0,
        target: history.targetOn(day),
        day: day,
        today: today,
        start: habit.createdAt,
        limit: habit.limitMode,
        protected: history.protectedDays.contains(dayKey(day)),
      );

  double? share(DateTime day) {
    final state = stateOn(day);
    if (state == DayState.beforeStart || state == DayState.future ||
        state == DayState.protected || state == DayState.notScheduled) {
      return null;
    }
    if (habit.limitMode) return state == DayState.done ? 1.0 : 0.0;
    final target = history.targetOn(day);
    if (target <= 0) return 0.0;
    return ((amounts[dayKey(day)] ?? 0) / target).clamp(0.0, 1.0).toDouble();
  }

  final monday = startOfWeek(today);
  final week = <double?>[
    for (var i = 0; i < 7; i++) share(addDays(monday, i)),
  ];
  final from = addDays(today, -(trendDays - 1));
  final trend = [for (var i = 0; i < trendDays; i++) share(addDays(from, i))];

  final first = DateTime(today.year, today.month);
  final lead = first.weekday - 1;
  final cells = [
    for (final day in monthGrid(today).expand((week) => week))
      if (day == null) null else switch (stateOn(day)) {
        DayState.done => DotState.done,
        DayState.partial => DotState.partial,
        DayState.protected => DotState.protected,
        DayState.beforeStart => DotState.unavailable,
        DayState.future => DotState.upcoming,
        DayState.notScheduled => DotState.off,
        DayState.open => DotState.today,
        DayState.none => DotState.noLog,
        DayState.missed => DotState.missed,
      },
  ];

  final timed = habit.taskType == HabitTaskType.timed.index;
  final String countText;
  if (habit.limitMode) {
    countText = strings.usedOf(formatClock(view.countToday), formatClock(view.target));
  } else if (timed) {
    countText = '${formatClock(view.countToday)} / ${formatClock(view.target)}';
  } else if (view.target > 1) {
    final unit = habit.unitLabel.trim();
    countText = unit.isEmpty ? '${view.countToday}/${view.target}' : '${view.countToday}/${view.target} $unit';
  } else {
    countText = '';
  }

  return CardHabit(
    id: habit.id,
    name: habit.name,
    iconKey: habit.iconKey,
    colorValue: habit.colorValue,
    progress: view.progress,
    done: view.isDone,
    tappable: !timed && !habit.limitMode && habit.healthMetric == 0 && !view.isDone && view.isDueOn(today),
    streakLength: view.streak.length,
    streakNoun: switch (view.streak.unit) {
      StreakUnit.days => strings.day,
      StreakUnit.weeks => strings.week,
      StreakUnit.fortnights => strings.fortnight,
      StreakUnit.months => strings.month,
      StreakUnit.years => strings.year,
    },
    countText: countText,
    week: week,
    trend: trend,
    trendFrom: _dayLabel(from),
    month: cells,
    weekdayIndex: today.weekday - 1,
    monthLabel: '${_months[today.month - 1]} ${today.year}',
    monthTodayIndex: lead + today.day - 1,
    status: view.isProtected && !view.isDone
        ? strings.streakProtected
        : habit.limitMode
            ? view.isDone ? strings.withinLimit : strings.overLimitLabel
            : view.isDone ? strings.completed
                : !view.isDueOn(today) ? strings.offDay
                    : view.countToday > 0 ? strings.calendarPartial : strings.toDo,
    limit: habit.limitMode,
  );
}

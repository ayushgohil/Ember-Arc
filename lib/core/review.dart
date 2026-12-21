import 'analytics.dart';
import 'day.dart';
import 'goals.dart';
import 'streak.dart';

enum ReviewMode { daily, weekly }

enum ReviewOutcome { completed, partial, pending, missed, overLimit, protected, flexible, offDay }

/// The selected real calendar day, or Monday through the selected week's
/// Sunday (capped to today). Never creates results for future dates.
class ReviewWindow {
  ReviewWindow(DateTime selected, DateTime today, ReviewMode mode)
      : today = startOfDay(today),
        selected = startOfDay(selected).isAfter(startOfDay(today))
            ? startOfDay(today)
            : startOfDay(selected),
        mode = mode;

  final DateTime today;
  final DateTime selected;
  final ReviewMode mode;
  DateTime get start => mode == ReviewMode.daily ? selected : startOfWeek(selected);
  DateTime get calendarEnd => mode == ReviewMode.daily ? selected : addDays(start, 6);
  DateTime get end => calendarEnd.isAfter(today) ? today : calendarEnd;
  bool get isCurrent => calendarEnd.compareTo(today) >= 0;
  AnalyticsRange get range => AnalyticsRange(start, end);
  List<DateTime> get dates => [
    for (var d = start; !d.isAfter(end); d = addDays(d, 1)) d,
  ];
}

/// A review is a read-only projection of the stored goal effective on this
/// date. Flexible quota periods have no daily deadline; the weekly score uses
/// the existing closed-period analytics engine rather than treating these
/// entries as daily failures.
class ReviewEntry {
  const ReviewEntry({
    required this.habitId,
    required this.amount,
    required this.target,
    required this.limit,
    required this.schedule,
    required this.outcome,
  });
  final int habitId;
  final int amount;
  final int target;
  final bool limit;
  final Schedule schedule;
  final ReviewOutcome outcome;

  bool get fixed => schedule.type == ScheduleType.daily || schedule.type == ScheduleType.weekdays;
  bool get dailyGoal => fixed && outcome != ReviewOutcome.offDay && outcome != ReviewOutcome.protected;
  bool get met => outcome == ReviewOutcome.completed;
  bool get logged => amount > 0;
}

ReviewEntry? reviewEntryOn(AnalyticsHabit habit, DateTime day, DateTime today) {
  day = startOfDay(day);
  today = startOfDay(today);
  if (day.isAfter(today) || !hasStartedBy(habit.start, day) ||
      hasEndedBefore(habit.end, day)) {
    return null;
  }
  final goal = habit.timeline.at(day);
  if (goal.target <= 0) return null;
  final schedule = goal.schedule;
  final key = dayKey(day);
  final amount = habit.amounts[key] ?? 0;
  final fixed = schedule.type == ScheduleType.daily || schedule.type == ScheduleType.weekdays;
  final met = meetsGoal(amount, goal.target, limit: habit.limit);
  final protection = habit.protectedDays.contains(key);
  final ReviewOutcome outcome;
  if (schedule.type == ScheduleType.weekdays && !schedule.isDue(day)) {
    outcome = ReviewOutcome.offDay;
  } else if (protection && (amount == 0 || !met)) {
    outcome = ReviewOutcome.protected;
  } else if (met) {
    outcome = ReviewOutcome.completed;
  } else if (habit.limit) {
    outcome = ReviewOutcome.overLimit;
  } else if (amount > 0) {
    outcome = ReviewOutcome.partial;
  } else if (!fixed) {
    outcome = ReviewOutcome.flexible;
  } else {
    outcome = day == today ? ReviewOutcome.pending : ReviewOutcome.missed;
  }
  return ReviewEntry(habitId: habit.id, amount: amount, target: goal.target,
      limit: habit.limit, schedule: schedule, outcome: outcome);
}

class ReviewDay {
  ReviewDay(this.date, Iterable<ReviewEntry> entries) : entries = List.unmodifiable(entries);
  final DateTime date;
  final List<ReviewEntry> entries;
  int get dailyTotal => entries.where((e) => e.dailyGoal).length;
  int get dailyMet => entries.where((e) => e.dailyGoal && e.met).length;
  int get logged => entries.where((e) => e.logged).length;
  int count(ReviewOutcome outcome) => entries.where((e) => e.outcome == outcome).length;
  double? get dailyRate => dailyTotal == 0 ? null : dailyMet / dailyTotal;
}

class ReviewHabit {
  const ReviewHabit({required this.habitId, required this.loggedDays,
    required this.metDays, required this.closed});
  final int habitId;
  final int loggedDays;
  final int metDays;
  final AnalyticsTotals closed;
}

class ReviewSnapshot {
  ReviewSnapshot({required this.window, required Iterable<AnalyticsHabit> habits}) {
    final inputs = habits.where((h) => h.overlaps(window.range)).toList();
    days = [
      for (final date in window.dates)
        ReviewDay(date, [
          for (final habit in inputs)
            if (reviewEntryOn(habit, date, window.today) case final entry?) entry,
        ]),
    ];
    final current = AnalyticsReport(range: window.range, habits: inputs, today: window.today);
    // Compare the same elapsed, closed weekdays of the previous calendar
    // week. On Monday (or on today's daily review) there may be no closed
    // days at all. Never compare today's open day against a closed one.
    final compareEnd = window.end == window.today ? addDays(window.end, -1) : window.end;
    final offset = window.mode == ReviewMode.weekly ? -7 : -1;
    final previous = compareEnd.isBefore(window.start) ? null : AnalyticsReport(
      range: AnalyticsRange(addDays(window.start, offset), addDays(compareEnd, offset)),
      habits: inputs,
      today: window.today,
    );
    final comparable = inputs.where((h) =>
        current.summary([h.id]).current.total > 0 &&
        (previous?.summary([h.id]).current.total ?? 0) > 0).map((h) => h.id).toList();
    closed = AnalyticsSummary(
      current: current.summary().current,
      previous: previous?.summary().current ?? AnalyticsTotals(const []),
      comparableCurrent: current.summary(comparable).current,
      comparablePrevious: previous?.summary(comparable).current ?? AnalyticsTotals(const []),
    );
    habitSummaries = [
      for (final habit in inputs)
        if (days.any((d) => d.entries.any((e) => e.habitId == habit.id)))
          ReviewHabit(
            habitId: habit.id,
            loggedDays: days.where((d) => d.entries.any((e) => e.habitId == habit.id && e.logged)).length,
            metDays: days.where((d) => d.entries.any((e) => e.habitId == habit.id && e.met)).length,
            closed: current.summary([habit.id]).current,
          ),
    ];
  }

  final ReviewWindow window;
  late final List<ReviewDay> days;
  late final AnalyticsSummary closed;
  late final List<ReviewHabit> habitSummaries;
  int get activeDays => days.where((d) => d.logged > 0).length;
  int get logs => days.fold(0, (sum, day) => sum + day.logged);
}

import 'day.dart';
import 'goals.dart';
import 'protected_days.dart';
import 'streak.dart';

/// Inclusive local calendar dates. The comparison window immediately precedes
/// this range and has the same number of calendar days, including across DST.
class AnalyticsRange {
  AnalyticsRange(DateTime start, DateTime end)
      : start = startOfDay(start), end = startOfDay(end) {
    if (this.start.isAfter(this.end)) throw ArgumentError('Invalid date range');
  }

  factory AnalyticsRange.ending(DateTime end, int days) =>
      AnalyticsRange(addDays(end, 1 - days), end);

  final DateTime start;
  final DateTime end;
  int get length => daysBetween(start, end) + 1;
  AnalyticsRange get previous => AnalyticsRange.ending(addDays(start, -1), length);
}

/// A saved habit's active date bounds and versioned goals. The data layer
/// supplies the applicable end date, including pause/archive cutoffs.
class AnalyticsHabit {
  const AnalyticsHabit({
    required this.id,
    required this.start,
    required this.end,
    required this.timeline,
    required this.amounts,
    required this.limit,
    this.protectedDays = const ProtectedDays(),
  });

  final int id;
  final DateTime start;
  final DateTime? end;
  final GoalTimeline timeline;
  final Map<String, int> amounts;
  final bool limit;
  final ProtectedDays protectedDays;

  bool overlaps(AnalyticsRange range) =>
      hasStartedBy(start, range.end) && !hasEndedBefore(end, range.start) &&
      (end == null || hasStartedBy(start, end!));
}

enum PeriodOutcome { completed, partial, missed }

class ScoredPeriod {
  const ScoredPeriod({required this.end, required this.outcome, required this.fixedDaily});

  final DateTime end;
  final PeriodOutcome outcome;

  /// Only daily and fixed-weekday schedules have a weekday obligation.
  final bool fixedDaily;
}

/// Count only finished, whole schedule periods within both the selected
/// range and the habit's active dates. A partial boundary window or a change
/// of schedule within a quota period is omitted rather than scored as a miss.
/// Amount-target changes inside an otherwise unchanged period use each day's
/// own target. Today remains open until the next Ember day starts.
List<ScoredPeriod> scorePeriods(AnalyticsHabit habit, AnalyticsRange range, DateTime today) {
  final first = startOfDay(habit.start).isAfter(range.start) ? startOfDay(habit.start) : range.start;
  final yesterday = addDays(startOfDay(today), -1);
  var last = range.end.isBefore(yesterday) ? range.end : yesterday;
  if (habit.end != null && startOfDay(habit.end!).isBefore(last)) {
    last = startOfDay(habit.end!);
  }
  final results = <ScoredPeriod>[];
  for (var day = first; !day.isAfter(last); day = addDays(day, 1)) {
    final schedule = habit.timeline.scheduleOn(day);
    if (schedule.type == ScheduleType.weekdays && !schedule.isDue(day)) continue;
    final period = schedulePeriodFor(schedule, day);
    if (period.start != day || period.end.isAfter(last)) continue;
    var met = 0;
    var excused = 0;
    var hasProgress = false;
    var compatible = true;
    for (var date = period.start; !date.isAfter(period.end); date = addDays(date, 1)) {
      final goal = habit.timeline.at(date);
      final dailySchedule = goal.schedule;
      final dailyPeriod = schedulePeriodFor(dailySchedule, date);
      if (dailySchedule.type != schedule.type || dailySchedule.target != schedule.target ||
          dailyPeriod.start != period.start || dailyPeriod.end != period.end ||
          goal.target <= 0) {
        compatible = false;
        break;
      }
      if (dailySchedule.type != ScheduleType.everyNDays && !dailySchedule.isDue(date)) continue;
      final key = dayKey(date);
      final amount = habit.amounts[key] ?? 0;
      final protected = habit.protectedDays.contains(key);
      // Even for limit habits, an empty protected day does not invent a win.
      if (!(protected && amount == 0) && meetsGoal(amount, goal.target, limit: habit.limit)) {
        met++;
        hasProgress = true;
      } else if (protected) {
        excused++;
      } else if (!habit.limit && amount > 0) {
        hasProgress = true;
      }
    }
    if (!compatible) continue;
    // A real completed quota counts. A protected quota which otherwise would
    // have missed is excluded only if protected dates cover its shortfall.
    if (met >= schedule.target || met + excused < schedule.target) {
      results.add(ScoredPeriod(
        end: period.end,
        outcome: met >= schedule.target ? PeriodOutcome.completed
            : hasProgress ? PeriodOutcome.partial : PeriodOutcome.missed,
        fixedDaily: schedule.type == ScheduleType.daily || schedule.type == ScheduleType.weekdays,
      ));
    }
    day = period.end;
  }
  return results;
}

class AnalyticsTotals {
  factory AnalyticsTotals(Iterable<ScoredPeriod> periods) {
    var completed = 0;
    var partial = 0;
    var missed = 0;
    for (final period in periods) {
      switch (period.outcome) {
        case PeriodOutcome.completed:
          completed++;
        case PeriodOutcome.partial:
          partial++;
        case PeriodOutcome.missed:
          missed++;
      }
    }
    return AnalyticsTotals._(completed, partial, missed);
  }

  const AnalyticsTotals._(this.completed, this.partial, this.missed);
  final int completed;
  final int partial;
  final int missed;
  int get total => completed + partial + missed;
  double? get rate => total == 0 ? null : completed / total;
  int? get percent => rate == null ? null : (rate! * 100).round();
}

class AnalyticsSummary {
  AnalyticsSummary({
    required this.current,
    required this.previous,
    required this.comparableCurrent,
    required this.comparablePrevious,
  });

  final AnalyticsTotals current;
  final AnalyticsTotals previous;
  final AnalyticsTotals comparableCurrent;
  final AnalyticsTotals comparablePrevious;

  /// Compare only habits with a scored period in both windows, to avoid
  /// mistaking newly added or recently ended habits for a change in behaviour.
  int? get changePoints {
    final now = comparableCurrent.rate;
    final before = comparablePrevious.rate;
    return now == null || before == null ? null : ((now - before) * 100).round();
  }
}

class AnalyticsReport {
  AnalyticsReport({required this.range, required Iterable<AnalyticsHabit> habits, required DateTime today}) {
    for (final habit in habits) {
      _current[habit.id] = scorePeriods(habit, range, today);
      _previous[habit.id] = scorePeriods(habit, range.previous, today);
    }
  }

  final AnalyticsRange range;
  final _current = <int, List<ScoredPeriod>>{};
  final _previous = <int, List<ScoredPeriod>>{};

  Iterable<ScoredPeriod> _entries(Map<int, List<ScoredPeriod>> source, Iterable<int> ids) sync* {
    for (final id in ids) {
      yield* source[id] ?? const [];
    }
  }

  AnalyticsSummary summary([Iterable<int>? habitIds]) {
    final ids = (habitIds ?? _current.keys).toSet();
    final shared = ids.where((id) => (_current[id]?.isNotEmpty ?? false) && (_previous[id]?.isNotEmpty ?? false));
    return AnalyticsSummary(
      current: AnalyticsTotals(_entries(_current, ids)),
      previous: AnalyticsTotals(_entries(_previous, ids)),
      comparableCurrent: AnalyticsTotals(_entries(_current, shared)),
      comparablePrevious: AnalyticsTotals(_entries(_previous, shared)),
    );
  }

  /// Monday through Sunday. Quota schedules do not attribute misses to
  /// particular weekdays, so they never contribute to this comparison.
  List<AnalyticsTotals> get weekdays {
    final entries = _entries(_current, _current.keys).where((p) => p.fixedDaily);
    return [
      for (var weekday = DateTime.monday; weekday <= DateTime.sunday; weekday++)
        AnalyticsTotals(entries.where((p) => p.end.weekday == weekday)),
    ];
  }

  /// Rank weekdays only with at least two eligible periods and a real success.
  /// Return all ties, using unrounded ratios to avoid false ties from rounding.
  List<int> bestWeekdays(List<AnalyticsTotals> weekdays) {
    final eligible = weekdays.where((t) => t.total >= 2 && t.completed > 0).toList();
    if (eligible.isEmpty) return const [];
    final best = eligible.reduce((a, b) => a.completed * b.total >= b.completed * a.total ? a : b);
    return [
      for (var i = 0; i < weekdays.length; i++)
        if (weekdays[i].total >= 2 && weekdays[i].completed * best.total == best.completed * weekdays[i].total) i + 1,
    ];
  }

  /// Attribute a whole quota period to the calendar month in which it ends.
  Map<DateTime, AnalyticsTotals> get months {
    final grouped = <DateTime, List<ScoredPeriod>>{};
    for (final period in _entries(_current, _current.keys)) {
      (grouped[DateTime(period.end.year, period.end.month)] ??= []).add(period);
    }
    final dates = grouped.keys.toList()..sort((a, b) => b.compareTo(a));
    return {for (final date in dates) date: AnalyticsTotals(grouped[date]!)};
  }
}

enum InsightSuggestion { moreHistory, improving, declining, finishPartial, reviewGoal, steady }

InsightSuggestion suggestionFor(AnalyticsSummary summary) {
  final now = summary.current;
  if (now.total < 3) return InsightSuggestion.moreHistory;
  final comparable = summary.comparableCurrent.total >= 3 && summary.comparablePrevious.total >= 3;
  final change = summary.changePoints ?? 0;
  if (comparable && change >= 10) return InsightSuggestion.improving;
  if (comparable && change <= -10) return InsightSuggestion.declining;
  if (now.partial > 0 && now.completed < now.total) return InsightSuggestion.finishPartial;
  if (now.completed * 2 < now.total) return InsightSuggestion.reviewGoal;
  return InsightSuggestion.steady;
}

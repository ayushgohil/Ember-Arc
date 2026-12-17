import 'day.dart';
import 'goals.dart';
import 'streak.dart';

/// Twelve Monday-first columns, including the week containing the selected day.
const insightWeeks = 12;

DateTime insightStart(DateTime through) => addDays(startOfWeek(through), -7 * (insightWeeks - 1));

/// One habit's contribution to a date. Each habit can meet its target once,
/// even if the amount logged was several times the goal.
class DailyGoal {
  const DailyGoal({required this.amount, required this.target, required this.limit});

  final int amount;
  final int target;
  final bool limit;

  bool get met => meetsGoal(amount, target, limit: limit);
  bool get partial => !limit && !met && amount > 0;
  double get credit => met ? 1 : partial ? amount / target : 0;
}

/// Fixed weekdays only contribute on scheduled days. Flexible goals can be
/// logged on any day in their window. They have no daily obligation on an
/// empty date. Streaks and period quotas are still handled by the streak engine.
DailyGoal? dailyGoalOn({
  required DateTime day,
  required DateTime start,
  required DateTime? end,
  required GoalTimeline timeline,
  required int amount,
  required bool limit,
}) {
  if (!hasStartedBy(start, day) || hasEndedBefore(end, day)) return null;
  final goal = timeline.at(day);
  final schedule = goal.schedule;
  if (schedule.type == ScheduleType.weekdays && !schedule.isDue(day)) return null;
  if (goal.target <= 0) return null;
  final flexible = schedule.type != ScheduleType.daily && schedule.type != ScheduleType.weekdays;
  if (flexible && amount == 0 && !limit) return null;
  return DailyGoal(amount: amount, target: goal.target, limit: limit);
}

class InsightDay {
  InsightDay(this.date, this.goals);

  final DateTime date;
  final Map<int, DailyGoal> goals;
  late final int met = goals.values.where((goal) => goal.met).length;
  late final int partial = goals.values.where((goal) => goal.partial).length;
  late final double credit = goals.values.fold<double>(0, (sum, goal) => sum + goal.credit);
}

/// Two windows of seven calendar days. No eligible entries and zero successful
/// goals are distinct, especially for new habits or a schedule with days off.
class InsightWeek {
  InsightWeek(this.days);

  final List<InsightDay> days;
  DateTime get start => days.first.date;
  DateTime get end => days.last.date;
  bool get hasGoals => days.any((d) => d.goals.isNotEmpty);
  int get met => days.fold<int>(0, (total, day) => total + day.met);
  int get partial => days.fold<int>(0, (total, day) => total + day.partial);
  int get activeDays => days.where((day) => day.credit > 0).length;

  int amountFor(int id) => days.fold<int>(0, (sum, day) => sum + (day.goals[id]?.amount ?? 0));

  int? metFor(int id) {
    final goals = days.map((day) => day.goals[id]).whereType<DailyGoal>();
    return goals.isEmpty ? null : goals.where((g) => g.met).length;
  }
}

class InsightReport {
  InsightReport({required DateTime through, required Map<int, DailyGoal> Function(DateTime day) goalsOn}) {
    final last = startOfDay(through);
    for (var day = insightStart(last); !day.isAfter(last); day = addDays(day, 1)) {
      final entry = InsightDay(day, goalsOn(day));
      days.add(entry);
      if (entry.credit > peak) peak = entry.credit;
    }
  }

  final days = <InsightDay>[];
  // A partially completed goal never gets the strongest colour by itself.
  double peak = 1;
  late final recent = InsightWeek(days.sublist(days.length - 7));
  late final previous = InsightWeek(days.sublist(days.length - 14, days.length - 7));
  int? get change => recent.hasGoals && previous.hasGoals ? recent.met - previous.met : null;
}

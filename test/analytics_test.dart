import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/analytics.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/goals.dart';
import 'package:ember/core/protected_days.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/analytics.dart';
import 'package:ember/data/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final monday = DateTime(2026, 12, 28);
  final sunday = addDays(monday, 6);
  final nextMonday = addDays(sunday, 1);
  final week = AnalyticsRange(monday, sunday);
  AnalyticsHabit habit({
    int id = 1, Schedule schedule = const Schedule(), int target = 1,
    Map<String, int> amounts = const {}, GoalTimeline? timeline,
    DateTime? start, DateTime? end, ProtectedDays protected = const ProtectedDays(),
    bool limit = false,
  }) => AnalyticsHabit(
    id: id, start: start ?? addDays(monday, -365), end: end,
    timeline: timeline ?? GoalTimeline.single(target: target, schedule: schedule),
    amounts: amounts, limit: limit, protectedDays: protected,
  );
  String key(int offset) => dayKey(addDays(monday, offset));

  test('inclusive ranges and preceding windows use calendar days across leap day', () {
    final range = AnalyticsRange(DateTime(2024, 2, 28, 18), DateTime(2024, 3, 1, 2));
    expect(range.length, 3);
    expect(range.previous.start, DateTime(2024, 2, 25));
    expect(range.previous.end, DateTime(2024, 2, 27));
    expect(AnalyticsRange.ending(DateTime(2027, 1, 1), 365).length, 365);
  });

  test('daily goals count successes, partials and misses; today is still open', () {
    final input = habit(target: 2, amounts: {key(0): 8, key(1): 1, key(6): 2});
    final totals = AnalyticsTotals(scorePeriods(input, week, sunday));
    expect([totals.completed, totals.partial, totals.missed, totals.total], [1, 1, 4, 6]);
    expect(totals.percent, 17);
    expect(AnalyticsTotals(scorePeriods(input, week, nextMonday)).completed, 2);
  });

  test('weekday schedules and active boundaries never invent off-day misses', () {
    final input = habit(
      schedule: const Schedule(type: ScheduleType.weekdays, weekdayMask: 1 | 4 | 16),
      start: addDays(monday, 1), end: addDays(monday, 3), amounts: {key(2): 1},
    );
    final periods = scorePeriods(input, week, nextMonday);
    expect(periods.single.end, addDays(monday, 2));
    expect(periods.single.outcome, PeriodOutcome.completed);
  });

  test('fixed and interval schedules ignore a stale quota from a previous schedule', () {
    for (final type in [ScheduleType.daily, ScheduleType.weekdays, ScheduleType.everyNDays]) {
      final schedule = Schedule(type: type, intervalDays: 7, anchorDate: monday, periodTarget: 5);
      expect(schedule.target, 1);
      final input = habit(schedule: schedule, start: monday, amounts: {key(0): 1});
      expect(scorePeriods(input, week, nextMonday).first.outcome, PeriodOutcome.completed);
    }
  });

  test('weekly quotas count one period, including a real miss with no logs', () {
    const schedule = Schedule(type: ScheduleType.timesPerWeek, timesPerWeek: 3);
    final input = habit(schedule: schedule, amounts: {key(0): 5, key(2): 1, key(4): 1});
    final periods = scorePeriods(input, week, nextMonday);
    expect(periods.single.outcome, PeriodOutcome.completed);
    expect(periods.single.fixedDaily, isFalse);
    expect(scorePeriods(input, week, sunday), isEmpty);
    expect(scorePeriods(input, AnalyticsRange(addDays(monday, 1), sunday), nextMonday), isEmpty);
    expect(scorePeriods(habit(schedule: schedule), week, nextMonday).single.outcome, PeriodOutcome.missed);
    final partial = habit(schedule: schedule, amounts: {key(0): 1});
    expect(scorePeriods(partial, week, nextMonday).single.outcome, PeriodOutcome.partial);
  });

  test('interval, fortnight, month and year use the shared streak boundaries', () {
    for (final type in [ScheduleType.everyNDays, ScheduleType.fortnightly, ScheduleType.monthly, ScheduleType.yearly]) {
      final schedule = Schedule(type: type, intervalDays: 3, anchorDate: monday);
      final period = schedulePeriodFor(schedule, monday);
      final input = habit(schedule: schedule, start: addDays(period.start, -10), amounts: {dayKey(period.end): 1});
      final range = AnalyticsRange(period.start, period.end);
      expect(scorePeriods(input, range, addDays(period.end, 1)).single.outcome, PeriodOutcome.completed);
      expect(scorePeriods(input, range, period.end), isEmpty);
    }
  });

  test('goal amounts change within a quota; incompatible schedule change omits broken window', () {
    const weekly = Schedule(type: ScheduleType.weekly, periodTarget: 2);
    final timeline = GoalTimeline([
      GoalVersion(from: key(-10), target: 1, schedule: weekly),
      GoalVersion(from: key(3), target: 2, schedule: weekly),
    ]);
    final input = habit(timeline: timeline, amounts: {key(0): 1, key(4): 2});
    expect(scorePeriods(input, week, nextMonday).single.outcome, PeriodOutcome.completed);
    final changed = GoalTimeline([
      GoalVersion(from: key(-10), target: 1, schedule: weekly),
      GoalVersion(from: key(3), target: 2, schedule: const Schedule()),
    ]);
    final scored = scorePeriods(habit(timeline: changed, amounts: {key(4): 2}), week, nextMonday);
    expect(scored.length, 4);
    expect(scored.where((p) => p.outcome == PeriodOutcome.completed).length, 1);
  });

  test('protected periods are excused where appropriate and real completions take priority', () {
    final protected = ProtectedDays(freezes: {key(0), key(1)});
    final input = habit(amounts: {key(1): 1}, protected: protected);
    final daily = AnalyticsTotals(scorePeriods(input, week, nextMonday));
    expect([daily.completed, daily.total], [1, 6]);
    const schedule = Schedule(type: ScheduleType.weekly, periodTarget: 3);
    final quota = habit(schedule: schedule, amounts: {key(5): 1}, protected: protected);
    expect(scorePeriods(quota, week, nextMonday), isEmpty);
    expect(scorePeriods(habit(schedule: schedule, protected: protected), week, nextMonday).single.outcome, PeriodOutcome.missed);
    final successful = habit(schedule: schedule, protected: protected, amounts: {key(2): 1, key(3): 1, key(5): 1});
    expect(scorePeriods(successful, week, nextMonday).single.outcome, PeriodOutcome.completed);
  });

  test('limit habits count unused time as success except on empty protected dates', () {
    final input = habit(limit: true, target: 1800,
      amounts: {key(2): 1801, key(3): 1800}, protected: ProtectedDays(freezes: {key(0)}));
    final total = AnalyticsTotals(scorePeriods(input, week, nextMonday));
    expect([total.completed, total.missed, total.total], [5, 1, 6]);
    expect(total.partial, 0);
  });

  test('trend compares matched habits and keeps absent history distinct from zero', () {
    final a = habit(amounts: {for (var i = 0; i < 7; i++) key(i): 1});
    final fresh = habit(id: 2, start: monday); // no prior observation
    final report = AnalyticsReport(range: week, habits: [a, fresh], today: nextMonday);
    final summary = report.summary();
    expect(summary.current.percent, 50);
    expect(summary.comparableCurrent.percent, 100);
    expect(summary.comparablePrevious.percent, 0);
    expect(summary.changePoints, 100);
    expect(report.summary([2]).changePoints, isNull);
    expect(suggestionFor(summary), InsightSuggestion.improving);
  });

  test('weekday rates exclude quotas, insufficient samples and preserve ties', () {
    final range = AnalyticsRange(addDays(monday, -7), sunday);
    final input = habit(amounts: {key(-7): 1, key(0): 1, key(-5): 1, key(2): 1});
    final quota = habit(id: 2, schedule: const Schedule(type: ScheduleType.weekly));
    final report = AnalyticsReport(range: range, habits: [input, quota], today: nextMonday);
    expect(report.weekdays[0].total, 2);
    expect(report.bestWeekdays(report.weekdays), [DateTime.monday, DateTime.wednesday]);
    final oneWeek = AnalyticsReport(range: week, habits: [input], today: nextMonday);
    expect(oneWeek.bestWeekdays(oneWeek.weekdays), isEmpty);
  });

  test('monthly reports place periods in the month in which they finish', () {
    final report = AnalyticsReport(range: week, habits: [
      habit(),
      habit(id: 2, schedule: const Schedule(type: ScheduleType.weekly)),
    ], today: nextMonday);
    expect(report.months.keys, [DateTime(2027, 1), DateTime(2026, 12)]);
    expect(report.months[DateTime(2027, 1)]!.total, 4);
    expect(report.months[DateTime(2026, 12)]!.total, 4);
  });

  test('a completely unscored range is unavailable and never shown as a zero score', () {
    final noData = habit(start: nextMonday);
    final report = AnalyticsReport(range: week, habits: [noData], today: nextMonday);
    expect(report.summary().current.total, 0);
    expect(report.summary().current.percent, isNull);
    expect(report.summary().changePoints, isNull);
    expect(report.months, isEmpty);
    expect(report.bestWeekdays(report.weekdays), isEmpty);
    expect(suggestionFor(report.summary()), InsightSuggestion.moreHistory);
  });

  test('an ended quota window is not marked missed if the habit ended halfway through', () {
    final input = habit(schedule: const Schedule(type: ScheduleType.weekly), end: addDays(monday, 2));
    expect(scorePeriods(input, week, nextMonday), isEmpty);
  });

  test('database adapter preserves historical archived/paused/ended data and normalized categories', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    Future<int> add(String name, {String category = 'Health', DateTime? end, DateTime? archived, DateTime? paused, DateTime? start}) =>
      db.insertHabit(HabitsCompanion.insert(
        name: name, iconKey: 'book', colorValue: 1, category: Value(category),
        createdAt: Value(start ?? monday), endDate: Value(end), archivedAt: Value(archived), pausedAt: Value(paused),
      ));
    final walk = await add('Walk', archived: addDays(monday, 3));
    final read = await add('Read', category: ' health ', paused: addDays(monday, 4));
    final end = await add('Ended', category: '', end: addDays(monday, 1));
    await add('Future', start: nextMonday);
    for (final id in [walk, read, end]) {
      await db.setCompletion(habitId: id, day: key(0), amount: 1);
      await db.setCompletion(habitId: id, day: key(6), amount: 1); // outside active dates
    }
    final data = AnalyticsData(
      habits: await db.select(db.habits).get(),
      completions: await db.select(db.completions).get(),
      goals: await db.select(db.habitGoals).get(),
      protections: const [],
    );
    expect(data.available(week).length, 3);
    final health = data.select(week, category: 'HEALTH');
    expect(health.length, 2);
    final report = data.reportFor(week, health, nextMonday);
    expect([report.summary().current.completed, report.summary().current.total], [2, 7]);
    expect(data.reportFor(week, data.select(week, category: ''), nextMonday).summary().current.total, 2);
  });
}

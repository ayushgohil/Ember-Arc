import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/goals.dart';
import 'package:ember/core/insights.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/insights.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final end = DateTime(2027, 1, 3); // Sunday
  const done = DailyGoal(amount: 2, target: 1, limit: false);
  const half = DailyGoal(amount: 250, target: 500, limit: false);
  const zero = DailyGoal(amount: 0, target: 1, limit: false);

  test('the heatmap uses Monday columns and two adjacent weeks across New Year', () {
    final report = InsightReport(through: end, goalsOn: (_) => const {1: done});
    expect(report.days.first.date.weekday, DateTime.monday);
    expect(report.days.length, 12 * 7);
    expect(report.recent.start, DateTime(2026, 12, 28));
    expect(report.recent.end, end);
    expect(report.previous.start, DateTime(2026, 12, 21));
    expect(report.previous.end, DateTime(2026, 12, 27));
    expect(report.change, 0);
    expect(report.recent.met, 7);
    expect(report.recent.amountFor(1), 14);
  });

  test('a partial week stops on the selected date and includes leap day', () {
    final date = DateTime(2024, 2, 29, 22);
    final report = InsightReport(through: date, goalsOn: (_) => const {1: half});
    expect(report.days.length, 11 * 7 + 4);
    expect(report.days.last.date, DateTime(2024, 2, 29));
    expect(report.recent.partial, 7);
    expect(report.recent.met, 0);
    expect(report.peak, 1);
    expect(report.days.last.credit, 0.5);
  });

  test('counts goals independently, caps excess and compares wins and losses', () {
    final report = InsightReport(through: end, goalsOn: (day) {
      final ago = daysBetween(day, end);
      if (ago == 0) return const {1: done, 2: done, 3: half};
      if (ago == 1) return const {1: half};
      if (ago >= 7 && ago <= 9) return const {1: done};
      return const {1: zero};
    });
    expect(report.peak, 2.5);
    expect(report.recent.met, 2);
    expect(report.recent.activeDays, 2);
    expect(report.recent.partial, 2);
    expect(report.previous.met, 3);
    expect(report.change, -1);
    expect(report.previous.metFor(2), isNull);
    expect(report.recent.metFor(3), 0);
  });

  test('no earlier data differs from a week with goals and no completions', () {
    final fresh = InsightReport(through: end, goalsOn: (day) => day == end ? const {1: done} : const {});
    expect(fresh.change, isNull);
    expect(fresh.previous.hasGoals, isFalse);
    final repeat = InsightReport(through: end, goalsOn: (day) => day == end ? const {1: done} : const {1: zero});
    expect(repeat.change, 1);
    expect(repeat.previous.hasGoals, isTrue);
  });

  test('a time limit includes zero and the exact boundary, never excess', () {
    for (final seconds in [0, 1800, 1801]) {
      final result = DailyGoal(amount: seconds, target: 1800, limit: true);
      expect(result.credit, seconds <= 1800 ? 1 : 0);
      expect(result.partial, isFalse);
    }
  });

  test('uses the schedule and amount target in force on each day', () {
    final history = GoalTimeline(const [
      GoalVersion(from: '2026-12-01', target: 250, schedule: Schedule()),
      GoalVersion(from: '2027-01-01', target: 500, schedule: Schedule(type: ScheduleType.weekdays, weekdayMask: 64)),
    ]);
    DailyGoal? result(int offset) => dailyGoalOn(
      day: addDays(end, offset), start: addDays(end, -3), end: end,
      timeline: history, amount: 250, limit: false,
    );
    expect(result(-4), isNull);
    expect(result(-3)!.met, isTrue);
    expect(result(-2), isNull); // Friday after the switch to Sundays only.
    expect(result(0)!.credit, 0.5);
    expect(result(7), isNull);
  });

  test('flexible schedules count logged days without inventing daily misses', () {
    for (final type in [ScheduleType.everyNDays, ScheduleType.timesPerWeek, ScheduleType.monthly]) {
      final timeline = GoalTimeline.single(target: 1, schedule: Schedule(type: type, anchorDate: addDays(end, -1)));
      DailyGoal? result(int amount) => dailyGoalOn(
        day: end, start: addDays(end, -10), end: null, timeline: timeline, amount: amount, limit: false,
      );
      expect(result(1)!.met, isTrue);
      expect(result(0), isNull);
    }
  });

  test('category reports respect end dates and exclude paused, archived and future habits', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    Future<int> add(String name, {String category = 'Health', int start = -21, int? last}) =>
        db.insertHabit(HabitsCompanion.insert(
          name: name, category: Value(category), iconKey: 'book', colorValue: 1,
          createdAt: Value(addDays(end, start)),
          endDate: Value(last == null ? null : addDays(end, last)),
        ));
    await db.pauseHabit(await add('Paused'));
    await db.archiveHabit(await add('Archived'));
    await add('Future', start: 1);
    await add('Before the window', start: -140, last: -100);
    final stretch = await add('Stretch', last: -1);
    final walk = await add('Walk', category: 'health');
    await add('Read', category: '');
    for (final id in [stretch, walk]) {
      for (final offset in [-1, 0, 1]) {
        await db.setCompletion(habitId: id, day: dayKey(addDays(end, offset)), amount: 1);
      }
    }
    final data = InsightData(
      through: end,
      habits: await db.select(db.habits).get(),
      completions: await db.select(db.completions).get(),
      goals: await db.select(db.habitGoals).get(),
    );
    expect(data.available, hasLength(3));
    expect(data.select(category: '').single.name, 'Read');
    final health = data.reportFor(data.select(category: ' HEALTH '));
    expect(health.recent.met, 3);
    expect(health.days.last.goals.keys, [walk]);
    expect(health.previous.met, 0);
    expect(data.reportFor(data.select(habitId: stretch)).recent.met, 1);
  });
}

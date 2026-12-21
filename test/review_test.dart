import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/analytics.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/goals.dart';
import 'package:ember/core/protected_days.dart';
import 'package:ember/core/review.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/analytics.dart';
import 'package:ember/data/database.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final monday = DateTime(2026, 12, 28);
  final tuesday = addDays(monday, 1);
  final sunday = addDays(monday, 6);
  String key(int offset) => dayKey(addDays(monday, offset));

  AnalyticsHabit habit({
    int id = 1,
    int target = 1,
    Schedule schedule = const Schedule(),
    DateTime? start,
    DateTime? end,
    Map<String, int> amounts = const {},
    GoalTimeline? timeline,
    ProtectedDays protections = const ProtectedDays(),
    bool limit = false,
  }) => AnalyticsHabit(id: id, start: start ?? addDays(monday, -30), end: end,
    timeline: timeline ?? GoalTimeline.single(target: target, schedule: schedule),
    amounts: amounts, limit: limit, protectedDays: protections);

  test('review week is Monday-based, crosses years, and never creates future days', () {
    final window = ReviewWindow(sunday, tuesday, ReviewMode.weekly);
    expect(window.selected, tuesday);
    expect(window.start, monday);
    expect(window.calendarEnd, sunday);
    expect(window.end, tuesday);
    expect(window.dates, [monday, tuesday]);
    final report = ReviewSnapshot(window: window, habits: [habit()]);
    expect(report.days.length, 2);
    expect(report.days.first.count(ReviewOutcome.missed), 1);
    expect(report.days.last.count(ReviewOutcome.pending), 1);
    expect(report.closed.current.total, 1);
    expect(reviewEntryOn(habit(), sunday, tuesday), isNull);
  });

  test('daily review respects historical targets, fixed weekdays and flexible quotas', () {
    final historic = habit(timeline: GoalTimeline([
      GoalVersion(from: key(-30), target: 2, schedule: const Schedule()),
      GoalVersion(from: key(1), target: 3, schedule: const Schedule()),
    ]), amounts: {key(0): 2, key(1): 2});
    expect(reviewEntryOn(historic, monday, tuesday)!.outcome, ReviewOutcome.completed);
    final partial = reviewEntryOn(historic, tuesday, tuesday)!;
    expect(partial.outcome, ReviewOutcome.partial);
    expect(partial.target, 3);

    final fixed = habit(id: 2, schedule: const Schedule(type: ScheduleType.weekdays, weekdayMask: 1));
    final quota = habit(id: 3, schedule: const Schedule(type: ScheduleType.timesPerWeek, timesPerWeek: 3));
    final interval = habit(id: 4, schedule: Schedule(type: ScheduleType.everyNDays, intervalDays: 3, anchorDate: monday));
    final report = ReviewSnapshot(window: ReviewWindow(tuesday, tuesday, ReviewMode.daily),
        habits: [historic, fixed, quota, interval]);
    final day = report.days.single;
    expect(day.dailyTotal, 1);
    expect(day.dailyMet, 0);
    expect(day.count(ReviewOutcome.offDay), 1);
    expect(day.count(ReviewOutcome.flexible), 2);
    expect(day.count(ReviewOutcome.missed), 0);
    expect(day.logged, 1);
  });

  test('protected dates, limits, starts and ends use authoritative goal rules', () {
    final protected = habit(id: 1, protections: ProtectedDays(freezes: {key(0), key(1)}), amounts: {key(1): 1});
    final limit = habit(id: 2, limit: true, target: 30, amounts: {key(1): 40});
    final startsTomorrow = habit(id: 3, start: addDays(tuesday, 1));
    final ended = habit(id: 4, end: monday);
    expect(reviewEntryOn(protected, monday, tuesday)!.outcome, ReviewOutcome.protected);
    expect(reviewEntryOn(protected, tuesday, tuesday)!.outcome, ReviewOutcome.completed);
    expect(reviewEntryOn(limit, monday, tuesday)!.outcome, ReviewOutcome.completed);
    expect(reviewEntryOn(limit, tuesday, tuesday)!.outcome, ReviewOutcome.overLimit);
    expect(reviewEntryOn(startsTomorrow, tuesday, tuesday), isNull);
    expect(reviewEntryOn(ended, tuesday, tuesday), isNull);
  });

  test('current-week comparison uses the same closed weekdays, including across years', () {
    final input = habit(amounts: {key(0): 1, key(1): 1, key(-6): 1});
    final now = ReviewSnapshot(window: ReviewWindow(tuesday, tuesday, ReviewMode.weekly), habits: [input]);
    expect(now.closed.current.total, 1);
    expect(now.closed.previous.total, 1);
    expect(now.closed.previous.completed, 0);
    expect(now.closed.changePoints, 100);
    expect(now.activeDays, 2);
    expect(now.logs, 2);
    final openMonday = ReviewSnapshot(window: ReviewWindow(monday, monday, ReviewMode.weekly), habits: [input]);
    expect(openMonday.closed.current.total, 0);
    expect(openMonday.closed.changePoints, isNull);
  });

  test('closed weekly quota is scored once; protected incomplete periods are excluded', () {
    final nextMonday = addDays(sunday, 1);
    final quota = habit(id: 1,
        schedule: const Schedule(type: ScheduleType.timesPerWeek, timesPerWeek: 2),
        amounts: {key(0): 1, key(3): 1});
    final excused = habit(id: 2, start: monday, end: monday, protections: ProtectedDays(freezes: {key(0)}));
    final report = ReviewSnapshot(window: ReviewWindow(sunday, nextMonday, ReviewMode.weekly), habits: [quota, excused]);
    expect(report.closed.current.total, 1);
    expect(report.closed.current.completed, 1);
    expect(report.habitSummaries.first.loggedDays, 2);
    expect(report.habitSummaries.first.metDays, 2);
    expect(report.days.every((d) => d.dailyTotal == 0), isTrue);
    expect(report.days.where((d) => d.count(ReviewOutcome.missed) > 0), isEmpty);
  });

  test('review shares saved archive and pause cutoffs from analytics data', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final id = await db.insertHabit(HabitsCompanion.insert(
      name: 'Archived', iconKey: 'book', colorValue: 0xFFFF7848,
      createdAt: Value(addDays(monday, -2)), archivedAt: Value(tuesday.add(const Duration(hours: 12))),
    ));
    await db.setCompletion(habitId: id, day: key(0), amount: 1);
    final data = AnalyticsData(
      habits: await db.select(db.habits).get(),
      completions: await db.select(db.completions).get(),
      goals: await db.select(db.habitGoals).get(),
      protections: const [],
    );
    final review = data.reviewFor(ReviewWindow(tuesday, tuesday, ReviewMode.weekly));
    expect(review.days.first.entries.single.met, isTrue);
    expect(review.days.last.entries, isEmpty);
  });
}

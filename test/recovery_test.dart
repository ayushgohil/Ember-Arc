import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/data/recovery.dart';
import 'package:ember/ui/recovery/recovery_screen.dart';
import 'package:ember/ui/stats/habit_stats_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

Future<int> _habit(AppDatabase db, DateTime start, {
  String name = 'Read', int target = 2, ScheduleType schedule = ScheduleType.daily,
  int weekdayMask = Schedule.allDaysMask, int timesPerWeek = 3,
  bool limit = false, int health = 0, DateTime? paused, DateTime? archived, DateTime? end,
}) => db.insertHabit(HabitsCompanion.insert(
  name: name, iconKey: 'book', colorValue: 0xFFFF7848, createdAt: Value(start),
  dailyTarget: Value(target), scheduleType: Value(schedule.index),
  weekdayMask: Value(weekdayMask), timesPerWeek: Value(timesPerWeek),
  limitMode: Value(limit), healthMetric: Value(health),
  pausedAt: Value(paused), archivedAt: Value(archived), endDate: Value(end),
));

Future<void> _log(AppDatabase db, int habit, DateTime day, [int amount = 2]) =>
    db.setCompletion(habitId: habit, day: dayKey(day), amount: amount);

Finder _key(String value) => find.byKey(Key(value));

Future<void> _tap(WidgetTester tester, String value) async {
  await tester.ensureVisible(_key(value));
  await tester.pumpAndSettle();
  await tester.tap(_key(value));
  await settle(tester);
}

void main() {
  final monday = DateTime(2026, 12, 21);
  final start = addDays(monday, -10);

  group('read-only recovery projection', () {
    late AppDatabase db;
    setUp(() {
      dayStartOffsetMinutes = 0;
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });
    tearDown(() async {
      dayStartOffsetMinutes = 0;
      await db.close();
    });
    Future<RecoveryPlan> plan(DateTime day) async => RecoveryPlan(await loadViewsOn(db, day), day);

    test('uses closed misses, counts real previous wins, and recognizes partial restart without changing history', () async {
      final id = await _habit(db, start);
      await _log(db, id, addDays(monday, -3));
      final before = await db.select(db.completions).get();
      final goals = await db.select(db.habitGoals).get();
      final ready = (await plan(monday)).ready.single;
      expect(ready.view.habit.id, id);
      expect(ready.lastUnfinished, addDays(monday, -1));
      expect(ready.unfinishedPeriods, 2);
      expect(ready.completedPeriods, 1);
      expect(ready.restartedToday, isFalse);
      expect(await db.select(db.completions).get(), before);
      expect(await db.select(db.habitGoals).get(), goals);

      await _log(db, id, monday, 1);
      final restarted = await plan(monday);
      expect(restarted.ready, isEmpty);
      expect(restarted.restarted.single.restartedToday, isTrue);
      expect(restarted.restarted.single.view.isDone, isFalse);
      expect(await db.loggedAmount(id, dayKey(monday)), 1);
      expect(await db.loggedAmount(id, dayKey(addDays(monday, -1))), 0);
      expect(await db.select(db.habitGoals).get(), goals);
      final following = await plan(addDays(monday, 1));
      expect(following.ready.single.lastUnfinished, monday);
      expect(following.restarted, isEmpty);
    });

    test('ignores off days, excused periods, new routines, inactive and non-manual habits', () async {
      final weekdays = await _habit(db, start, name: 'Weekdays', schedule: ScheduleType.weekdays, weekdayMask: 31);
      await _log(db, weekdays, addDays(monday, -3)); // Friday was complete.
      final frozen = await _habit(db, start, name: 'Protected');
      await _log(db, frozen, addDays(monday, -2));
      await db.freezeDay(frozen, addDays(monday, -1));
      final todayFrozen = await _habit(db, start, name: 'Protected today');
      await _log(db, todayFrozen, addDays(monday, -3));
      await db.freezeDay(todayFrozen, monday);
      final holiday = await _habit(db, start, name: 'Tuesday only', schedule: ScheduleType.weekdays, weekdayMask: 2);
      await _log(db, holiday, addDays(monday, -6));
      final paused = await _habit(db, start, name: 'Paused', paused: monday);
      final archived = await _habit(db, start, name: 'Archived', archived: monday);
      final ended = await _habit(db, start, name: 'Ended', end: addDays(monday, -1));
      final limit = await _habit(db, start, name: 'Limit', limit: true);
      final health = await _habit(db, start, name: 'Health', health: 1);
      for (final id in [paused, archived, ended, limit, health]) {
        await _log(db, id, addDays(monday, -3));
      }
      await _habit(db, start, name: 'Never logged');
      await _habit(db, addDays(monday, 1), name: 'Future');
      expect((await plan(monday)).ready, isEmpty);
      expect((await plan(monday)).restarted, isEmpty);
    });

    test('does not re-prompt when a goal was changed since the gap', () async {
      final id = await _habit(db, start);
      await _log(db, id, addDays(monday, -3));
      expect((await plan(monday)).ready, hasLength(1));
      await db.updateHabit(id, const HabitsCompanion(dailyTarget: Value(1)));
      await db.recordGoalFrom(id, dayKey(monday));
      expect((await plan(monday)).ready, isEmpty);
      expect(await db.loggedAmount(id, dayKey(addDays(monday, -3))), 2);
    });

    test('scores flexible quotas only after the window ends and stops urging restart after an earlier check-in', () async {
      final id = await _habit(db, addDays(monday, -14), schedule: ScheduleType.timesPerWeek);
      for (var i = 14; i >= 12; i--) {
        await _log(db, id, addDays(monday, -i));
      }
      await _log(db, id, addDays(monday, -7));
      // Previous incomplete week isn't scored while it is still open.
      expect((await plan(addDays(monday, -1))).ready, isEmpty);
      final ready = (await plan(monday)).ready.single;
      expect(ready.unfinishedPeriods, 1);
      expect(ready.lastUnfinished, addDays(monday, -1));
      expect(ready.completedPeriods, 1);
      await _log(db, id, monday, 1);
      expect((await plan(monday)).restarted, hasLength(1));
      expect((await plan(addDays(monday, 1))).ready, isEmpty);
      expect((await plan(addDays(monday, 1))).restarted, isEmpty);
    });

    test('includes a recently ended month even when its start is before the lookback boundary', () async {
      final december = DateTime(2026, 12, 1);
      final id = await _habit(db, DateTime(2026, 10, 1), schedule: ScheduleType.monthly);
      await _log(db, id, DateTime(2026, 10, 1));
      // November had no log. Its start is outside the 28-day lookback.
      final item = (await plan(december)).ready.single;
      expect(item.lastUnfinished, DateTime(2026, 11, 30));
      expect(item.unfinishedPeriods, 1);
    });

    test('logical day start controls when the current period closes', () async {
      dayStartOffsetMinutes = 180;
      final id = await _habit(db, start);
      await _log(db, id, addDays(monday, -1));
      final beforeBoundary = currentDay(DateTime(2026, 12, 22, 1));
      expect(beforeBoundary, monday);
      expect((await plan(beforeBoundary)).ready, isEmpty);
      final afterBoundary = currentDay(DateTime(2026, 12, 22, 4));
      expect((await plan(afterBoundary)).ready.single.lastUnfinished, monday);
    });
  });

  testWidgets('Today offers recovery, a real check-in restarts it, and dismissal keeps Progress available',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    SharedPreferences.setMockInitialValues({});
    late int first;
    late int second;
    final db = await startApp(tester, seed: (db) async {
      final today = currentDay();
      first = await _habit(db, addDays(today, -5), name: 'Read');
      second = await _habit(db, addDays(today, -5), name: 'Practice');
      for (final id in [first, second]) {
        await _log(db, id, addDays(today, -2));
      }
    });
    tester.view.physicalSize = const Size(411, 1100);
    await settle(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    container.read(todayProvider.notifier).state = addDays(currentDay(), -1);
    await settle(tester);
    expect(_key('home-recovery'), findsNothing);
    container.read(todayProvider.notifier).state = currentDay();
    await settle(tester);

    await _tap(tester, 'home-recovery');
    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(_key('recovery-habit-$first'), findsOneWidget);
    expect(_key('recovery-habit-$second'), findsOneWidget);
    final goals = (await tester.runAsync(() => db.select(db.habitGoals).get()))!;
    expect((await tester.runAsync(() => db.select(db.completions).get()))!, hasLength(2));
    await _tap(tester, 'recovery-open-$first');
    expect(find.byType(HabitStatsScreen), findsOneWidget);
    expect((await tester.runAsync(() => db.select(db.completions).get()))!, hasLength(2));
    await _tap(tester, 'habit-detail-log');
    for (var i = 0; i < 8; i++) {
      await settle(tester);
      if ((await tester.runAsync(() => db.loggedAmount(first, currentDayKey()))) == 1) break;
    }
    expect(await tester.runAsync(() => db.loggedAmount(first, currentDayKey())), 1);
    await tester.pageBack();
    await settle(tester);
    expect(container.read(recoveryPlanProvider).requireValue.restarted.single.view.habit.id, first);
    expect(container.read(recoveryPlanProvider).requireValue.ready.single.view.habit.id, second);
    expect(await tester.runAsync(() => db.loggedAmount(first, dayKey(addDays(currentDay(), -1)))), 0);
    expect(await tester.runAsync(() => db.select(db.habitGoals).get()), goals);

    await tester.pageBack();
    await settle(tester);
    await _tap(tester, 'home-recovery-dismiss');
    expect(_key('home-recovery'), findsNothing);
    final preferences = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(preferences.getString(recoveryDismissedDayKey), currentDayKey());
    await _tap(tester, 'main-nav-progress');
    await _tap(tester, 'progress-recovery');
    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(_key('recovery-habit-$second'), findsOneWidget);
    tester.view.physicalSize = const Size(320, 780);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await settle(tester);
    expect(tester.takeException(), isNull);
    await tester.pageBack();
    await settle(tester);
    expect(_key('progress-more'), findsOneWidget);
    expect(_key('progress-recovery'), findsNothing);
    await _tap(tester, 'progress-more');
    await _tap(tester, 'progress-recovery-menu');
    expect(find.byType(RecoveryScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

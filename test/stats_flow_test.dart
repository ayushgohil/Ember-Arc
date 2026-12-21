import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/protected_days.dart';
import 'package:ember/core/history.dart';
import 'package:ember/ui/stats/habit_day_summary.dart';
import 'package:ember/ui/timer/timer_screen.dart';
import 'package:ember/ui/add_habit/add_habit_screen.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 150)),
  );
  await tester.pumpAndSettle();
}

Future<AppDatabase> startApp(
  WidgetTester tester, {
  bool timed = false,
  bool quantity = false,
  DateTime? createdAt,
  Future<void> Function(AppDatabase, int)? seed,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(411, 900);
  addTearDown(tester.view.reset);

  final db = AppDatabase.forTesting(NativeDatabase.memory());
  final id = (await tester.runAsync(
    () => db.insertHabit(
      HabitsCompanion.insert(
        name: 'DSA learning',
        iconKey: 'code',
        colorValue: 0xFFFF6B2C,
        createdAt: Value(createdAt ?? currentDay()),
        dailyTarget: Value(quantity ? 500 : 1),
        stepSize: Value(quantity ? 250 : 1),
        unitLabel: Value(quantity ? 'ml' : ''),
        taskType: Value(
          timed ? HabitTaskType.timed.index : HabitTaskType.normal.index,
        ),
      ),
    ),
  ))!;
  if (seed != null) await tester.runAsync(() => seed(db, id));
  await tester.pumpWidget(
    ProviderScope(
      overrides: [databaseProvider.overrideWithValue(db)],
      child: const EmberApp(),
    ),
  );
  await settle(tester);
  return db;
}

Future<void> shutDown(WidgetTester tester, AppDatabase db) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(Duration.zero);
  await tester.runAsync(db.close);
  await tester.pump(const Duration(seconds: 1));
}

Future<void> openStats(WidgetTester tester) async {
  await tester.longPress(find.text('DSA learning').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Stats & history'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('detail check-in shows saved progress and resets with the configured step',
      timeout: const Timeout(Duration(seconds: 45)), (tester) async {
    final db = await startApp(tester, quantity: true);
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    await openStats(tester);
    final progress = find.byKey(const Key('habit-day-progress'));
    final status = find.byKey(const Key('habit-day-status'));
    final log = find.byKey(const Key('habit-detail-log'));
    expect(tester.widget<Text>(progress).data, '0 / 500 ml');
    for (final amount in [250, 500, 0]) {
      await tester.tap(log);
      await settle(tester);
      expect(tester.widget<Text>(progress).data, '$amount / 500 ml');
      expect(await tester.runAsync(() => db.loggedAmount(habit.id, currentDayKey())), amount);
      expect(tester.widget<Text>(status).data, amount == 500 ? 'Completed' : amount == 250 ? 'Partial' : 'To do');
    }
    await tester.tap(find.byKey(const Key('habit-detail-edit')));
    await settle(tester);
    expect(find.byType(AddHabitScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(progress, findsOneWidget);
    await shutDown(tester, db);
  });

  testWidgets('details respect the Home date and its historical goal',
      timeout: const Timeout(Duration(seconds: 45)), (tester) async {
    final today = currentDay();
    final yesterday = addDays(today, -1);
    final db = await startApp(tester, quantity: true, createdAt: yesterday, seed: (db, id) async {
      await db.setCompletion(habitId: id, day: dayKey(yesterday), amount: 250);
      await db.update(db.habits).write(const HabitsCompanion(dailyTarget: Value(750)));
      await db.recordGoalFrom(id, dayKey(today));
    });
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    container.read(todayProvider.notifier).state = yesterday;
    await settle(tester);
    await openStats(tester);
    final progress = find.byKey(const Key('habit-day-progress'));
    expect(tester.widget<Text>(progress).data, '250 / 500 ml');
    await tester.tap(find.byKey(const Key('habit-detail-today')));
    await settle(tester);
    expect(tester.widget<Text>(progress).data, '0 / 750 ml');
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, dayKey(yesterday))), 250);
    await shutDown(tester, db);
  });

  testWidgets('timed detail opens the timer and works on a narrow display',
      timeout: const Timeout(Duration(seconds: 45)), (tester) async {
    final db = await startApp(tester, timed: true);
    await openStats(tester);
    tester.view.physicalSize = const Size(320, 780);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final timer = find.byKey(const Key('habit-detail-timer'));
    await tester.ensureVisible(timer);
    await tester.tap(timer);
    await settle(tester);
    expect(find.byType(TimerScreen), findsOneWidget);
    await shutDown(tester, db);
  });

  test('daily detail distinguishes limits, protection and read-only health data', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final day = currentDay();
    await db.insertHabit(HabitsCompanion.insert(
      name: 'Screen time', iconKey: 'phone', colorValue: 0xFFFF6B2C,
      createdAt: Value(day),
      taskType: Value(HabitTaskType.timed.index),
      targetDurationSeconds: const Value(3600),
      limitMode: const Value(true),
    ));
    final habit = await db.select(db.habits).getSingle();
    HabitDaySummary summary(int amount, {bool protected = false, Habit? override}) {
      final h = override ?? habit;
      final history = buildHistory(h, timelineFor(h, const []), {dayKey(day): amount}, day,
          protectedDays: protected ? ProtectedDays(freezes: {dayKey(day)}) : const ProtectedDays());
      return HabitDaySummary(history, day, through: day);
    }
    expect(summary(1800).fraction, .5);
    expect(summary(1800).state, DayState.done);
    expect(summary(3601).fraction, 1);
    expect(summary(3601).state, DayState.missed);
    expect(summary(0, protected: true).state, DayState.protected);
    expect(summary(0, protected: true).canLog, isFalse);
    expect(summary(0, override: habit.copyWith(healthMetric: 1)).canLog, isFalse);
  });

  testWidgets('calendar taps use the configured quantity step and reset after completion',
      timeout: const Timeout(Duration(seconds: 45)), (tester) async {
    final db = await startApp(tester, quantity: true);
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    await openStats(tester);
    final key = currentDayKey();
    final cell = find.byKey(Key('day-$key'));
    for (final expected in [250, 500, 0]) {
      await tester.ensureVisible(cell);
      await tester.pumpAndSettle();
      await tester.tap(cell);
      await settle(tester);
      expect(await tester.runAsync(() => db.loggedAmount(habit.id, key)), expected);
    }
    await shutDown(tester, db);
  });

  testWidgets('month review inspects historical goals and notes without logging',
      timeout: const Timeout(Duration(seconds: 45)), (tester) async {
    final today = currentDay();
    final oldDay = DateTime(today.year, today.month - 1, 12);
    final key = dayKey(oldDay);
    final db = await startApp(
      tester,
      quantity: true,
      createdAt: DateTime(oldDay.year, oldDay.month),
      seed: (db, id) async {
        await db.setCompletion(habitId: id, day: key, amount: 250);
        await db.setDayNote(day: key, note: 'A steady start');
        await db.update(db.habits).write(const HabitsCompanion(dailyTarget: Value(750)));
        await db.recordGoalFrom(id, dayKey(DateTime(today.year, today.month)));
      },
    );
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    await openStats(tester);
    final previous = find.byKey(const Key('calendar-prev'));
    await tester.ensureVisible(previous);
    await tester.pumpAndSettle();
    await tester.tap(previous);
    await tester.pumpAndSettle();
    expect(tester.widget<IconButton>(previous).onPressed, isNull);
    expect(find.text('1 partial'), findsOneWidget);

    // Long press is always read-only, even in quick-log mode.
    final cell = find.byKey(Key('day-$key'));
    await tester.ensureVisible(cell);
    await tester.pumpAndSettle();
    await tester.longPress(cell);
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('calendar-detail-amount'))).data, '250 ml');
    expect(tester.widget<Text>(find.byKey(const Key('calendar-detail-target'))).data, '500 ml');
    expect(tester.widget<Text>(find.byKey(const Key('calendar-detail-status'))).data, 'Partial');
    expect(find.text('A steady start'), findsOneWidget);
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, key)), 250);

    await tester.tap(find.byKey(const Key('calendar-detail-next')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('calendar-detail-status'))).data, 'Missed');
    expect(find.text('A steady start'), findsNothing);
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, dayKey(addDays(oldDay, 1)))), 0);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // Review mode makes a normal tap non-mutating.
    final review = find.byKey(const Key('calendar-review-mode'));
    await tester.ensureVisible(review);
    await tester.pumpAndSettle();
    await tester.tap(review);
    await tester.pumpAndSettle();
    await tester.ensureVisible(cell);
    await tester.pumpAndSettle();
    await tester.tap(cell);
    await settle(tester);
    expect(find.byKey(const Key('calendar-detail-date')), findsOneWidget);
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, key)), 250);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    final latest = find.byKey(const Key('calendar-latest'));
    await tester.ensureVisible(latest);
    await tester.pumpAndSettle();
    await tester.tap(latest);
    await tester.pumpAndSettle();
    expect(find.byKey(Key('day-$key')), findsNothing);
    expect(tester.widget<IconButton>(find.byKey(const Key('calendar-next'))).onPressed, isNull);
    final todayCell = find.byKey(Key('day-${dayKey(today)}'));
    await tester.ensureVisible(todayCell);
    await tester.pumpAndSettle();
    await tester.tap(todayCell);
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('calendar-detail-target'))).data, '750 ml');
    expect(tester.widget<IconButton>(find.byKey(const Key('calendar-detail-next'))).onPressed, isNull);
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, dayKey(today))), 0);
    await shutDown(tester, db);
  });

  testWidgets('open stats, log today on the calendar, undo it, switch charts', (
    tester,
  ) async {
    final db = await startApp(tester);
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    await openStats(tester);
    final scrollable = find.byType(Scrollable).first;

    Future<void> verifyStreak(int amount, String streak, String count) async {
      expect(await tester.runAsync(() => db.loggedAmount(habit.id, currentDayKey())), amount);
      // ensureVisible on a calendar cell may move the stats tiles outside
      // the ListView's cached extent. Return to the top to assert the UI.
      tester.state<ScrollableState>(scrollable).position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text(streak), findsWidgets);
      expect(find.text(count), findsOneWidget);
    }

    expect(find.text('Current streak'), findsOneWidget);
    expect(find.text('Best streak'), findsOneWidget);
    expect(find.text('Completion'), findsOneWidget);
    expect(find.text('Total done'), findsOneWidget);
    expect(find.text('0 days'), findsWidgets);

    // Tap today on the calendar to log it.
    final todayCell = find.byKey(Key('day-${dayKey(startOfDay(DateTime.now()))}'));
    await tester.ensureVisible(todayCell);
    await tester.pumpAndSettle();
    await tester.tap(todayCell);
    await settle(tester);
    await verifyStreak(1, '1 day', '1 done');

    // Tap again to undo.
    await tester.ensureVisible(todayCell);
    await tester.pumpAndSettle();
    await tester.tap(todayCell);
    await settle(tester);
    await verifyStreak(0, '0 days', '0 done');

    // Switch the chart range.
    await tester.ensureVisible(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chart-week')), findsOneWidget);
    expect(find.text('0 days done out of 7 · average 0%'), findsOneWidget);
    // Touching and dragging over the bars must work without errors.
    await tester.tap(find.byKey(const Key('chart-week')));
    await tester.pump();
    await tester.drag(find.byKey(const Key('chart-week')), const Offset(120, 0));
    await tester.pump();
    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chart-year')), findsOneWidget);
    expect(find.text('0 days done in the last 12 months'), findsOneWidget);
    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chart-month')), findsOneWidget);

    // The habit started today, so there is no earlier month to go back to.
    final prev = tester.widget<IconButton>(find.byKey(const Key('calendar-prev')));
    expect(prev.onPressed, isNull);

    await tester.pageBack();
    await settle(tester);
    expect(find.text('DSA learning'), findsWidgets);
    await shutDown(tester, db);
  });
}

import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/ui/timer/timer_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

const _timeout = Timeout(Duration(seconds: 60));

Future<int> _seed(AppDatabase db, String name, {
  int target = 1, int step = 1, String unit = '', bool timed = false,
  bool limit = false, int? weekdayMask,
}) => db.insertHabit(HabitsCompanion.insert(
  name: name,
  iconKey: 'book',
  colorValue: 0xFFFF7848,
  createdAt: Value(addDays(currentDay(), -3)),
  dailyTarget: Value(target),
  stepSize: Value(step),
  unitLabel: Value(unit),
  taskType: Value(timed ? HabitTaskType.timed.index : HabitTaskType.normal.index),
  targetDurationSeconds: const Value(1800),
  limitMode: Value(limit),
  scheduleType: Value(weekdayMask == null ? ScheduleType.daily.index : ScheduleType.weekdays.index),
  weekdayMask: Value(weekdayMask ?? 127),
));

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = _key(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

Future<int> _amount(WidgetTester tester, AppDatabase db, int id, [DateTime? day]) async =>
    (await tester.runAsync(() => loadViewsOn(db, day ?? currentDay())))!
        .firstWhere((v) => v.habit.id == id).countToday;

void main() {
  testWidgets('one session logs a simple and counted habit, reveals completed and undoes', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    late int read, water;
    final db = await startApp(tester, seed: (db) async {
      read = await _seed(db, 'Reading');
      water = await _seed(db, 'Water', target: 1000, step: 250, unit: 'ml');
    });
    await _tap(tester, 'home-quick-check');
    expect(find.text('Quick check-in'), findsOneWidget);
    await _tap(tester, 'quick-complete-$read');
    expect(await _amount(tester, db, read), 1);
    expect(_key('quick-complete-$read'), findsNothing);
    await _tap(tester, 'quick-add-$water');
    expect(await _amount(tester, db, water), 250);
    await _tap(tester, 'quick-check-undo');
    expect(await _amount(tester, db, water), 0);
    expect(await _amount(tester, db, read), 1);
    await _tap(tester, 'quick-check-show-completed');
    expect(_key('quick-complete-$read'), findsOneWidget);
    await _tap(tester, 'quick-complete-$read');
    expect(await _amount(tester, db, read), 0);
    await _tap(tester, 'quick-check-done');
    expect(find.text('Quick check-in'), findsNothing);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('timed presets and custom durations add time, including a limit habit', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    late int focus, limit;
    final db = await startApp(tester, seed: (db) async {
      focus = await _seed(db, 'Focus', timed: true);
      limit = await _seed(db, 'Screen time', timed: true, limit: true);
    });
    await _tap(tester, 'home-quick-check');
    await _tap(tester, 'quick-add-5-$focus');
    expect(await _amount(tester, db, focus), 300);
    await _tap(tester, 'quick-custom-$focus');
    await tester.enterText(find.byType(TextField), '7');
    await tester.tap(find.text('Save'));
    await settle(tester);
    expect(await _amount(tester, db, focus), 720);
    // A limit-based habit is visible even while within its limit.
    await _tap(tester, 'quick-add-15-$limit');
    expect(await _amount(tester, db, limit), 900);
    await _tap(tester, 'quick-check-undo');
    expect(await _amount(tester, db, limit), 0);
    expect(await _amount(tester, db, focus), 720);
    await _tap(tester, 'quick-check-done');
    await shutDown(tester, db);
  });

  testWidgets('historical check-in only modifies the selected day and filters off days', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    final yesterday = addDays(currentDay(), -1);
    late int habit, off;
    final db = await startApp(tester, seed: (db) async {
      habit = await _seed(db, 'Journal');
      // Only due today, never on yesterday.
      off = await _seed(db, 'Weekly task', weekdayMask: 1 << (currentDay().weekday - 1));
    });
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    container.read(todayProvider.notifier).state = yesterday;
    await settle(tester);
    await _tap(tester, 'home-quick-check');
    expect(_key('quick-complete-$off'), findsNothing);
    await _tap(tester, 'quick-complete-$habit');
    expect(await _amount(tester, db, habit, yesterday), 1);
    expect(await _amount(tester, db, habit), 0);
    await _tap(tester, 'quick-check-done');
    await shutDown(tester, db);
  });

  testWidgets('a changed stored amount is never overwritten by a stale undo', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    late int count;
    final db = await startApp(tester, seed: (db) async {
      count = await _seed(db, 'Pages', target: 10);
    });
    await _tap(tester, 'home-quick-check');
    await _tap(tester, 'quick-add-$count');
    expect(await _amount(tester, db, count), 1);
    await tester.runAsync(() => db.setCompletion(habitId: count, day: currentDayKey(), amount: 3));
    await settle(tester);
    await _tap(tester, 'quick-check-undo');
    expect(await _amount(tester, db, count), 3);
    expect(find.text('Progress changed since this check-in. Nothing was overwritten.'), findsOneWidget);
    expect(_key('quick-check-undo'), findsNothing);
    // The next tap reads the fresh value and adds to it.
    await _tap(tester, 'quick-add-$count');
    expect(await _amount(tester, db, count), 4);
    await _tap(tester, 'quick-check-done');
    await shutDown(tester, db);
  });

  testWidgets('an active timer opens the timer screen instead of offering manual additions', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    late int id;
    final db = await startApp(tester, seed: (db) async {
      id = await _seed(db, 'Active focus', timed: true);
      await db.startTimer(id, DateTime.now());
      await db.pauseTimer(id, DateTime.now());
    });
    await _tap(tester, 'home-quick-check');
    expect(_key('quick-add-5-$id'), findsNothing);
    await _tap(tester, 'quick-timer-$id');
    expect(find.byType(TimerScreen), findsOneWidget);
    expect(await _amount(tester, db, id), 0);
    await shutDown(tester, db);
  });
}

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/ui/library/habit_library_model.dart';
import 'package:ember/ui/stats/habit_stats_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show startApp, settle, shutDown;

Future<int> _seed(AppDatabase db, String name, int order, {
  String category = '',
  DateTime? paused,
  DateTime? archived,
  DateTime? ended,
  int target = 1,
}) => db.insertHabit(HabitsCompanion.insert(
  name: name,
  iconKey: 'book',
  colorValue: 0xFFFF7848,
  sortOrder: Value(order),
  category: Value(category),
  createdAt: Value(addDays(currentDay(), -10)),
  pausedAt: Value(paused),
  archivedAt: Value(archived),
  endDate: Value(ended),
  dailyTarget: Value(target),
  unitLabel: Value(target == 1 ? '' : 'ml'),
));

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  test('search projects all statuses and normalizes category case and spaces', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final today = currentDay();
    final a = await _seed(db, 'Morning walk', 0, category: 'Health');
    final p = await _seed(db, 'Evening walk', 1, category: ' HEALTH ', paused: today);
    final r = await _seed(db, 'Reading', 2, category: 'Learning');
    final h = await _seed(db, 'Walk outside', 3, category: 'health', archived: today, ended: addDays(today, -1));
    final e = await _seed(db, 'Old walk', 4, category: 'Health', ended: addDays(today, -1));
    final blank = await _seed(db, 'Uncategorized habit', 5);
    final rows = await db.select(db.habits).get();
    final projection = LibraryProjection(rows, today, query: ' WALK   health ', category: 'health');
    expect(projection.categories['health'], 'Health');
    expect(projection.matches[LibraryStatus.active]!.map((h) => h.id), [a]);
    expect(projection.matches[LibraryStatus.paused]!.map((h) => h.id), [p]);
    expect(projection.matches[LibraryStatus.archived]!.map((h) => h.id), [h]);
    expect(projection.matches[LibraryStatus.ended]!.map((h) => h.id), [e]);
    expect(projection.all[LibraryStatus.active]!.map((h) => h.id), [a, r, blank]);
    expect(LibraryProjection(rows, today, query: '', category: '').matches[LibraryStatus.active]!.map((h) => h.id), [blank]);
  });

  test('sorts known progress first and translates streak units for comparison', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final day = await _seed(db, 'Zebra', 0);
    final week = await _seed(db, 'Apple', 1);
    final unknown = await _seed(db, 'Mango', 2);
    final rows = await db.select(db.habits).get();
    const daily = Streak(10, StreakUnit.days);
    const weekly = Streak(3, StreakUnit.weeks);
    final stats = {
      day: const HabitStats(currentStreak: daily, bestStreak: daily, completionRate: .9, completedPeriods: 9, totalPeriods: 10),
      week: const HabitStats(currentStreak: weekly, bestStreak: weekly, completionRate: .6, completedPeriods: 3, totalPeriods: 5),
    };
    expect(sortLibraryHabits(rows, LibraryStatus.active, LibrarySort.name).map((h) => h.id), [week, unknown, day]);
    expect(sortLibraryHabits(rows, LibraryStatus.active, LibrarySort.streak, stats: stats).map((h) => h.id), [week, day, unknown]);
    expect(sortLibraryHabits(rows, LibraryStatus.active, LibrarySort.completion, stats: stats).map((h) => h.id), [day, week, unknown]);
  });

  test('reorder only replaces active slots and rejects stale or filtered views', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final today = currentDay();
    final a = await _seed(db, 'First', 0);
    final e = await _seed(db, 'Ended', 1, ended: addDays(today, -1));
    final b = await _seed(db, 'Second', 2);
    final p = await _seed(db, 'Paused', 3, paused: today);
    final h = await _seed(db, 'Archived', 4, archived: today);
    final rows = await db.select(db.habits).get();
    List<int>? reorder(List<int> visible) => libraryReorder(
      persisted: rows, visible: visible, oldIndex: 0, newIndex: 1, today: today,
    );
    expect(reorder([a, b]), [b, e, a, p, h]);
    expect(reorder([a]), isNull);
    expect(reorder([b, a]), isNull);
  });

  testWidgets('library can search across tabs, filter categories and sort without changing saved order',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    late int walk, reading, old;
    final db = await startApp(tester, seed: (db) async {
      walk = await _seed(db, 'Walk', 0, category: 'Health');
      reading = await _seed(db, 'Read', 1, category: 'Learning');
      old = await _seed(db, 'Walk old', 2, category: ' HEALTH ', archived: currentDay());
    });
    await _tap(tester, 'main-nav-habits');
    await tester.enterText(find.byKey(const Key('library-search')), 'walk');
    await settle(tester);
    expect(find.text('Walk'), findsOneWidget);
    expect(find.text('Read'), findsNothing);
    expect(find.byKey(Key('library-drag-$walk')), findsNothing);
    expect(tester.widget<Tab>(find.byKey(const Key('library-tab-archived'))).text, 'Archived · 1');
    await _tap(tester, 'library-tab-archived');
    expect(find.byKey(Key('library-card-$old')), findsOneWidget);
    await _tap(tester, 'library-category');
    await tester.tap(find.widgetWithText(ListTile, 'Health'));
    await settle(tester);
    expect(find.byKey(Key('library-card-$old')), findsOneWidget);
    await _tap(tester, 'library-clear-filters');
    await _tap(tester, 'library-tab-active');
    await _tap(tester, 'library-sort');
    await tester.tap(find.widgetWithText(ListTile, 'Name (A–Z)'));
    await settle(tester);
    expect(find.byKey(Key('library-card-$reading')), findsOneWidget);
    expect(find.byKey(Key('library-drag-$reading')), findsNothing);
    final rows = (await tester.runAsync(() => db.select(db.habits).get()))!;
    expect(rows.singleWhere((h) => h.id == walk).sortOrder, 0);
    expect(rows.singleWhere((h) => h.id == reading).sortOrder, 1);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('library exposes progress and history, and pause/archive/restore preserve logs',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    late int id;
    final db = await startApp(tester, seed: (db) async {
      id = await _seed(db, 'Water', 0, category: 'Health', target: 500);
      await db.setCompletion(habitId: id, day: currentDayKey(), amount: 250);
    });
    await _tap(tester, 'main-nav-habits');
    expect(tester.widget<Text>(find.byKey(Key('library-day-$id'))).data, contains('250 / 500 ml'));
    expect(find.byKey(Key('library-streak-$id')), findsOneWidget);
    await _tap(tester, 'library-primary-$id');
    expect(find.byType(HabitStatsScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    await _tap(tester, 'library-menu-$id');
    await tester.tap(find.text('Pause'));
    await settle(tester);
    await _tap(tester, 'library-tab-paused');
    await _tap(tester, 'library-primary-$id');
    await _tap(tester, 'library-tab-active');
    await _tap(tester, 'library-menu-$id');
    await tester.tap(find.text('Archive'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Archive'));
    await settle(tester);
    await _tap(tester, 'library-tab-archived');
    await _tap(tester, 'library-primary-$id');
    await _tap(tester, 'library-tab-active');
    expect(tester.widget<Text>(find.byKey(Key('library-day-$id'))).data, contains('250 / 500 ml'));
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    expect(habit.pausedAt, isNull);
    expect(habit.archivedAt, isNull);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'add_habit_helpers.dart';
import 'home_flow_test.dart' show settle, shutDown, startApp;

Future<int> seedHabit(AppDatabase db, String name, String category) => db.insertHabit(
      HabitsCompanion.insert(
        name: name, category: Value(category), iconKey: 'book', colorValue: 0xFFFF6B2C,
        createdAt: Value(addDays(currentDay(), -1)),
      ),
    );

Future<void> chooseHealth(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('category-filter')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Health').last);
  await settle(tester);
}

void main() {
  const timeout = Timeout(Duration(seconds: 45));

  testWidgets('filtering updates the rings and Up Next while keeping whole-day progress',
      timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': true});
    final db = await startApp(tester, seed: (db) async {
      await seedHabit(db, 'Walk', 'Health');
      final id = await seedHabit(db, 'Study', 'Learning');
      await db.setCompletion(habitId: id, day: currentDayKey(), amount: 1);
      await seedHabit(db, 'Read', '');
    });
    expect(find.text('1 of 3 due habits done'), findsOneWidget);
    await chooseHealth(tester);
    expect(find.text('Walk'), findsNWidgets(2));
    expect(find.text('Study'), findsNothing);
    expect(find.text('Read'), findsNothing);
    expect(find.text('1 of 3 due habits done'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-pending')));
    await settle(tester);
    await tester.tap(find.byType(HabitTile));
    await settle(tester);
    expect(find.text('2 of 3 due habits done'), findsOneWidget);
    expect(find.text('No habits match these filters'), findsOneWidget);
    expect(find.text('All sparks lit'), findsNothing);
    await tester.tap(find.text('Clear filters'));
    await settle(tester);
    expect(find.text('Read'), findsWidgets);
    await tester.tap(find.byKey(const Key('filter-done')));
    await settle(tester);
    expect(find.text('Walk'), findsWidgets);
    expect(find.text('Study'), findsWidgets);
    expect(find.text('Read'), findsNothing);
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    container.read(todayProvider.notifier).state = addDays(currentDay(), -1);
    await settle(tester);
    expect(find.text('Read'), findsWidgets);
    expect(find.text('0 of 3 due habits done'), findsOneWidget);
    await shutDown(tester, db);
  });

  testWidgets('grouping is remembered independently of the Up Next fold choice',
      timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    final db = await startApp(tester, seed: (db) async {
      await seedHabit(db, 'Walk', 'Health');
      await seedHabit(db, 'Read', '');
    });
    expect(find.text('Health'), findsOneWidget);
    expect(find.text('Uncategorized'), findsOneWidget);
    await tester.tap(find.byKey(const Key('group-rings')));
    await settle(tester);
    expect(find.text('Health'), findsNothing);
    expect(find.byType(HabitTile), findsNWidgets(2));
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(prefs.getBool('group_rings'), isFalse);
    expect(prefs.getBool('up_next_open'), isFalse);
    await shutDown(tester, db);
  });

  testWidgets('reordering filtered habits leaves the hidden habit in its slot',
      timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'group_rings': false});
    final db = await startApp(tester, seed: (db) async {
      await seedHabit(db, 'Walk', 'Health');
      await seedHabit(db, 'Study', 'Learning');
      await seedHabit(db, 'Swim', 'Health');
    });
    expect(find.text('Health'), findsNothing);
    await chooseHealth(tester);
    final list = tester.widget<ReorderableListView>(find.byType(ReorderableListView));
    list.onReorderItem!(0, 1);
    await settle(tester);
    final habits = (await tester.runAsync(db.activeHabitsNow))!;
    expect(habits.map((h) => h.name), ['Swim', 'Study', 'Walk']);
    await shutDown(tester, db);
  });

  testWidgets('create a custom category and clear it from Edit habit',
      timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = await startApp(tester);
    await tester.tap(find.text('Add a habit'));
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Sketch');
    final field = find.byKey(const Key('habit-category'));
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Side projects');
    await createHabit(tester);
    expect((await tester.runAsync(db.activeHabitsNow))!.single.category, 'Side projects');
    await tester.longPress(find.text('Sketch').last);
    await settle(tester);
    await tester.tap(find.text('Edit habit'));
    await settle(tester);
    expect(tester.widget<TextField>(field).controller!.text, 'Side projects');
    await tester.tap(find.byTooltip('Clear category'));
    await tester.tap(find.text('Save changes'));
    await settle(tester);
    expect((await tester.runAsync(db.activeHabitsNow))!.single.category, '');
    await shutDown(tester, db);
  });
}

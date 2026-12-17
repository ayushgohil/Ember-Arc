import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

void main() {
  const timeout = Timeout(Duration(seconds: 45));

  testWidgets('open Insights, inspect two days and filter to one habit without logging',
      timeout: timeout, (tester) async {
    final today = currentDay();
    final db = await startApp(tester, seed: (db) async {
      final water = await db.insertHabit(HabitsCompanion.insert(
        name: 'Water', category: const Value('Health'), iconKey: 'water', colorValue: 0xFF5E9BFF,
        dailyTarget: const Value(500), unitLabel: const Value('ml'),
        createdAt: Value(addDays(today, -20)),
      ));
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Read', category: const Value('Learning'), iconKey: 'book', colorValue: 0xFF5E9BFF,
        createdAt: Value(addDays(today, -20)),
      ));
      await db.setCompletion(habitId: water, day: dayKey(today), amount: 250);
      await db.setCompletion(habitId: water, day: dayKey(addDays(today, -1)), amount: 500);
    });
    await tester.tap(find.byTooltip('Insights'));
    await settle(tester);
    expect(find.text('1 more goal met'), findsOneWidget);
    expect(find.text('Activity heatmap'), findsOneWidget);
    expect(find.byKey(Key('heat-${dayKey(addDays(today, 1))}')), findsNothing);
    final todayCell = find.byKey(Key('heat-${dayKey(today)}'));
    await tester.ensureVisible(todayCell);
    await tester.pumpAndSettle();
    await tester.tap(todayCell);
    await settle(tester);
    expect(find.text('250 / 500 ml'), findsOneWidget);
    await tester.tap(find.byTooltip('Next day'));
    await settle(tester);
    expect(find.text('250 / 500 ml'), findsOneWidget);
    await tester.tap(find.byTooltip('Previous day'));
    await settle(tester);
    expect(find.text('500 / 500 ml'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    final scope = find.byKey(const Key('insights-scope'));
    await tester.ensureVisible(scope);
    await tester.pumpAndSettle();
    await tester.tap(scope);
    await settle(tester);
    await tester.tap(find.text('Water').last);
    await settle(tester);
    expect(find.text('Total (ml)'), findsOneWidget);
    expect(find.text('750'), findsOneWidget);
    expect(find.text('Read'), findsNothing);
    expect(await tester.runAsync(() => db.select(db.completions).get()), hasLength(2));
    await shutDown(tester, db);
  });

  testWidgets('Home passes its selected day and category to Insights', timeout: timeout, (tester) async {
    final today = currentDay();
    final db = await startApp(tester, seed: (db) async {
      final id = await db.insertHabit(HabitsCompanion.insert(
        name: 'Read', category: const Value('Learning'), iconKey: 'book', colorValue: 1,
        createdAt: Value(addDays(today, -15)),
      ));
      await db.setCompletion(habitId: id, day: dayKey(today), amount: 1);
    });
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    container.read(todayProvider.notifier).state = addDays(today, -1);
    await settle(tester);
    await tester.tap(find.byKey(const Key('category-filter')));
    await settle(tester);
    await tester.tap(find.text('Learning').last);
    await settle(tester);
    await tester.tap(find.byTooltip('Insights'));
    await settle(tester);
    expect(find.text('Learning'), findsOneWidget);
    expect(find.text('Same number of goals met'), findsOneWidget);
    expect(find.byKey(Key('heat-${dayKey(today)}')), findsNothing);
    expect(find.byKey(Key('heat-${dayKey(addDays(today, -1))}')), findsOneWidget);
    await shutDown(tester, db);
  });

  testWidgets('habit stats opens the individual report on a narrow screen', timeout: timeout, (tester) async {
    final db = await startApp(tester, withHabit: true);
    await tester.longPress(find.text('DSA learning').last);
    await settle(tester);
    await tester.tap(find.text('Stats & history'));
    await settle(tester);
    await tester.tap(find.byTooltip('Habit insights'));
    await settle(tester);
    tester.view.physicalSize = const Size(320, 780);
    await settle(tester);
    expect(find.text('No earlier goals to compare'), findsOneWidget);
    expect(find.text('Total logged'), findsOneWidget);
    expect(find.text('Activity heatmap'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('the empty insights screen needs no saved habits', timeout: timeout, (tester) async {
    final db = await startApp(tester);
    await tester.tap(find.byTooltip('Insights'));
    await settle(tester);
    expect(find.textContaining('No habits in this period'), findsOneWidget);
    await shutDown(tester, db);
  });
}

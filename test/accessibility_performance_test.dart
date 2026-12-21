import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/day.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

void main() {
  testWidgets('habit cards support keyboard activation and named accessibility actions', (tester) async {
    var taps = 0;
    var details = 0;
    const name = 'Read a chapter of a very long book before breakfast';
    const status = '2 / 4 pages';
    final originalHighlight = FocusManager.instance.highlightStrategy;
    FocusManager.instance.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    addTearDown(() => FocusManager.instance.highlightStrategy = originalHighlight);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(2)),
            child: SizedBox(
              width: 240,
              child: HabitTile(
                name: name,
                icon: Icons.book_rounded,
                color: Colors.orange,
                progress: .5,
                streakLabel: '3d',
                streakActive: true,
                atRisk: true,
                statusLabel: status,
                actionLabel: strings.addHabitProgress(1, 'page'),
                onTap: () => taps++,
                onLongPress: () => details++,
              ),
            ),
          ),
        ),
      ),
    ));
    expect(tester.widget<Text>(find.text(name)).maxLines, isNull);
    expect(tester.widget<Text>(find.text(status)).maxLines, isNull);
    final semantic = tester.widgetList<Semantics>(find.descendant(
      of: find.byType(HabitTile), matching: find.byType(Semantics),
    )).firstWhere((widget) => widget.properties.label == name);
    expect(semantic.properties.hint, strings.addHabitProgress(1, 'page'));
    expect(semantic.properties.value, contains(strings.streakRiskLabel));
    final detailAction = semantic.properties.customSemanticsActions!.entries.single;
    expect(detailAction.key.label, strings.habitDetailsAction);
    detailAction.value();
    expect(details, 1);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    final focused = find.descendant(
      of: find.byType(HabitTile),
      matching: find.byWidgetPredicate((widget) =>
          widget is DecoratedBox &&
          widget.position == DecorationPosition.foreground &&
          widget.decoration is BoxDecoration &&
          (widget.decoration as BoxDecoration).border != null),
    );
    expect(focused, findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(taps, 2);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.f10);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(details, 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large dashboard builds nearby cards and logs a habit further down',
      timeout: const Timeout(Duration(seconds: 90)), (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    final today = currentDay();
    late int lastId;
    final db = await startApp(tester, seed: (db) async {
      for (var i = 0; i < 40; i++) {
        lastId = await db.insertHabit(HabitsCompanion.insert(
          name: 'Habit $i', iconKey: 'book', colorValue: 0xFFFF6B2C,
          sortOrder: Value(i), createdAt: Value(addDays(today, -1)),
        ));
      }
    });
    final last = find.byWidgetPredicate((widget) => widget is HabitTile && widget.name == 'Habit 39');
    expect(find.byType(HabitTile).evaluate().length, lessThan(40));
    expect(last, findsNothing);
    await tester.scrollUntilVisible(last, 350, scrollable: find.byType(Scrollable).first, maxScrolls: 80);
    await tester.pumpAndSettle();
    await tester.tap(last);
    await settle(tester);
    expect(await tester.runAsync(() => db.loggedAmount(lastId, dayKey(today))), 1);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  test('completion buckets are shared across dashboard dates and refreshed on writes', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(overrides: [databaseProvider.overrideWithValue(db)]);
    addTearDown(() async {
      container.dispose();
      await db.close();
    });
    final today = currentDay();
    final yesterday = addDays(today, -1);
    final id = await db.insertHabit(HabitsCompanion.insert(
      name: 'Read', iconKey: 'book', colorValue: 0xFFFF6B2C,
      createdAt: Value(addDays(today, -3)),
      dailyTarget: const Value(3),
    ));
    await db.setCompletion(habitId: id, day: dayKey(yesterday), amount: 2);
    await db.setCompletion(habitId: id, day: dayKey(today), amount: 1);
    await container.read(habitsProvider.future);
    await container.read(allHabitsProvider.future);
    await container.read(completionsProvider.future);
    await container.read(goalsProvider.future);
    await container.read(protectionsProvider.future);

    final live = container.read(liveTodayViewsProvider).requireValue.single;
    container.read(todayProvider.notifier).state = yesterday;
    final past = container.read(habitViewsProvider).requireValue.single;
    expect(live.countToday, 1);
    expect(past.countToday, 2);
    expect(past.history.amounts, same(live.history.amounts));
    expect(container.read(habitHistoryProvider(id))!.amounts, same(live.history.amounts));
    final direct = (await loadViewsOn(db, yesterday)).single;
    expect(direct.countToday, past.countToday);
    expect(direct.history.amounts, past.history.amounts);

    final refreshed = Completer<void>();
    final subscription = container.listen(completionsProvider, (_, next) {
      if (!refreshed.isCompleted && (next.valueOrNull?.any(
          (c) => c.habitId == id && c.day == dayKey(today) && c.amount == 3) ?? false)) {
        refreshed.complete();
      }
    });
    addTearDown(subscription.close);
    await db.setCompletion(habitId: id, day: dayKey(today), amount: 3);
    await refreshed.future.timeout(const Duration(seconds: 10));
    final updated = container.read(liveTodayViewsProvider).requireValue.single;
    expect(updated.countToday, 3);
    expect(updated.isDone, isTrue);
    expect(updated.history.amounts, isNot(same(live.history.amounts)));
    expect(container.read(habitHistoryProvider(id))!.amounts, same(updated.history.amounts));
    expect(live.history.amounts[dayKey(today)], 1);
  });
}

import 'package:drift/drift.dart' show Value;
import 'package:ember/core/day.dart';
import 'package:ember/data/database.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/ui/review/review_screen.dart';
import 'package:ember/ui/stats/habit_stats_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show startApp, settle, shutDown;

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

void main() {
  testWidgets('Home review reflects real amounts and saves existing day notes',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final today = currentDay();
    late int id;
    final db = await startApp(tester, seed: (db) async {
      id = await db.insertHabit(HabitsCompanion.insert(
        name: 'Read', iconKey: 'book', colorValue: 0xFFFF7848,
        dailyTarget: const Value(2), createdAt: Value(addDays(today, -10)),
      ));
      await db.setCompletion(habitId: id, day: dayKey(today), amount: 1);
      await db.setDayNote(day: dayKey(today), note: 'Existing note');
      await db.setNotePinned(day: dayKey(today), pinned: true);
    });

    await _tap(tester, 'home-review');
    expect(find.byType(ReviewScreen), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('review-daily-score'))).data, '0/1');
    expect(tester.widget<IconButton>(find.byKey(const Key('review-next'))).onPressed, isNull);
    expect(find.text('Existing note'), findsOneWidget);
    await _tap(tester, 'review-edit-reflection');
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Existing note');
    await tester.enterText(find.byType(TextField), 'A little progress matters.');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text('A little progress matters.'), findsOneWidget);
    final saved = (await tester.runAsync(() => db.select(db.dayNotes).getSingle()))!;
    expect(saved.day, dayKey(today));
    expect(saved.note, 'A little progress matters.');
    expect(saved.pinned, isTrue);
    expect(await tester.runAsync(() => db.select(db.completions).get()), hasLength(1));

    // The card drills into the same habit and date, without changing its log.
    final card = find.byKey(Key('review-habit-$id'));
    await tester.scrollUntilVisible(card, 180, scrollable: find.byType(Scrollable).first);
    await _tap(tester, 'review-habit-$id');
    final stats = tester.widget<HabitStatsScreen>(find.byType(HabitStatsScreen));
    expect(stats.habitId, id);
    expect(stats.initialDay, today);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('a stale quick reflection keeps the draft and the newer pinned note',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final today = currentDay();
    final db = await startApp(tester, seed: (db) async {
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Read', iconKey: 'book', colorValue: 0xFFFF7848,
        createdAt: Value(addDays(today, -1)),
      ));
      await db.setDayNote(day: dayKey(today), note: 'Original note');
      await db.setNotePinned(day: dayKey(today), pinned: true);
    });
    await _tap(tester, 'home-review');
    await _tap(tester, 'review-edit-reflection');
    await tester.enterText(find.byType(TextField), 'Unsaved reflection');
    await tester.runAsync(() => db.setDayNote(day: dayKey(today), note: 'Newer note'));
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await settle(tester);
    expect(find.text(strings.quickNoteConflict), findsOneWidget);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Unsaved reflection');
    final saved = (await tester.runAsync(() => db.select(db.dayNotes).getSingle()))!;
    expect(saved.note, 'Newer note');
    expect(saved.pinned, isTrue);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await settle(tester);
    await _tap(tester, 'review-edit-reflection');
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Newer note');
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await settle(tester);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('Progress opens weekly review with closed scores and date drilldown',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final today = currentDay();
    final previousMonday = addDays(startOfWeek(today), -7);
    final db = await startApp(tester, seed: (db) async {
      final id = await db.insertHabit(HabitsCompanion.insert(
        name: 'Walk', iconKey: 'walk', colorValue: 0xFFFF7848,
        createdAt: Value(previousMonday),
      ));
      for (var i = 0; i < 7; i++) {
        await db.setCompletion(habitId: id, day: dayKey(addDays(previousMonday, i)), amount: 1);
      }
      await db.setDayNote(day: dayKey(previousMonday), note: 'A fresh week');
    });
    await _tap(tester, 'main-nav-progress');
    await _tap(tester, 'progress-review');
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('review-weekly'))).selected, isTrue);
    expect(tester.widget<IconButton>(find.byKey(const Key('review-next'))).onPressed, isNull);
    await _tap(tester, 'review-previous');
    expect(tester.widget<Text>(find.byKey(const Key('review-weekly-score'))).data, '100%');
    final day = find.byKey(Key('review-week-day-${dayKey(previousMonday)}'));
    await tester.scrollUntilVisible(day, 180, scrollable: find.byType(Scrollable).first);
    await _tap(tester, 'review-week-day-${dayKey(previousMonday)}');
    expect(tester.widget<ChoiceChip>(find.byKey(const Key('review-daily'))).selected, isTrue);
    expect(tester.widget<Text>(find.byKey(const Key('review-daily-score'))).data, '1/1');
    expect(find.text('A fresh week'), findsOneWidget);
    await _tap(tester, 'review-current');
    expect(tester.widget<IconButton>(find.byKey(const Key('review-next'))).onPressed, isNull);

    tester.view.physicalSize = const Size(320, 780);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await settle(tester);
    await _tap(tester, 'review-weekly');
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

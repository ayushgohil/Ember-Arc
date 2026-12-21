import 'package:ember/core/day.dart';
import 'package:ember/core/journal.dart';
import 'package:ember/data/database.dart';
import 'package:ember/ui/notes/journal_editor_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show startApp, settle, shutDown;

Future<void> _tap(WidgetTester tester, String key, {bool scroll = false}) async {
  final finder = find.byKey(Key(key));
  if (scroll && finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 180, scrollable: find.byType(Scrollable).first);
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

Future<DayNote> _saved(WidgetTester tester, AppDatabase db) async =>
    (await tester.runAsync(() => db.select(db.dayNotes).getSingle()))!;

void main() {
  testWidgets('journal writes a new daily entry with optional prompts and opens the same entry',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final db = await startApp(tester);
    await _tap(tester, 'notes-button');
    await _tap(tester, 'journal-write-today');
    expect(find.byType(JournalEditorScreen), findsOneWidget);
    final writing = find.byKey(const Key('journal-writing'));
    await tester.enterText(writing, 'A small win');
    await tester.pump();
    expect(tester.widget<Text>(find.byKey(const Key('journal-word-count'))).data, '3 words');
    await _tap(tester, 'journal-prompt-win', scroll: true);
    final text = tester.widget<TextField>(writing).controller!.text;
    expect(text, 'A small win\n\nWhat went well today?\n');
    await _tap(tester, 'journal-save');
    final entry = await _saved(tester, db);
    expect(entry.day, currentDayKey());
    expect(entry.note, text.trim());
    await _tap(tester, 'journal-write-today');
    expect(tester.widget<TextField>(writing).controller!.text, text.trim());
    expect(tester.widget<TextButton>(find.byKey(const Key('journal-save'))).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('journal protects unsaved edits and requires confirmation before deleting a pinned entry',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final day = currentDayKey();
    final db = await startApp(tester, seed: (db) async {
      await db.setDayNote(day: day, note: 'Saved writing');
      await db.setNotePinned(day: day, pinned: true);
    });
    await _tap(tester, 'notes-button');
    await _tap(tester, 'journal-write-today');
    final writing = find.byKey(const Key('journal-writing'));
    await tester.enterText(writing, 'Unsaved changes');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Discard unsaved writing?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Keep writing'));
    await settle(tester);
    expect(tester.widget<TextField>(writing).controller!.text, 'Unsaved changes');
    await tester.binding.handlePopRoute();
    await settle(tester);
    await tester.tap(find.widgetWithText(FilledButton, 'Discard'));
    await settle(tester);
    expect((await _saved(tester, db)).note, 'Saved writing');
    expect((await _saved(tester, db)).pinned, isTrue);

    await _tap(tester, 'journal-write-today');
    await _tap(tester, 'journal-delete', scroll: true);
    expect(find.text('Delete this entry?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await settle(tester);
    expect((await _saved(tester, db)).note, 'Saved writing');
    await _tap(tester, 'journal-delete', scroll: true);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await settle(tester);
    expect(await tester.runAsync(() => db.select(db.dayNotes).get()), isEmpty);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('calendar navigates months and remains actionable at 320px with enlarged text',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final today = currentDay();
    final previous = DateTime(today.year, today.month - 1);
    final db = await startApp(tester, seed: (db) async {
      await db.setDayNote(day: dayKey(previous), note: 'Previous month entry');
      await db.setNotePinned(day: dayKey(previous), pinned: true);
    });
    await _tap(tester, 'notes-button');
    await _tap(tester, 'journal-pinned-only');
    expect(find.text('Previous month entry'), findsOneWidget);
    await _tap(tester, 'journal-calendar');
    await _tap(tester, 'journal-previous-month');
    expect(find.byKey(const Key('journal-calendar-grid')), findsOneWidget);
    await _tap(tester, 'journal-day-${dayKey(previous)}', scroll: true);
    expect(tester.widget<TextField>(find.byKey(const Key('journal-writing'))).controller!.text, 'Previous month entry');
    await tester.pageBack();
    await settle(tester);
    tester.view.physicalSize = const Size(320, 780);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await settle(tester);
    expect(find.byKey(const Key('journal-calendar-list')), findsOneWidget);
    final next = addDays(previous, 1);
    await _tap(tester, 'journal-day-${dayKey(next)}', scroll: true);
    expect(tester.widget<TextField>(find.byKey(const Key('journal-writing'))).controller!.text, isEmpty);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('editor prevents overwriting an entry changed by another view',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final day = currentDayKey();
    final db = await startApp(tester, seed: (db) => db.setDayNote(day: day, note: 'Original'));
    await _tap(tester, 'notes-button');
    await _tap(tester, 'journal-write-today');
    final writing = find.byKey(const Key('journal-writing'));
    await tester.enterText(writing, 'My draft');
    await tester.pump();
    await tester.runAsync(() => db.setDayNote(day: day, note: 'New saved entry'));
    await settle(tester);
    await _tap(tester, 'journal-save');
    expect(find.text('Entry changed elsewhere'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Keep writing'));
    await settle(tester);
    expect(tester.widget<TextField>(writing).controller!.text, 'My draft');
    expect((await _saved(tester, db)).note, 'New saved entry');
    await _tap(tester, 'journal-save');
    await tester.tap(find.widgetWithText(FilledButton, 'Reload entry'));
    await settle(tester);
    expect(tester.widget<TextField>(writing).controller!.text, 'New saved entry');
    expect(tester.widget<TextButton>(find.byKey(const Key('journal-save'))).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('review can open the journal and quick-edit an imported long entry without truncation',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final long = List.filled(journalDefaultNoteLimit + 50, 'x').join();
    final db = await startApp(tester, seed: (db) => db.setDayNote(day: currentDayKey(), note: long));
    await _tap(tester, 'home-review');
    await _tap(tester, 'review-edit-reflection', scroll: true);
    final dialog = tester.widget<TextField>(find.byType(TextField));
    expect(dialog.controller!.text, long);
    expect(dialog.maxLength, greaterThanOrEqualTo(long.length));
    await tester.tap(find.widgetWithText(TextButton, 'Cancel'));
    await settle(tester);
    await _tap(tester, 'review-open-journal', scroll: true);
    final writing = tester.widget<TextField>(find.byKey(const Key('journal-writing')));
    expect(writing.controller!.text, long);
    expect(writing.maxLength, greaterThanOrEqualTo(long.length));
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

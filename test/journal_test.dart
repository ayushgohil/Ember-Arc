import 'package:drift/native.dart';
import 'package:ember/core/journal.dart';
import 'package:ember/data/database.dart';
import 'package:ember/ui/notes/journal_model.dart';
import 'package:flutter_test/flutter_test.dart';

DayNote _note(String day, String note, {bool pinned = false}) =>
    DayNote(day: day, note: note, pinned: pinned);

void main() {
  test('journal groups pinned notes separately with newest month ordering and no duplicates', () {
    final rows = [
      _note('2026-03-01', 'A walk'),
      _note('2026-01-03', 'A walk in January'),
      _note('2026-04-01', 'New book'),
      _note('2025-12-31', 'A walk with a friend', pinned: true),
    ];
    final groups = journalGroups(rows, query: '', onlyPinned: false);
    expect(groups.map((g) => g.month), [null, DateTime(2026, 4), DateTime(2026, 3), DateTime(2026, 1)]);
    expect(groups.expand((g) => g.notes).map((n) => n.day), ['2025-12-31', '2026-04-01', '2026-03-01', '2026-01-03']);
    expect(journalGroups(rows, query: 'WALK friend', onlyPinned: false).single.notes.single.day, '2025-12-31');
    expect(journalGroups(rows, query: 'friend', onlyPinned: true).single.notes.single.pinned, isTrue);
    expect(journalGroups(rows, query: 'book', onlyPinned: true), isEmpty);
  });

  test('calendar preserves old and restored future entries without enabling new future notes', () {
    final today = DateTime(2026, 12, 21);
    final dates = JournalDates(today, [
      _note('2010-01-15', 'Old entry'),
      _note('2026-12-15', 'A prior day'),
      _note('2027-01-01', 'Restored from a different clock'),
    ]);
    expect(dates.first, DateTime(2010, 1, 15));
    expect(dates.last, DateTime(2027, 1, 1));
    expect(dates.available(today), isTrue);
    expect(dates.available(DateTime(2026, 12, 22)), isFalse);
    expect(dates.available(DateTime(2027, 1, 1)), isTrue);
    expect(dates.available(DateTime(2010, 1, 14)), isFalse);
    expect(dates.countInMonth(today), 1);
    expect(dates.clampMonth(DateTime(2027, 2)), DateTime(2027, 1));
    expect(shiftJournalMonth(today, 1), DateTime(2027, 1));
    expect(shiftJournalMonth(DateTime(2027, 1), -1), DateTime(2026, 12));
  });

  test('prompt insertion never replaces writing, adds no duplicate and respects the limit', () {
    const original = 'A good day.';
    const prompt = 'What did I learn?';
    final result = appendJournalPrompt(original, prompt, journalDefaultNoteLimit);
    expect(result, '$original\n\n$prompt\n');
    expect(appendJournalPrompt(result!, prompt, journalDefaultNoteLimit), result);
    expect(appendJournalPrompt(original, prompt, original.length), isNull);
    expect(journalWordCount('  One\n two\t three  '), 3);
    expect(journalWordCount('  \n'), 0);
  });

  test('atomic journal edits reject stale drafts and preserve pin metadata', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    const day = '2026-12-21';
    expect(await db.setDayNoteIfUnchanged(day: day, expected: '', note: 'First entry'), isTrue);
    await db.setNotePinned(day: day, pinned: true);
    expect(await db.setDayNoteIfUnchanged(day: day, expected: 'First entry', note: 'New entry'), isTrue);
    expect(await db.setDayNoteIfUnchanged(day: day, expected: 'First entry', note: 'Stale draft'), isFalse);
    final saved = await db.select(db.dayNotes).getSingle();
    expect(saved.note, 'New entry');
    expect(saved.pinned, isTrue);
    expect(await db.setDayNoteIfUnchanged(day: day, expected: 'First entry', note: ''), isFalse);
    expect(await db.setDayNoteIfUnchanged(day: day, expected: 'New entry', note: ''), isTrue);
    expect(await db.select(db.dayNotes).get(), isEmpty);
  });

  test('the full and quick editors can keep a longer existing entry intact', () {
    expect(journalNoteLimit('short'), journalDefaultNoteLimit);
    final imported = List.filled(journalDefaultNoteLimit + 100, 'a').join();
    expect(journalNoteLimit(imported), imported.length);
    expect(journalNoteLimit(imported, minimum: 1000), imported.length);
  });
}

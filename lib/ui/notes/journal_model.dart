import 'package:intl/intl.dart';

import '../../core/day.dart';
import '../../core/goals.dart' show parseDayKey;
import '../../data/database.dart';

/// Notes matching all query tokens, pinned first and newest within each group.
/// The saved text and local date remain unchanged.
List<DayNote> filterNotes(List<DayNote> notes, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  bool matches(DayNote n) {
    final text = '${n.note} ${DateFormat('EEEE d MMMM yyyy').format(parseDayKey(n.day))} ${n.day}'.toLowerCase();
    return words.every(text.contains);
  }
  return notes.where(matches).toList()
    ..sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return b.day.compareTo(a.day);
    });
}

DateTime journalMonth(DateTime date) => DateTime(date.year, date.month);
DateTime shiftJournalMonth(DateTime date, int delta) => DateTime(date.year, date.month + delta);

class JournalGroup {
  const JournalGroup({required this.month, required this.notes});
  /// Null represents the pinned group; pinned entries aren't repeated below.
  final DateTime? month;
  final List<DayNote> notes;
}

List<JournalGroup> journalGroups(List<DayNote> notes, {required String query, required bool onlyPinned}) {
  final filtered = filterNotes(notes, query);
  final pinned = filtered.where((note) => note.pinned).toList();
  final groups = <JournalGroup>[
    if (pinned.isNotEmpty) JournalGroup(month: null, notes: pinned),
  ];
  if (onlyPinned) return groups;
  final months = <DateTime, List<DayNote>>{};
  for (final note in filtered.where((note) => !note.pinned)) {
    (months[journalMonth(parseDayKey(note.day))] ??= []).add(note);
  }
  return [...groups, for (final entry in months.entries) JournalGroup(month: entry.key, notes: entry.value)];
}

class JournalDates {
  JournalDates(DateTime today, List<DayNote> notes)
      : today = startOfDay(today),
        entries = {for (final note in notes) note.day: note} {
    var earliest = DateTime(today.year - 10);
    var latest = this.today;
    for (final entry in notes) {
      final day = parseDayKey(entry.day);
      if (day.isBefore(earliest)) earliest = day;
      if (day.isAfter(latest)) latest = day;
    }
    first = earliest;
    last = latest;
  }
  final DateTime today;
  final Map<String, DayNote> entries;
  late final DateTime first;
  late final DateTime last;

  // Restored notes dated in the future remain reachable. New future entries
  // are unavailable; they are not allowed just because one future note exists.
  bool available(DateTime day) => !startOfDay(day).isBefore(first) &&
      (!startOfDay(day).isAfter(today) || entries.containsKey(dayKey(day)));
  DateTime clampMonth(DateTime date) {
    final month = journalMonth(date);
    final firstMonth = journalMonth(first);
    final lastMonth = journalMonth(last);
    return month.isBefore(firstMonth) ? firstMonth : month.isAfter(lastMonth) ? lastMonth : month;
  }

  int countInMonth(DateTime month) => entries.values.where((n) =>
      journalMonth(parseDayKey(n.day)) == journalMonth(month)).length;
}

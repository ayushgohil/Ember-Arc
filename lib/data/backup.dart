import 'dart:convert';

import '../core/day.dart';
import '../core/goals.dart';
import '../core/health.dart';
import '../core/habit_category.dart';
import '../core/streak.dart';
import 'database.dart';
import 'providers.dart';

/// Thrown when a backup file can't be read or isn't an Ember backup.
class BackupException implements Exception {
  BackupException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// What a restore brought in.
class RestoreSummary {
  const RestoreSummary({required this.habits, required this.days});
  final int habits;
  final int days;
}

const backupFormatVersion = 2;

/// Everything Ember stores, as one JSON document.
Future<String> exportBackupJson(AppDatabase db, {DateTime? now}) async {
  final data = <String, Object?>{
    'app': 'ember',
    'version': backupFormatVersion,
    'exportedAt': (now ?? DateTime.now()).toIso8601String(),
    'habits': [for (final r in await db.select(db.habits).get()) r.toJson()],
    'completions': [for (final r in await db.select(db.completions).get()) r.toJson()],
    'dayNotes': [for (final r in await db.select(db.dayNotes).get()) r.toJson()],
    'dayProtections': [for (final r in await db.protectionsNow()) r.toJson()],
    'habitChallenges': [for (final r in await db.select(db.habitChallenges).get()) r.toJson()],
    'habitGoals': [for (final r in await db.select(db.habitGoals).get()) r.toJson()],
  };
  return const JsonEncoder.withIndent('  ').convert(data);
}

/// The exact data shown for confirmation. Parsing never writes to the database.
class BackupPreview {
  BackupPreview._(this._habits, this._completions, this._notes, this._goals, this._protections, this._challenges);

  final List<Habit> _habits;
  final List<Completion> _completions;
  final List<DayNote> _notes;
  final List<HabitGoal> _goals;
  final List<DayProtection> _protections;
  final List<HabitChallenge> _challenges;

  int get protections => _protections.length;
  int get challenges => _challenges.length;

  int get habits => _habits.length;
  int get days => _completions.length;
  int get notes => _notes.length;

  Future<RestoreSummary> restore(AppDatabase db) async {
    await db.replaceAllData(
      habitRows: _habits,
      completionRows: _completions,
      noteRows: _notes,
      goalRows: _goals,
      protectionRows: _protections,
      challengeRows: _challenges,
    );
    return RestoreSummary(habits: habits, days: days);
  }
}

Future<RestoreSummary> restoreBackupJson(AppDatabase db, String source) async =>
    previewBackupJson(source).restore(db);

BackupPreview previewBackupJson(String source) {
  final Object? decoded;
  try {
    decoded = jsonDecode(source);
  } on FormatException {
    throw BackupException('This file is not a valid backup.');
  }
  if (decoded is! Map<String, dynamic> || decoded['app'] != 'ember') {
    throw BackupException('This is not an Ember backup file.');
  }
  final Map<String, dynamic> root = decoded;
  final version = root['version'];
  if (version is! int || version < 1 || version > backupFormatVersion) {
    throw BackupException('This backup was made by a newer version of Ember. Update the app and try again.');
  }

  List<T> rows<T>(String key, T Function(Map<String, dynamic>) parse) {
    final list = root[key];
    // Older files may have no goal history. Recreate it from the habits.
    if (key == 'habitGoals' && !root.containsKey(key)) return <T>[];
    if (version == 1 && (key == 'dayProtections' || key == 'habitChallenges') && !root.containsKey(key)) {
      return <T>[];
    }
    if (list is! List) throw BackupException('The backup is damaged ($key).');
    return [
      for (final item in list)
        if (item is Map<String, dynamic>) parse(item) else throw BackupException('The backup is damaged ($key).'),
    ];
  }

  final List<Habit> habitRows;
  final List<Completion> completionRows;
  final List<DayNote> noteRows;
  final List<HabitGoal> goalRows;
  final List<DayProtection> protectionRows;
  final List<HabitChallenge> challengeRows;
  try {
    // Backups made before a column existed don't have it; use its default.
    habitRows = rows('habits', (m) => Habit.fromJson({
      'smartReminders': false, 'healthMetric': 0, 'unitLabel': '', 'stepSize': 1, 'extraReminders': '',
      'sessionSeconds': 0, 'limitMode': false, 'linkUrl': '', 'writeToHealth': false,
      ...m,
      'category': m.containsKey('category') ? categoryLabel(m['category'] as String) : '',
    }));
    completionRows = rows('completions', Completion.fromJson);
    noteRows = rows('dayNotes', (m) => DayNote.fromJson({'pinned': false, ...m}));
    goalRows = rows('habitGoals', HabitGoal.fromJson);
    protectionRows = rows('dayProtections', DayProtection.fromJson);
    challengeRows = rows('habitChallenges', HabitChallenge.fromJson);
  } on BackupException {
    rethrow;
  } catch (_) {
    throw BackupException('The backup is damaged or incomplete.');
  }
  final known = {for (final h in habitRows) h.id};
  if (known.length != habitRows.length ||
      completionRows.any((c) => !known.contains(c.habitId)) ||
      protectionRows.any((p) => p.habitId != null && !known.contains(p.habitId)) ||
      challengeRows.any((c) => !known.contains(c.habitId)) ||
      goalRows.any((g) => !known.contains(g.habitId))) {
    throw BackupException('The backup is damaged (habits do not match their history).');
  }

  if (habitRows.isEmpty && noteRows.isEmpty) {
    throw BackupException('This backup is empty. Your data has not been changed.');
  }

  bool validDay(String key) {
    final parsed = DateTime.tryParse(key);
    return parsed != null && dayKey(parsed) == key;
  }

  final vacations = protectionRows.where((p) => p.habitId == null).toList()
    ..sort((a, b) => a.startsOn.compareTo(b.startsOn));
  for (var i = 1; i < vacations.length; i++) {
    if (vacations[i].startsOn.compareTo(vacations[i - 1].endsOn) <= 0) {
      throw BackupException('The backup contains overlapping vacations.');
    }
  }
  if (protectionRows.any((p) => !validDay(p.startsOn) || !validDay(p.endsOn) ||
          p.startsOn.compareTo(p.endsOn) > 0 || (p.habitId != null && p.startsOn != p.endsOn)) ||
      challengeRows.any((c) => !validDay(c.startsOn) || c.targetDays < 1) ||
      {for (final p in protectionRows) p.id}.length != protectionRows.length ||
      {for (final p in protectionRows) (p.habitId, p.startsOn)}.length != protectionRows.length ||
      {for (final c in challengeRows) (c.habitId, c.startsOn)}.length != challengeRows.length) {
    throw BackupException('The backup contains invalid time off or challenges.');
  }

  bool invalidSchedule(int type) => type < 0 || type >= ScheduleType.values.length;
  bool invalidTime(int hour, int minute) => hour < 0 || hour > 23 || minute < 0 || minute > 59;
  if (habitRows.any((h) =>
          h.name.trim().isEmpty || h.name.length > 60 || h.stepSize < 1 ||
          h.healthMetric < 0 || h.healthMetric >= HealthMetric.values.length ||
          h.intervalDays < 1 || targetForHabit(h) < 1 ||
          invalidTime(h.reminderHour, h.reminderMinute) ||
          invalidTime(h.partialNudgeHour, h.partialNudgeMinute) ||
          h.taskType < 0 || h.taskType >= HabitTaskType.values.length ||
          invalidSchedule(h.scheduleType) || hasEndedBefore(h.endDate, h.createdAt)) ||
      completionRows.any((c) => !validDay(c.day) || c.amount < 0 ||
          (c.checkInMinute != null && (c.checkInMinute! < 0 || c.checkInMinute! >= 1440))) ||
      noteRows.any((n) => !validDay(n.day)) ||
      goalRows.any((g) => !validDay(g.effectiveFrom) || invalidSchedule(g.scheduleType) ||
          g.target < 1 || g.intervalDays < 1) ||
      {for (final c in completionRows) c.id}.length != completionRows.length ||
      {for (final g in goalRows) g.id}.length != goalRows.length ||
      {for (final c in completionRows) (c.habitId, c.day)}.length != completionRows.length ||
      {for (final g in goalRows) (g.habitId, g.effectiveFrom)}.length != goalRows.length ||
      {for (final n in noteRows) n.day}.length != noteRows.length) {
    throw BackupException('The backup contains invalid or duplicate entries.');
  }
  return BackupPreview._(habitRows, completionRows, noteRows, goalRows, protectionRows, challengeRows);
}

String _csv(String value) =>
    value.contains(RegExp('[",\n\r]')) ? '"${value.replaceAll('"', '""')}"' : value;

/// One row per logged day: habit, date, amount, that day's goal and whether it was met.
Future<String> exportHistoryCsv(AppDatabase db) async {
  final habits = await db.select(db.habits).get();
  final goals = await db.select(db.habitGoals).get();
  final completions = await db.select(db.completions).get();
  final timelines = {for (final h in habits) h.id: timelineFor(h, goals)};
  final byId = {for (final h in habits) h.id: h};
  final sorted = [...completions]..sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      return byDay != 0 ? byDay : a.habitId.compareTo(b.habitId);
    });
  final out = StringBuffer('habit,date,amount,unit,goal,done\n');
  for (final c in sorted) {
    final habit = byId[c.habitId];
    if (habit == null) continue;
    final goal = timelines[habit.id]!.targetOn(parseDayKey(c.day));
    final timed = habit.taskType == HabitTaskType.timed.index;
    out.writeln([
      _csv(habit.name),
      c.day,
      c.amount,
      timed ? 'seconds' : 'times',
      goal,
      meetsGoal(c.amount, goal, limit: habit.limitMode) ? 'yes' : 'no',
    ].join(','));
  }
  return out.toString();
}

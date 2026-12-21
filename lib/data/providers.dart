import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/strings.dart';
import '../core/day.dart';
import '../core/goals.dart';
import '../core/habit_category.dart';
import '../core/protected_days.dart';
import '../core/streak.dart';
import '../health/health_writer.dart';
import '../core/timer.dart';
import 'database.dart';
import 'day_start.dart';
import 'reminder_data.dart';
import 'reminder_center.dart';
import '../notifications/habit_notification_service.dart';

final databaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});
final reminderRefreshProvider = Provider((ref) => ReminderRefreshQueue());
final todayProvider = StateProvider<DateTime>((ref) => currentDay());

/// Minutes after midnight when a new day begins. Changing it moves "today".
class DayStartController extends StateNotifier<int> {
  DayStartController(this._ref) : super(dayStartOffsetMinutes);
  final Ref _ref;

  Future<void> select(int minutes) async {
    final value = minutes.clamp(0, maxDayStartMinutes).toInt();
    dayStartOffsetMinutes = value;
    state = value;
    _ref.read(todayProvider.notifier).state = currentDay();
    await saveDayStart(value);
  }
}

final dayStartProvider = StateNotifierProvider<DayStartController, int>((ref) => DayStartController(ref));
final habitsProvider = StreamProvider<List<Habit>>((ref) => ref.watch(databaseProvider).watchActiveHabits());
final pausedHabitsProvider = StreamProvider<List<Habit>>((ref) => ref.watch(databaseProvider).watchPausedHabits());
final archivedHabitsProvider = StreamProvider<List<Habit>>((ref) => ref.watch(databaseProvider).watchArchivedHabits());
final allHabitsProvider = StreamProvider<List<Habit>>((ref) => ref.watch(databaseProvider).watchAllHabits());
final goalsProvider = StreamProvider<List<HabitGoal>>((ref) => ref.watch(databaseProvider).watchGoals());
final timersProvider = StreamProvider<List<ActiveTimer>>((ref) => ref.watch(databaseProvider).watchTimers());
final completionsProvider =StreamProvider<List<Completion>>((ref) => ref.watch(databaseProvider).watchAllCompletions());

final protectionsProvider = StreamProvider<List<DayProtection>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.dayProtections).watch();
});

final challengesProvider = StreamProvider<List<HabitChallenge>>((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.habitChallenges).watch();
});

class HabitView {
  const HabitView({
    required this.history,
    required this.countToday,
    required this.schedule,
    required this.target,
    this.atRisk = false,
    this.isProtected = false,
  });
  final HabitHistory history;
  Habit get habit => history.habit;
  final int countToday;
  HabitStats get stats => history.stats;
  final Schedule schedule;

  /// What counts as done on the viewed day (the goal in force on that day).
  final int target;
  Streak get streak => stats.currentStreak;

  /// Not doing this today would end its streak (only set when viewing today).
  final bool atRisk;
  final bool isProtected;
  bool isDueOn(DateTime day) => !history.protectedDays.contains(dayKey(day)) && schedule.isDue(day);
  bool get isDone => !(isProtected && countToday == 0) && meetsGoal(countToday, target, limit: habit.limitMode);

  /// The amount that a regular ring tap will save (including undoing a goal).
  int get amountAfterTap => isDone ? 0 : countToday + habit.stepSize;

  /// "750 / 2000 ml" while a counted habit is partly done, otherwise null.
  String? get progressText {
    if (habit.limitMode) return strings.usedOf(formatClock(countToday), formatClock(target));
    if (habit.taskType == HabitTaskType.timed.index || target <= 1 || countToday <= 0 || isDone) return null;
    final unit = habit.unitLabel.trim();
    return unit.isEmpty ? '$countToday / $target' : '$countToday / $target $unit';
  }
  double get progress => habit.limitMode ? (isDone ? 1.0 : 0.0) : target <= 0 ? 0 : (countToday / target).clamp(0.0, 1.0).toDouble();
}

/// What counts as "done" for a habit right now, from the habit's own columns.
int targetForHabit(Habit habit) =>
    habit.taskType == HabitTaskType.timed.index ? habit.targetDurationSeconds : habit.dailyTarget;

Schedule scheduleForHabit(Habit habit) => Schedule(
      type: ScheduleType.values[habit.scheduleType],
      weekdayMask: habit.weekdayMask,
      timesPerWeek: habit.timesPerWeek,
      intervalDays: habit.intervalDays,
      periodTarget: habit.periodTarget,
      anchorDate: habit.createdAt,
    );

/// The goals a habit has had over time. A habit with no recorded goals (which
/// should not happen) falls back to its current settings for every day.
GoalTimeline timelineFor(Habit habit, Iterable<HabitGoal> goals) {
  final mine = goals.where((g) => g.habitId == habit.id).toList();
  if (mine.isEmpty) {
    return GoalTimeline.single(target: targetForHabit(habit), schedule: scheduleForHabit(habit));
  }
  return GoalTimeline([
    for (final g in mine)
      GoalVersion(
        from: g.effectiveFrom,
        target: g.target,
        schedule: Schedule(
          type: ScheduleType.values[g.scheduleType],
          weekdayMask: g.weekdayMask,
          timesPerWeek: g.timesPerWeek,
          intervalDays: g.intervalDays,
          periodTarget: g.periodTarget,
          anchorDate: habit.createdAt,
        ),
      ),
  ]);
}

/// The day a habit's numbers are worked out to: today, or its last day once it
/// has ended, so finishing a habit never counts as missing the days after it.
DateTime _throughDay(Habit habit, DateTime today) {
  final end = habit.endDate;
  if (end == null || !hasEndedBefore(end, today)) return today;
  return startOfDay(end);
}

// Index each database emission once and share the result between Home,
// the real-today widget feed, historical dates and individual habit history.
typedef _CompletionIndex = Map<int, Map<String, int>>;
typedef _GoalIndex = Map<int, List<HabitGoal>>;

_CompletionIndex _indexCompletions(List<Completion> rows) {
  final grouped = <int, Map<String, int>>{};
  for (final row in rows) {
    (grouped[row.habitId] ??= {})[row.day] = row.amount;
  }
  return {
    for (final entry in grouped.entries)
      entry.key: Map<String, int>.unmodifiable(entry.value),
  };
}

_GoalIndex _indexGoals(List<HabitGoal> rows) {
  final grouped = <int, List<HabitGoal>>{};
  for (final row in rows) {
    (grouped[row.habitId] ??= []).add(row);
  }
  return grouped;
}

final _completionIndexProvider = Provider<AsyncValue<_CompletionIndex>>((ref) =>
    ref.watch(completionsProvider).whenData(_indexCompletions));
final _goalIndexProvider = Provider<AsyncValue<_GoalIndex>>((ref) =>
    ref.watch(goalsProvider).whenData(_indexGoals));

AsyncValue<List<HabitView>> _viewsFor(
  AsyncValue<List<Habit>> h,
  AsyncValue<_CompletionIndex> c,
  AsyncValue<_GoalIndex> g,
  AsyncValue<List<DayProtection>> p,
  DateTime day,
) {
  final error = h.error ?? c.error ?? g.error ?? p.error;
  if (error != null) return AsyncValue.error(error, StackTrace.current);
  final habits = h.valueOrNull;
  final completions = c.valueOrNull;
  final goals = g.valueOrNull;
  final protections = p.valueOrNull;
  if (habits == null || completions == null || goals == null || protections == null) return const AsyncValue.loading();
  final key = dayKey(day);
  return AsyncValue.data([
    for (final habit in habits)
      // A habit doesn't exist before it started or after it ended.
      if (hasStartedBy(habit.createdAt, day) && !hasEndedBefore(habit.endDate, day))
        _view(
          habit, timelineFor(habit, goals[habit.id] ?? const []),
          completions[habit.id] ?? const {}, day, key, protectionFor(protections, habit.id),
        ),
  ]);
}

/// The habits as they look on [day], read straight from [db]. Used where no
/// providers exist, such as the home-screen widget's background tap.
Future<List<HabitView>> loadViewsOn(AppDatabase db, DateTime day) async {
  return db.transaction(() async {
    final habits = (await db.activeHabitsNow()).where((h) =>
        hasStartedBy(h.createdAt, day) && !hasEndedBefore(h.endDate, day)).toList();
    if (habits.isEmpty) return <HabitView>[];
    final ids = habits.map((h) => h.id).toList();
    final completions = await (db.select(db.completions)..where((c) => c.habitId.isIn(ids))).get();
    final goals = await (db.select(db.habitGoals)..where((g) => g.habitId.isIn(ids))).get();
    return _viewsFor(
      AsyncValue.data(habits), AsyncValue.data(_indexCompletions(completions)), AsyncValue.data(_indexGoals(goals)),
      AsyncValue.data(await db.protectionsNow()), day,
    ).requireValue;
  });
}

/// The habits as they look on the day being viewed on Home.
final habitViewsProvider = Provider<AsyncValue<List<HabitView>>>((ref) {
  final selected = ref.watch(todayProvider);
  if (selected == currentDay()) return ref.watch(liveTodayViewsProvider);
  return _viewsFor(
    ref.watch(habitsProvider),
    ref.watch(_completionIndexProvider),
    ref.watch(_goalIndexProvider),
    ref.watch(protectionsProvider),
    selected,
  );
});

/// The habits as they look on the real current day, whatever day Home is
/// showing. Feeds the home-screen widget and the launcher shortcuts.
final liveTodayViewsProvider = Provider<AsyncValue<List<HabitView>>>((ref) {
  ref.watch(dayStartProvider);
  return _viewsFor(
    ref.watch(habitsProvider),
    ref.watch(_completionIndexProvider),
    ref.watch(_goalIndexProvider),
    ref.watch(protectionsProvider),
    currentDay(),
  );
});

HabitView _view(Habit habit, GoalTimeline timeline, Map<String, int> amounts, DateTime day, String key, ProtectedDays protectedDays) {
  final isToday = key == currentDayKey();
  final history = buildHistory(habit, timeline, amounts, day, protectedDays: protectedDays);
  return HabitView(
    isProtected: protectedDays.contains(key),
    atRisk: isToday &&
        !habit.limitMode &&
        streakAtRisk(
          schedule: timeline.latest.schedule,
          doneDays: history.doneDays,
          protectedDays: protectedDays,
          createdAt: habit.createdAt,
          today: day,
          taskType: HabitTaskType.values[habit.taskType],
          twoDayRule: habit.twoDayRule,
        ),
    history: history,
    countToday: amounts[key] ?? 0,
    schedule: timeline.scheduleOn(day),
    target: timeline.targetOn(day),
  );
}

/// Everything the stats screen needs about one habit, as of today.
class HabitHistory {
  const HabitHistory({
    required this.habit,
    required this.amounts,
    required this.stats,
    required this.timeline,
    required this.doneDays,
    this.protectedDays = const ProtectedDays(),
  });
  final ProtectedDays protectedDays;
  final Habit habit;
  final Map<String, int> amounts;
  final HabitStats stats;
  final GoalTimeline timeline;

  /// The goal now.
  Schedule get schedule => timeline.latest.schedule;
  int get target => timeline.latest.target;
  int targetOn(DateTime day) => timeline.targetOn(day);
  Schedule scheduleOn(DateTime day) => timeline.scheduleOn(day);

  /// Days that count as done under their historical targets.
  final Set<String> doneDays;
  int get totalDone => doneDays.length;
}

HabitHistory buildHistory(Habit habit, GoalTimeline timeline, Map<String, int> amounts, DateTime today,
    {ProtectedDays protectedDays = const ProtectedDays()}) {
  final through = _throughDay(habit, today);
  final done = habit.limitMode
      ? timeline.underLimitDays(amounts, habit.createdAt, through)
      : timeline.doneDays(amounts);
  if (habit.limitMode && !protectedDays.isEmpty) {
    done.removeWhere((key) => (amounts[key] ?? 0) == 0 && protectedDays.contains(key));
  }
  return HabitHistory(
    protectedDays: protectedDays,
    habit: habit,
    amounts: amounts,
    stats: calculateHabitStats(
      protectedDays: protectedDays,
      schedule: timeline.latest.schedule,
      doneDays: done,
      createdAt: habit.createdAt,
      today: through,
      taskType: HabitTaskType.values[habit.taskType],
      twoDayRule: habit.twoDayRule,
      dayProgress: habit.limitMode
          ? {for (final key in done) key: 1.0}
          : timeline.progressByDay(amounts),
    ),
    timeline: timeline,
    doneDays: done,
  );
}

/// Live history for one habit (by id). Null while loading or if it is gone.
/// Drop unused family instances when detail or library cards leave the screen.
final habitHistoryProvider = Provider.autoDispose.family<HabitHistory?, int>((ref, id) {
  ref.watch(dayStartProvider);
  final today = currentDay();
  final habits = ref.watch(allHabitsProvider).valueOrNull;
  final completions = ref.watch(_completionIndexProvider).valueOrNull;
  final goals = ref.watch(_goalIndexProvider).valueOrNull;
  final protections = ref.watch(protectionsProvider).valueOrNull;
  if (habits == null || completions == null || goals == null || protections == null) return null;
  final matches = habits.where((h) => h.id == id);
  if (matches.isEmpty) return null;
  return buildHistory(matches.first, timelineFor(matches.first, goals[id] ?? const []), completions[id] ?? const {}, today,
      protectedDays: protectionFor(protections, id));
});

class HabitActions {
  HabitActions(this._db);
  final AppDatabase _db;
  Future<void> setAmount(HabitView view, DateTime day, int amount) async {
    await _db.setCompletion(
      habitId: view.habit.id, day: dayKey(day), amount: amount,
      checkedInAt: view.habit.smartReminders ? DateTime.now() : null,
    );
    await mirrorToHealth(view.habit, view.countToday, amount, day);
  }
  /// Sets what was logged for a habit on any day (used by the calendar).
  Future<void> setDayAmount(int habitId, DateTime day, int amount) =>
      _db.setCompletion(habitId: habitId, day: dayKey(day), amount: amount);
  Future<void> tap(HabitView view, DateTime day) =>
      setAmount(view, day, view.amountAfterTap);
  Future<void> setTimedProgress(HabitView view, DateTime day, int seconds) =>
      setAmount(view, day, seconds);
  Future<String?> loadNote(DateTime day) =>
      _db.getDayNote(day: dayKey(day));
  Future<void> saveNote(DateTime day, String note) =>
      _db.setDayNote(day: dayKey(day), note: note);

  Future<bool> saveNoteIfUnchanged(DateTime day, String expected, String note) =>
      _db.setDayNoteIfUnchanged(day: dayKey(day), expected: expected, note: note);
  Future<void> setNotePinned(String day, bool pinned) => _db.setNotePinned(day: day, pinned: pinned);
  Future<int> add({
    required String name, required String iconKey, required int colorValue,
    required Schedule schedule, required int dailyTarget, required int sortOrder,
    HabitTaskType taskType = HabitTaskType.normal, bool twoDayRule = false,
    int targetDurationSeconds = 1800,
    bool smartReminders = false,
    bool reminderEnabled = false, int reminderHour = 20, int reminderMinute = 0,
    bool partialNudgeEnabled = false, int partialNudgeHour = 21, int partialNudgeMinute = 0,
    DateTime? startDate,
    int healthMetric = 0,
    String unitLabel = '',
    int stepSize = 1,
    String extraReminders = '',
    int sessionSeconds = 0,
    bool limitMode = false,
    String linkUrl = '',
    bool writeToHealth = false,
    DateTime? endDate,
    String category = '',
  }) => _db.insertHabit(HabitsCompanion.insert(
    category: Value(categoryLabel(category)),
    name: name, iconKey: iconKey, colorValue: colorValue, healthMetric: Value(healthMetric),
    unitLabel: Value(unitLabel), stepSize: Value(stepSize), extraReminders: Value(extraReminders), sessionSeconds: Value(sessionSeconds), limitMode: Value(limitMode), linkUrl: Value(linkUrl), writeToHealth: Value(writeToHealth),
    createdAt: startDate == null ? const Value.absent() : Value(startDate),
    endDate: Value(endDate),
    scheduleType: Value(schedule.type.index), weekdayMask: Value(schedule.weekdayMask),
    timesPerWeek: Value(schedule.timesPerWeek), dailyTarget: Value(dailyTarget),
    sortOrder: Value(sortOrder), taskType: Value(taskType.index),
    twoDayRule: Value(twoDayRule), intervalDays: Value(schedule.intervalDays),
    periodTarget: Value(schedule.periodTarget), targetDurationSeconds: Value(targetDurationSeconds),
    smartReminders: Value(smartReminders),
    reminderEnabled: Value(reminderEnabled), reminderHour: Value(reminderHour), reminderMinute: Value(reminderMinute),
    partialNudgeEnabled: Value(partialNudgeEnabled), partialNudgeHour: Value(partialNudgeHour), partialNudgeMinute: Value(partialNudgeMinute),
  ));
  Future<void> edit({
    required int id, required String name, required String iconKey, required int colorValue,
    required Schedule schedule, required int dailyTarget, required HabitTaskType taskType,
    required bool twoDayRule, required int targetDurationSeconds,
    bool? smartReminders,
    required bool reminderEnabled, required int reminderHour, required int reminderMinute,
    required bool partialNudgeEnabled, required int partialNudgeHour, required int partialNudgeMinute,
    DateTime? startDate,
    bool applyToWholeHistory = false,
    int healthMetric = 0,
    String unitLabel = '',
    int stepSize = 1,
    String extraReminders = '',
    int sessionSeconds = 0,
    bool limitMode = false,
    String linkUrl = '',
    bool writeToHealth = false,
    DateTime? endDate,
    String? category,
  }) async {
    final before = await (_db.select(_db.habits)..where((h) => h.id.equals(id))).getSingleOrNull();
    await _db.updateHabit(id, HabitsCompanion(
    category: category == null ? const Value.absent() : Value(categoryLabel(category)),
    name: Value(name), iconKey: Value(iconKey), colorValue: Value(colorValue), healthMetric: Value(healthMetric),
    unitLabel: Value(unitLabel), stepSize: Value(stepSize), extraReminders: Value(extraReminders), sessionSeconds: Value(sessionSeconds), limitMode: Value(limitMode), linkUrl: Value(linkUrl), writeToHealth: Value(writeToHealth),
    createdAt: startDate == null ? const Value.absent() : Value(startDate),
    endDate: Value(endDate),
    scheduleType: Value(schedule.type.index), weekdayMask: Value(schedule.weekdayMask),
    timesPerWeek: Value(schedule.timesPerWeek), intervalDays: Value(schedule.intervalDays),
    periodTarget: Value(schedule.periodTarget), dailyTarget: Value(dailyTarget),
    taskType: Value(taskType.index), twoDayRule: Value(twoDayRule),
    targetDurationSeconds: Value(targetDurationSeconds),
    smartReminders: smartReminders == null ? const Value.absent() : Value(smartReminders),
    reminderEnabled: Value(reminderEnabled), reminderHour: Value(reminderHour), reminderMinute: Value(reminderMinute),
    partialNudgeEnabled: Value(partialNudgeEnabled), partialNudgeHour: Value(partialNudgeHour), partialNudgeMinute: Value(partialNudgeMinute),
    ));
    if (before == null) return;
    final goalChanged = before.taskType != taskType.index ||
        targetForHabit(before) != (taskType == HabitTaskType.timed ? targetDurationSeconds : dailyTarget) ||
        before.scheduleType != schedule.type.index ||
        before.weekdayMask != schedule.weekdayMask ||
        before.timesPerWeek != schedule.timesPerWeek ||
        before.intervalDays != schedule.intervalDays ||
        before.periodTarget != schedule.periodTarget;
    if (!goalChanged) return;
    if (applyToWholeHistory) {
      await _db.collapseGoals(id);
    } else {
      // Past days keep the goal they had; the new one starts today.
      await _db.recordGoalFrom(id, currentDayKey());
    }
  }

  Future<bool> updateReminderConfiguration(
    int id, ReminderConfiguration before, ReminderConfiguration next,
  ) async {
    final saved = await saveReminderConfiguration(_db, id, before, next, DateTime.now());
    if (saved) await _syncReminder(id);
    return saved;
  }

  Future<void> _syncReminder(int id) async {
    final habit = await (_db.select(_db.habits)..where((h) => h.id.equals(id))).getSingleOrNull();
    if (habit == null) {
      await HabitNotificationService.instance.cancelHabit(id);
    } else {
      await HabitNotificationService.instance.syncHabit(
        habit, protections: await _db.protectionsNow(), progress: await ReminderData.forHabit(_db, id),
      );
    }
  }

  Future<void> _syncTimerNotification(int habitId) async {
    final timer = await _db.getTimer(habitId);
    final habit = await (_db.select(_db.habits)..where((h) => h.id.equals(habitId))).getSingleOrNull();
    if (timer == null || habit == null) {
      await HabitNotificationService.instance.cancelTimer(habitId);
    } else {
      await HabitNotificationService.instance.showTimer(
        habit,
        AppDatabase.stateOf(timer),
        alerts: await _db.timerAlerts(habitId, DateTime.now()),
      );
    }
  }

  /// Saves what a running or paused timer has counted and removes it. Used
  /// when a habit is archived or paused, so no time is lost.
  Future<void> _endTimer(int habitId) async {
    if (await _db.getTimer(habitId) == null) return;
    await _db.finishTimer(habitId, DateTime.now());
    await _syncTimerNotification(habitId);
  }

  /// Starts a timer, or resumes a paused one.
  Future<void> startTimer(int habitId) async {
    await _db.startTimer(habitId, DateTime.now());
    await _syncTimerNotification(habitId);
  }

  Future<void> pauseTimer(int habitId) async {
    await _db.pauseTimer(habitId, DateTime.now());
    await _syncTimerNotification(habitId);
  }

  /// Saves the timer's time to its day. Returns the seconds saved.
  Future<int> finishTimer(int habitId) async {
    final seconds = await _db.finishTimer(habitId, DateTime.now());
    await _syncTimerNotification(habitId);
    return seconds;
  }

  Future<void> discardTimer(int habitId) async {
    await _db.discardTimer(habitId);
    await _syncTimerNotification(habitId);
  }

  Future<void> archive(int id) async {
    await _endTimer(id);
    await _db.archiveHabit(id);
    await _syncReminder(id);
  }

  Future<void> restore(int id) async {
    await _db.restoreHabit(id);
    await _syncReminder(id);
  }

  Future<void> pause(int id) async {
    await _endTimer(id);
    await _db.pauseHabit(id);
    await _syncReminder(id);
  }

  Future<void> resume(int id) async {
    await _db.resumeHabit(id);
    await _syncReminder(id);
  }
  Future<void> reorder(List<int> ids) => _db.reorderHabits(ids);
  Future<void> delete(int id) async {
    await _db.deleteHabit(id);
    await HabitNotificationService.instance.cancelHabit(id);
    await HabitNotificationService.instance.cancelTimer(id);
  }
}
/// Every day note, newest first.
final allNotesProvider = StreamProvider<List<DayNote>>((ref) => ref.watch(databaseProvider).watchNotes());

final habitActionsProvider = Provider<HabitActions>((ref) => HabitActions(ref.watch(databaseProvider)));

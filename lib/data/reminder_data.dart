import 'package:drift/drift.dart';

import '../core/day.dart';
import '../core/goals.dart';
import '../core/protected_days.dart';
import '../core/reminder_plan.dart';
import '../core/streak.dart';
import 'database.dart';
import 'providers.dart' show scheduleForHabit, targetForHabit;

/// Shared by the foreground, the daily renewal job and notification actions.
class ReminderData {
  const ReminderData({this.amount = 0, this.checkIns = const {}});
  final int amount;
  final Map<String, int> checkIns;

  static Map<int, ReminderData> group(Iterable<Completion> rows, DateTime now) {
    final today = currentDayKey(now);
    final first = dayKey(addDays(currentDay(now), -learningDays));
    final amounts = <int, int>{};
    final samples = <int, Map<String, int>>{};
    for (final row in rows) {
      if (row.day == today) amounts[row.habitId] = row.amount;
      final minute = row.checkInMinute;
      if (minute == null || row.amount <= 0 || row.day.compareTo(first) < 0 || row.day.compareTo(today) > 0) {
        continue;
      }
      (samples[row.habitId] ??= {})[row.day] = minute;
    }
    return {
      for (final id in {...amounts.keys, ...samples.keys})
        id: ReminderData(amount: amounts[id] ?? 0, checkIns: samples[id] ?? const {}),
    };
  }

  static Future<Map<int, ReminderData>> load(AppDatabase db, DateTime now, {int? habitId}) async {
    final first = dayKey(addDays(currentDay(now), -learningDays));
    final query = db.select(db.completions)..where((c) => c.day.isBiggerOrEqualValue(first));
    if (habitId != null) query.where((c) => c.habitId.equals(habitId));
    return group(await query.get(), now);
  }

  static Future<ReminderData> forHabit(AppDatabase db, int id) async =>
      (await load(db, DateTime.now(), habitId: id))[id] ?? const ReminderData();

  bool done(Habit habit) => meetsGoal(amount, targetForHabit(habit), limit: habit.limitMode);

  bool canRemindToday(Habit habit, DateTime now, ProtectedDays protectedDays) {
    final day = currentDay(now);
    return needsReminder(habit, now) &&
        hasStartedBy(habit.createdAt, day) &&
        scheduleForHabit(habit).isDue(day) &&
        !protectedDays.contains(dayKey(day)) &&
        !done(habit);
  }

  List<PlannedReminder> plan(Habit habit, DateTime now, ProtectedDays protectedDays) {
    if (!needsReminder(habit, now)) return const [];
    return planReminders(
      now: now, schedule: scheduleForHabit(habit),
      startDate: habit.createdAt, endDate: habit.endDate,
      hour: habit.reminderHour, minute: habit.reminderMinute,
      nudgeEnabled: habit.partialNudgeEnabled,
      nudgeHour: habit.partialNudgeHour, nudgeMinute: habit.partialNudgeMinute,
      extraTimes: parseExtraReminders(habit.extraReminders),
      protectedDays: protectedDays, doneToday: done(habit),
      checkIns: habit.smartReminders ? checkIns : const {},
    );
  }
}

bool needsReminder(Habit h, DateTime now) =>
    h.reminderEnabled && h.archivedAt == null && h.pausedAt == null && !hasEndedBefore(h.endDate, currentDay(now));

bool canMarkDone(Habit h) => h.healthMetric == 0 && !h.limitMode;

typedef ReminderAction = ({Habit habit, DateTime? snooze, int before});

/// Validate the live record inside the same transaction as Done. A dismissed
/// or delayed button must never lower progress or mark a different date.
Future<ReminderAction?> applyReminderAction(
  AppDatabase db, String action, String payload, DateTime now,
) async {
  final id = reminderHabitId(payload, now);
  if (id == null) return null;
  final delay = action.startsWith('snooze_') ? int.tryParse(action.substring(7)) : null;
  final later = delay == null ? null : snoozeTime(now, delay);
  if (action != 'done' && later == null) return null;
  return db.transaction(() async {
    final habit = await (db.select(db.habits)..where((h) => h.id.equals(id))).getSingleOrNull();
    if (habit == null) return null;
    final key = currentDayKey(now);
    final before = await db.loggedAmount(id, key);
    final protections = protectionFor(await db.protectionsNow(), id);
    if (!ReminderData(amount: before).canRemindToday(habit, now, protections)) return null;
    if (action == 'done') {
      if (!canMarkDone(habit)) return null;
      if (habit.taskType == HabitTaskType.timed.index && await db.getTimer(id) != null) return null;
      await db.setCompletion(
        habitId: id, day: key, amount: targetForHabit(habit),
        checkedInAt: habit.smartReminders ? now : null,
      );
    }
    return (habit: habit, snooze: later, before: before);
  });
}

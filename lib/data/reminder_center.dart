import 'package:drift/drift.dart';

import '../core/day.dart';
import '../core/reminder_plan.dart';
import 'database.dart';
import 'providers.dart' show scheduleForHabit;
import 'reminder_data.dart';

/// A snapshot of only the fields owned by the reminder editor. Leaving all
/// other columns absent prevents a reminder edit from modifying goal history.
typedef ReminderConfiguration = ({
  bool enabled,
  bool smart,
  int hour,
  int minute,
  bool nudge,
  int nudgeHour,
  int nudgeMinute,
  String extras,
});

ReminderConfiguration reminderConfiguration(Habit h) => (
  enabled: h.reminderEnabled,
  smart: h.smartReminders,
  hour: h.reminderHour,
  minute: h.reminderMinute,
  nudge: h.partialNudgeEnabled,
  nudgeHour: h.partialNudgeHour,
  nudgeMinute: h.partialNudgeMinute,
  extras: h.extraReminders,
);

ReminderConfiguration toggleReminder(ReminderConfiguration c, bool enabled) => (
  enabled: enabled, smart: c.smart, hour: c.hour, minute: c.minute,
  nudge: c.nudge, nudgeHour: c.nudgeHour, nudgeMinute: c.nudgeMinute, extras: c.extras,
);

bool canEditReminder(Habit h, DateTime now) =>
    h.archivedAt == null && h.pausedAt == null &&
    !hasEndedBefore(h.endDate, currentDay(now));

/// Compare the original configuration inside the write transaction. A stale
/// editor must not overwrite another edit or reactivate an inactive habit.
Future<bool> saveReminderConfiguration(
  AppDatabase db, int id, ReminderConfiguration before,
  ReminderConfiguration next, DateTime now,
) => db.transaction(() async {
  final live = await (db.select(db.habits)..where((h) => h.id.equals(id))).getSingleOrNull();
  if (live == null || !canEditReminder(live, now) ||
      reminderConfiguration(live) != before) {
    return false;
  }
  bool valid(int hour, int minute) => hour >= 0 && hour < 24 && minute >= 0 && minute < 60;
  if (!valid(next.hour, next.minute) || !valid(next.nudgeHour, next.nudgeMinute)) return false;
  // Preserve previously stored times when toggling off. New edits produce
  // canonical, deduplicated extra times via the same parser as the scheduler.
  final extras = next.extras == before.extras
      ? before.extras : formatExtraReminders(parseExtraReminders(next.extras));
  await db.updateHabit(id, HabitsCompanion(
    reminderEnabled: Value(next.enabled),
    smartReminders: Value(next.smart && canMarkDone(live)),
    reminderHour: Value(next.hour), reminderMinute: Value(next.minute),
    partialNudgeEnabled: Value(next.nudge),
    partialNudgeHour: Value(next.nudgeHour), partialNudgeMinute: Value(next.nudgeMinute),
    extraReminders: Value(extras),
  ));
  return true;
});

enum ReminderTodayStatus {
  archived, paused, ended, disabled, notStarted, protected, offDay, completed,
  passed, upcoming,
}

class ReminderHabitPlan {
  const ReminderHabitPlan(this.habit, this.status, this.reminders);
  final Habit habit;
  final ReminderTodayStatus status;
  final List<PlannedReminder> reminders;
  bool get editable => !const {
    ReminderTodayStatus.archived, ReminderTodayStatus.paused, ReminderTodayStatus.ended,
  }.contains(status);
}

typedef ReminderCenterEntry = ({Habit habit, PlannedReminder reminder});

/// The forecast is derived from the same planning rules used by Android's
/// notification service. It is not a report of alarms registered with Android:
/// inexact delivery, pending snoozes and OS restrictions may differ.
class ReminderCenterPlan {
  ReminderCenterPlan({
    required Iterable<Habit> habits,
    required Iterable<Completion> completions,
    required List<DayProtection> protections,
    required this.now,
  }) {
    final progress = ReminderData.group(completions, now);
    final day = currentDay(now);
    final ordered = habits.toList()..sort((a, b) {
      final order = a.sortOrder.compareTo(b.sortOrder);
      return order != 0 ? order : a.id.compareTo(b.id);
    });
    for (final habit in ordered) {
      final data = progress[habit.id] ?? const ReminderData();
      final protection = protectionFor(protections, habit.id);
      final plan = data.plan(habit, now, protection);
      final status = habit.archivedAt != null ? ReminderTodayStatus.archived
          : habit.pausedAt != null ? ReminderTodayStatus.paused
          : hasEndedBefore(habit.endDate, day) ? ReminderTodayStatus.ended
          : !habit.reminderEnabled ? ReminderTodayStatus.disabled
          : !hasStartedBy(habit.createdAt, day) ? ReminderTodayStatus.notStarted
          : protection.contains(dayKey(day)) ? ReminderTodayStatus.protected
          : !scheduleForHabit(habit).isDue(day) ? ReminderTodayStatus.offDay
          : data.done(habit) ? ReminderTodayStatus.completed
          : plan.any((r) => currentDay(r.when) == day) ? ReminderTodayStatus.upcoming
          : ReminderTodayStatus.passed;
      rows.add(ReminderHabitPlan(habit, status, plan));
      for (final reminder in plan) {
        entries.add((habit: habit, reminder: reminder));
      }
    }
    entries.sort((a, b) {
      final time = a.reminder.when.compareTo(b.reminder.when);
      return time != 0 ? time : a.habit.id.compareTo(b.habit.id);
    });
  }
  final DateTime now;
  final rows = <ReminderHabitPlan>[];
  final entries = <ReminderCenterEntry>[];
  int get enabledHabits => rows.where((r) => r.editable && r.habit.reminderEnabled).length;
  List<ReminderCenterEntry> get today => entries
      .where((e) => currentDay(e.reminder.when) == currentDay(now)).toList();
}

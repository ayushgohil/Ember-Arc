/// Works out which reminders to schedule, without any Android code so it can
/// be tested.
library;

import 'day.dart';
import 'protected_days.dart';
import 'streak.dart';

/// The foreground schedules this many days. Android renews the window daily.
const reminderHorizonDays = 10;
const learningDays = 28;
const snoozeMinutes = [10, 30];

/// Rotate the clock at the user's day start. A 1am log and an 11pm log
/// belong near each other for someone who starts their day at 3am.
/// Require three samples close to the median to avoid guessing on sparse
/// or widely scattered history. The manual time remains the fallback.
int? smartReminderMinute(Map<String, int> checkIns, DateTime day) {
  final first = dayKey(addDays(day, -learningDays));
  final last = dayKey(day);
  final minutes = [
    for (final entry in checkIns.entries)
      if (entry.key.compareTo(first) >= 0 && entry.key.compareTo(last) < 0)
        (entry.value - dayStartOffsetMinutes) % 1440,
  ]..sort();
  if (minutes.length < 3) return null;
  final median = (minutes[(minutes.length - 1) ~/ 2] + minutes[minutes.length ~/ 2]) ~/ 2;
  if (minutes.where((value) => (value - median).abs() <= 60).length < 3) return null;
  return (dayStartOffsetMinutes + (median - 15).clamp(0, 1439).toInt()) % 1440;
}

DateTime? snoozeTime(DateTime now, int minutes) {
  if (!snoozeMinutes.contains(minutes)) return null;
  final when = now.add(Duration(minutes: minutes));
  return currentDay(when) == currentDay(now) ? when : null;
}

String reminderPayload(int habitId, DateTime when) => 'habit:$habitId:${currentDayKey(when)}';

/// Reject stale buttons. An old notification must never log a different day.
int? reminderHabitId(String payload, DateTime now) {
  final fields = payload.split(':');
  if (fields.length != 3 || fields.first != 'habit' || fields.last != currentDayKey(now)) return null;
  final id = int.tryParse(fields[1]);
  return id != null && id > 0 ? id : null;
}

/// Which of a day's reminders this is: the main one, the second "nudge", or
/// one of up to [maxExtraReminders] extra times (for example other doses).
const mainSlot = 0;
const nudgeSlot = 1;
const firstExtraSlot = 2;
const maxExtraReminders = 4;
const _slotsPerDay = firstExtraSlot + maxExtraReminders;
const snoozeSlot = -1;

class PlannedReminder {
  const PlannedReminder(this.when, {required this.slot});
  final DateTime when;
  final int slot;

  bool get snoozed => slot == snoozeSlot;
  bool get nudge => slot == nudgeSlot;
  bool get extra => slot >= firstExtraSlot;

  @override
  String toString() => 'PlannedReminder($when, slot: $slot)';
}

/// Reads "08:00,14:30" into (hour, minute) pairs, ignoring anything invalid,
/// keeping at most [maxExtraReminders] distinct times in order.
List<(int, int)> parseExtraReminders(String text) {
  final out = <(int, int)>[];
  for (final part in text.split(',')) {
    final m = RegExp(r'^\s*(\d{1,2}):(\d{2})\s*$').firstMatch(part);
    if (m == null) continue;
    final hour = int.parse(m.group(1)!);
    final minute = int.parse(m.group(2)!);
    if (hour > 23 || minute > 59 || out.contains((hour, minute))) continue;
    out.add((hour, minute));
    if (out.length == maxExtraReminders) break;
  }
  return out;
}

String formatExtraReminders(List<(int, int)> times) => [
      for (final t in times) '${t.$1.toString().padLeft(2, '0')}:${t.$2.toString().padLeft(2, '0')}',
    ].join(',');

/// The reminders to schedule for one habit from [now] on.
///
/// - Only days the habit is due, from its start date until its end date.
/// - Nothing for today when the habit is already done today, so the reminder
///   never nags about something finished.
/// - Times that have already passed are skipped.
List<PlannedReminder> planReminders({
  required DateTime now,
  required Schedule schedule,
  required DateTime startDate,
  DateTime? endDate,
  required int hour,
  required int minute,
  required bool nudgeEnabled,
  required int nudgeHour,
  required int nudgeMinute,
  required bool doneToday,
  List<(int, int)> extraTimes = const [],
  Map<String, int> checkIns = const {},
  int days = reminderHorizonDays,
  ProtectedDays protectedDays = const ProtectedDays(),
}) {
  final today = currentDay(now);
  final out = <PlannedReminder>[];
  for (var i = 0; i < days; i++) {
    final day = addDays(today, i);
    if (!hasStartedBy(startDate, day) || hasEndedBefore(endDate, day) || !schedule.isDue(day)) continue;
    if (protectedDays.contains(dayKey(day))) continue;
    if (i == 0 && doneToday) continue;
    final seen = <DateTime>{};
    void add(int minuteOfDay, int slot) {
      // Small hours after midnight can still belong to the previous habit day.
      final date = minuteOfDay < dayStartOffsetMinutes ? addDays(day, 1) : day;
      final when = DateTime(date.year, date.month, date.day, minuteOfDay ~/ 60, minuteOfDay % 60);
      if (when.isAfter(now) && seen.add(when)) out.add(PlannedReminder(when, slot: slot));
    }

    final learned = checkIns.isEmpty ? null : smartReminderMinute(checkIns, day);
    add(learned ?? hour * 60 + minute, mainSlot);
    if (nudgeEnabled) add(nudgeHour * 60 + nudgeMinute, nudgeSlot);
    for (var e = 0; e < extraTimes.length && e < maxExtraReminders; e++) {
      add(extraTimes[e].$1 * 60 + extraTimes[e].$2, firstExtraSlot + e);
    }
  }
  return out;
}

/// A background pass only fills gaps after today. A missing alarm today may
/// have been deliberately cancelled by a completion or a notification action.
Iterable<PlannedReminder> remindersToRenew(
  int habitId,
  DateTime now,
  Iterable<PlannedReminder> plan,
  Set<int> pending,
) =>
    plan.where((r) =>
        !r.snoozed && currentDay(r.when).isAfter(currentDay(now)) &&
        !pending.contains(reminderNotificationId(habitId, currentDay(r.when), slot: r.slot)));

/// Notification ids for dated reminders: one block of 1000 per habit, six ids
/// (see the slots above) for each day of a 160-day cycle. Kept well away from
/// the older repeating ids and from timer ids.
int reminderNotificationId(int habitId, DateTime day, {required int slot}) {
  // The dated slots use offsets 0–959. Reusing one spare ID makes a
  // second snooze replace the first without disturbing an extra dose.
  if (slot == snoozeSlot) return reminderIdBase(habitId) + 999;
  final epochDay = daysBetween(DateTime(1970), day);
  return reminderIdBase(habitId) + (epochDay % 160) * _slotsPerDay + slot;
}

int reminderIdBase(int habitId) => 2000000 + habitId * 1000;

bool isReminderIdOf(int id, int habitId) {
  final base = reminderIdBase(habitId);
  return id >= base && id < base + 1000;
}

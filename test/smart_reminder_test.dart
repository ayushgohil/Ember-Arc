import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/protected_days.dart';
import 'package:ember/core/reminder_plan.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/backup.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/data/reminder_data.dart';
import 'package:ember/widgets/widget_actions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 17, 8, 30, 12);
  final today = currentDay(now);
  String key(int days) => dayKey(addDays(today, days));
  final samples = {key(-4): 591, key(-3): 600, key(-2): 609};
  tearDown(() => dayStartOffsetMinutes = 0);

  test('learns from three recent, consistent days and resists outliers', () {
    expect(smartReminderMinute(samples, today), 585);
    expect(smartReminderMinute({...samples, key(-5): 30, key(-6): 1380}, today), 585);
    expect(smartReminderMinute({...samples, key(-29): 40, key(0): 140, key(1): 500}, today), 585);
    expect(smartReminderMinute({key(-1): 20, key(-2): 750, key(-3): 1100}, today), isNull);
    expect(smartReminderMinute({key(-28): 600, key(-1): 601}, today), isNull);
    expect(smartReminderMinute({key(-1): 1, key(-2): 10, key(-3): 20}, today), 0);
  });

  test('the main time adapts, extras stay fixed and matching slots are coalesced', () {
    final plan = planReminders(
      now: now, startDate: today, schedule: const Schedule(), days: 2,
      hour: 20, minute: 0, nudgeEnabled: true, nudgeHour: 21, nudgeMinute: 30,
      extraTimes: const [(9, 45), (16, 30)], doneToday: false, checkIns: samples,
    );
    expect(plan.map((r) => r.slot), [0, 1, 3, 0, 1, 3]);
    expect(plan.first.when, DateTime(2026, 12, 17, 9, 45));
    expect(plan[1].when, DateTime(2026, 12, 17, 21, 30));
    expect(plan[2].when, DateTime(2026, 12, 17, 16, 30));
    expect(remindersToRenew(1, now, plan, {}).length, 3);
  });

  test('a late check-in belongs to its habit day for learning, renewal and time off', () {
    dayStartOffsetMinutes = 180;
    final midnight = DateTime(2026, 12, 18, 0, 20);
    final night = {key(-1): 1435, key(-2): 10, key(-3): 20};
    expect(smartReminderMinute(night, today), 1435);
    List<PlannedReminder> plan({bool done = false, ProtectedDays protected = const ProtectedDays()}) =>
        planReminders(
          now: midnight, startDate: today, endDate: today, days: 2,
          schedule: const Schedule(), hour: 1, minute: 0, doneToday: done,
          nudgeEnabled: false, nudgeHour: 0, nudgeMinute: 0, protectedDays: protected,
        );
    expect(plan().single.when, DateTime(2026, 12, 18, 1));
    expect(remindersToRenew(1, midnight, plan(), {}), isEmpty);
    expect(plan(done: true), isEmpty);
    expect(plan(protected: ProtectedDays(freezes: {key(0)})), isEmpty);
    expect(snoozeTime(DateTime(2026, 12, 17, 23, 52), 30), DateTime(2026, 12, 18, 0, 22));
    expect(snoozeTime(DateTime(2026, 12, 18, 2, 50), 10), isNull);
  });

  test('snoozes keep one reserved id per habit and are never renewed', () {
    final id = reminderNotificationId(7, today, slot: snoozeSlot);
    expect(id, reminderNotificationId(7, addDays(today, 1), slot: snoozeSlot));
    expect(isReminderIdOf(id, 7), isTrue);
    expect(isReminderIdOf(id, 8), isFalse);
    for (var day = 0; day < 160; day++) {
      for (var slot = 0; slot < firstExtraSlot + maxExtraReminders; slot++) {
        expect(reminderNotificationId(7, addDays(today, day), slot: slot), isNot(id));
      }
    }
    final snooze = PlannedReminder(addDays(today, 1), slot: snoozeSlot);
    expect(remindersToRenew(7, now, [snooze], {}), isEmpty);
    expect(snoozeTime(now, 10), now.add(const Duration(minutes: 10)));
    expect(snoozeTime(now, 30), now.add(const Duration(minutes: 30)));
    expect(snoozeTime(now, 90), isNull);
    expect(snoozeTime(DateTime(2026, 12, 17, 23, 51), 10), isNull);
  });

  test('schema 15 upgrades without changing existing reminder times or history', () async {
    final dir = Directory.systemTemp.createTempSync('ember_schema_15');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/ember.sqlite');
    final old = AppDatabase.forTesting(NativeDatabase(file));
    final id = await old.insertHabit(HabitsCompanion.insert(
      name: 'Read', iconKey: 'book', colorValue: 1,
      reminderEnabled: const Value(true), reminderHour: const Value(16),
    ));
    await old.setCompletion(habitId: id, day: key(0), amount: 5);
    await old.customStatement('ALTER TABLE habits DROP COLUMN smart_reminders');
    await old.customStatement('ALTER TABLE completions DROP COLUMN check_in_minute');
    await old.customStatement('PRAGMA user_version = 15');
    await old.close();
    final upgraded = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(upgraded.close);
    final habit = (await upgraded.activeHabitsNow()).single;
    expect(habit.smartReminders, isFalse);
    expect(habit.reminderEnabled, isTrue);
    expect(habit.reminderHour, 16);
    final row = await upgraded.select(upgraded.completions).getSingle();
    expect(row.amount, 5);
    expect(row.checkInMinute, isNull);
  });

  group('reminder actions', () {
    late AppDatabase db;
    late Habit habit;
    late String payload;
    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      final id = await HabitActions(db).add(
        name: 'Read', iconKey: 'book', colorValue: 1, dailyTarget: 5, sortOrder: 0,
        schedule: const Schedule(), startDate: addDays(today, -40),
        reminderEnabled: true, smartReminders: true,
      );
      habit = (await db.activeHabitsNow()).single;
      payload = reminderPayload(id, now);
    });
    tearDown(() => db.close());

    test('check-ins use the first live log, undo removes it and manual mode ignores samples', () async {
      for (final day in [-3, -2, -1]) {
        final date = addDays(today, day);
        for (final hour in [10, 13]) {
          await db.setCompletion(habitId: habit.id, day: key(day), amount: hour,
              checkedInAt: date.add(Duration(hours: hour)));
        }
      }
      await db.setCompletion(habitId: habit.id, day: key(-5), amount: 5, checkedInAt: now);
      await db.setCompletion(habitId: habit.id, day: key(-6), amount: 5);
      Future<ReminderData> read() async => (await ReminderData.load(db, now))[habit.id]!;
      final progress = await read();
      expect(progress.checkIns, {key(-3): 600, key(-2): 600, key(-1): 600});
      DateTime first(Habit h, ReminderData data) => data.plan(h, now, const ProtectedDays()).first.when;
      expect(first(habit, progress), DateTime(2026, 12, 17, 9, 45));
      expect(first(habit.copyWith(smartReminders: false), progress), DateTime(2026, 12, 17, 20));
      await db.setCompletion(habitId: habit.id, day: key(-2), amount: 0);
      expect(first(habit, await read()), DateTime(2026, 12, 17, 20));
    });

    test('snooze preserves partial progress and Done cancels eligibility without lowering totals', () async {
      await db.setCompletion(habitId: habit.id, day: key(0), amount: 2);
      for (final minutes in [10, 30]) {
        final result = await applyReminderAction(db, 'snooze_$minutes', payload, now);
        expect(result!.snooze, now.add(Duration(minutes: minutes)));
        expect(await db.loggedAmount(habit.id, key(0)), 2);
      }
      expect((await applyReminderAction(db, 'done', payload, now))!.snooze, isNull);
      expect(await db.loggedAmount(habit.id, key(0)), 5);
      expect(await applyReminderAction(db, 'snooze_10', payload, now), isNull);
      await db.setCompletion(habitId: habit.id, day: key(0), amount: 12);
      expect(await applyReminderAction(db, 'done', payload, now), isNull);
      expect(await db.loggedAmount(habit.id, key(0)), 12);
    });

    test('rejects stale, unknown and malformed actions, freezes and vacations', () async {
      for (final bad in ['', 'timer:1', '1', 'habit:no:${key(0)}', reminderPayload(habit.id, addDays(now, -1))]) {
        expect(await applyReminderAction(db, 'done', bad, now), isNull);
      }
      expect(await applyReminderAction(db, 'snooze_45', payload, now), isNull);
      expect(await applyReminderAction(db, 'snooze_30', payload, DateTime(2026, 12, 17, 23, 35)), isNull);
      await db.freezeDay(habit.id, today);
      expect(await applyReminderAction(db, 'snooze_10', payload, now), isNull);
      await db.removeFreeze(habit.id, key(0));
      await db.into(db.dayProtections).insert(DayProtectionsCompanion.insert(startsOn: key(-1), endsOn: key(1)));
      expect(await applyReminderAction(db, 'snooze_30', payload, now), isNull);
      expect(await applyReminderAction(db, 'done', payload, now), isNull);
      expect(await db.select(db.completions).get(), isEmpty);
    });

    test('only live, scheduled habits can snooze or be completed', () async {
      await db.pauseHabit(habit.id);
      expect(await applyReminderAction(db, 'snooze_10', payload, now), isNull);
      await db.resumeHabit(habit.id);
      await db.updateHabit(habit.id, const HabitsCompanion(healthMetric: Value(1)));
      expect(await applyReminderAction(db, 'done', payload, now), isNull);
      await db.updateHabit(habit.id, const HabitsCompanion(reminderEnabled: Value(false)));
      expect(await applyReminderAction(db, 'snooze_10', payload, now), isNull);
      expect(await applyReminderAction(db, 'done', payload, now), isNull);
      await db.deleteHabit(habit.id);
      expect(await applyReminderAction(db, 'snooze_10', payload, now), isNull);
      expect(await db.select(db.completions).get(), isEmpty);
    });

    test('a manual widget tap records no time until smart reminders are enabled', () async {
      final date = currentDay();
      await db.updateHabit(habit.id, HabitsCompanion(
        smartReminders: const Value(false), createdAt: Value(addDays(date, -1)),
      ));
      expect(await logTapFromWidget(db, habit.id, date), isTrue);
      expect((await db.select(db.completions).getSingle()).checkInMinute, isNull);
      await db.setCompletion(habitId: habit.id, day: dayKey(date), amount: 0);
      await db.updateHabit(habit.id, const HabitsCompanion(smartReminders: Value(true)));
      expect(await logTapFromWidget(db, habit.id, date), isTrue);
      expect((await db.select(db.completions).getSingle()).checkInMinute, isNotNull);
    });

    test('saving a timer removes snooze eligibility and provides a sample for tomorrow', () async {
      await db.updateHabit(habit.id, HabitsCompanion(
        taskType: Value(HabitTaskType.timed.index), targetDurationSeconds: const Value(60),
      ));
      final timed = (await db.activeHabitsNow()).single;
      await db.startTimer(habit.id, now.subtract(const Duration(seconds: 60)));
      expect(await applyReminderAction(db, 'done', payload, now), isNull);
      await db.finishTimer(habit.id, now);
      final data = (await ReminderData.load(db, now))[habit.id]!;
      expect(data.checkIns, {key(0): 510});
      expect(data.canRemindToday(timed, now, const ProtectedDays()), isFalse);
      expect(data.plan(timed, now, const ProtectedDays()).first.when, DateTime(2026, 12, 18, 20));
      expect(await applyReminderAction(db, 'snooze_10', payload, now), isNull);
    });

    test('older backups default to manual and invalid minutes fail before restore', () async {
      await db.setCompletion(habitId: habit.id, day: key(0), amount: 2, checkedInAt: now);
      final json = await exportBackupJson(db);
      await restoreBackupJson(db, json);
      expect((await db.activeHabitsNow()).single.smartReminders, isTrue);
      expect((await db.select(db.completions).getSingle()).checkInMinute, 510);
      final data = jsonDecode(json) as Map<String, dynamic>;
      final completion = (data['completions'] as List).single as Map<String, dynamic>;
      completion['checkInMinute'] = 1440;
      expect(() => previewBackupJson(jsonEncode(data)), throwsA(isA<BackupException>()));
      completion.remove('checkInMinute');
      ((data['habits'] as List).single as Map<String, dynamic>).remove('smartReminders');
      await restoreBackupJson(db, jsonEncode(data));
      expect((await db.activeHabitsNow()).single.smartReminders, isFalse);
      expect((await db.select(db.completions).getSingle()).checkInMinute, isNull);
    });
  });
}

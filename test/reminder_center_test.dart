import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/reminder_plan.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/data/reminder_center.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/ui/reminders/reminder_center_screen.dart';
import 'package:ember/ui/settings/settings_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

Future<int> _habit(AppDatabase db, String name, DateTime start, {
  bool enabled = true, DateTime? paused, DateTime? archived, DateTime? end,
  String extras = '18:00,20:00', bool smart = false, int hour = 20,
  int scheduleType = 0, int weekdayMask = 127,
}) => db.insertHabit(HabitsCompanion.insert(
  name: name, iconKey: 'code', colorValue: 0xFFFF6B2C,
  createdAt: Value(start), pausedAt: Value(paused), archivedAt: Value(archived),
  endDate: Value(end), reminderEnabled: Value(enabled), smartReminders: Value(smart),
  reminderHour: Value(hour), extraReminders: Value(extras),
  partialNudgeEnabled: const Value(true),
  scheduleType: Value(scheduleType), weekdayMask: Value(weekdayMask),
));

void main() {
  late AppDatabase db;
  final now = DateTime(2026, 12, 21, 10);
  final start = DateTime(2026, 12, 10);

  group('reminder center planning and editing', () {
    setUp(() {
      dayStartOffsetMinutes = 0;
      db = AppDatabase.forTesting(NativeDatabase.memory());
    });
    tearDown(() async {
      dayStartOffsetMinutes = 0;
      await db.close();
    });

    Future<ReminderCenterPlan> snapshot(DateTime time) async => ReminderCenterPlan(
      habits: await db.select(db.habits).get(),
      completions: await db.select(db.completions).get(),
      protections: await db.protectionsNow(), now: time,
    );

    test('forecasts chronologically, deduplicates times, excludes inactive and completed days', () async {
      final active = await _habit(db, 'Read', start);
      final done = await _habit(db, 'Walk', start);
      final protected = await _habit(db, 'Stretch', start);
      final paused = await _habit(db, 'Paused', start, paused: now);
      final archived = await _habit(db, 'Archived', start, archived: now);
      final ended = await _habit(db, 'Ended', start, end: addDays(now, -1));
      final future = await _habit(db, 'Future', addDays(now, 2));
      final off = await _habit(db, 'Off', start, enabled: false);
      final offDay = await _habit(db, 'Tuesday', start, scheduleType: 1, weekdayMask: 2);
      final passed = await _habit(db, 'Early', start, hour: 7, extras: '');
      await db.updateHabit(passed, const HabitsCompanion(partialNudgeEnabled: Value(false)));
      await db.setCompletion(habitId: done, day: dayKey(now), amount: 1);
      await db.freezeDay(protected, now);
      final plan = await snapshot(now);
      ReminderTodayStatus status(int id) => plan.rows.singleWhere((r) => r.habit.id == id).status;
      expect(plan.today.map((e) => e.habit.id), everyElement(active));
      expect(plan.today.map((e) => e.reminder.when.hour), [18, 20, 21]);
      expect(status(done), ReminderTodayStatus.completed);
      expect(status(protected), ReminderTodayStatus.protected);
      expect(status(paused), ReminderTodayStatus.paused);
      expect(status(archived), ReminderTodayStatus.archived);
      expect(status(ended), ReminderTodayStatus.ended);
      expect(status(future), ReminderTodayStatus.notStarted);
      expect(status(off), ReminderTodayStatus.disabled);
      expect(status(offDay), ReminderTodayStatus.offDay);
      expect(status(passed), ReminderTodayStatus.passed);
      expect(plan.entries.where((e) => [paused, archived, ended, off].contains(e.habit.id)), isEmpty);
      expect(plan.entries.firstWhere((e) => e.habit.id == future).reminder.when.day, 23);
    });

    test('logical today includes reminders after midnight and learned main times', () async {
      dayStartOffsetMinutes = 180;
      final id = await _habit(db, 'Late', start, smart: true, hour: 1, extras: '');
      await db.updateHabit(id, const HabitsCompanion(partialNudgeEnabled: Value(false)));
      for (var i = 1; i <= 3; i++) {
        final date = addDays(now, -i);
        await db.setCompletion(habitId: id, day: dayKey(date), amount: 1,
          checkedInAt: DateTime(date.year, date.month, date.day + 1, 1, 15));
      }
      final plan = await snapshot(DateTime(2026, 12, 21, 23));
      expect(plan.today.single.reminder.when, DateTime(2026, 12, 22, 1));
      expect(plan.today.single.reminder.slot, mainSlot);
    });

    test('toggle retains times, rejects stale and inactive edits, preserves goals and history', () async {
      final id = await _habit(db, 'Read', start, smart: true);
      await db.setCompletion(habitId: id, day: dayKey(now), amount: 1);
      final before = (await db.select(db.habits).get()).single;
      final goals = await db.select(db.habitGoals).get();
      final completions = await db.select(db.completions).get();
      final initial = reminderConfiguration(before);
      final disabled = toggleReminder(initial, false);
      expect(await saveReminderConfiguration(db, id, initial, disabled, now), isTrue);
      final saved = (await db.select(db.habits).get()).single;
      expect(reminderConfiguration(saved), disabled);
      expect(saved.name, before.name);
      expect(saved.dailyTarget, before.dailyTarget);
      expect(await db.select(db.habitGoals).get(), goals);
      expect(await db.select(db.completions).get(), completions);
      expect(await saveReminderConfiguration(db, id, initial, initial, now), isFalse);
      await db.pauseHabit(id);
      expect(await saveReminderConfiguration(db, id, disabled, initial, now), isFalse);
    });
  });

  test('reminder center is searchable in all supported languages', () {
    for (final language in AppLanguage.values) {
      expect(searchSettings(language, language.reminderCenter).first.id, 'reminders');
    }
    expect(searchSettings(AppLanguage.en, 'notification').map((r) => r.id), contains('reminders'));
  });

  testWidgets('settings and library open the center and a quick toggle preserves configuration',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final database = await startApp(tester, seed: (db) async {
      await _habit(db, 'Read', addDays(currentDay(), -1));
    });
    // Keep this flow focused on navigation and editing. Other tests cover
    // small screen layouts; no Android notification backend is installed here.
    tester.view.physicalSize = const Size(411, 1400);
    await settle(tester);
    Finder key(String value) => find.byKey(Key(value));
    Future<void> tap(String value) async {
      await tester.ensureVisible(key(value));
      await tester.tap(key(value));
      await settle(tester);
    }
    await tap('main-nav-settings');
    await tester.enterText(key('settings-search'), 'reminder center');
    await settle(tester);
    await tap('settings-result-reminders');
    expect(find.byType(ReminderCenterScreen), findsOneWidget);
    await tap('reminder-manage');
    final initial = (await tester.runAsync(database.activeHabitsNow))!.single;
    await tap('reminder-toggle-${initial.id}');
    final saved = (await tester.runAsync(database.activeHabitsNow))!.single;
    expect(reminderConfiguration(saved), toggleReminder(reminderConfiguration(initial), false));
    await tap('reminder-edit-${initial.id}');
    expect(tester.widget<SwitchListTile>(key('reminder-editor-enabled')).value, isFalse);
    await tap('reminder-editor-enabled');
    await tap('reminder-editor-save');
    for (var i = 0; i < 8; i++) {
      await settle(tester);
      final current = (await tester.runAsync(database.activeHabitsNow))!.single;
      if (current.reminderEnabled) break;
    }
    expect((await tester.runAsync(database.activeHabitsNow))!.single.reminderEnabled, isTrue);
    await tester.pageBack();
    await settle(tester);
    await tap('main-nav-habits');
    await tap('library-reminders');
    expect(find.byType(ReminderCenterScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, database);
  });

  testWidgets('management search survives switching views and can be cleared',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    late int read;
    late int walk;
    final database = await startApp(tester, seed: (db) async {
      read = await _habit(db, 'Read books', addDays(currentDay(), -1));
      walk = await _habit(db, 'Walk outdoors', addDays(currentDay(), -1));
    });
    tester.view.physicalSize = const Size(411, 1400);
    await settle(tester);
    Finder key(String value) => find.byKey(Key(value));
    Future<void> tap(String value) async {
      await tester.ensureVisible(key(value));
      await tester.tap(key(value));
      await settle(tester);
    }
    await tap('main-nav-habits');
    await tap('library-reminders');
    await tap('reminder-manage');
    await tester.enterText(key('reminder-search'), '  books   READ  ');
    await settle(tester);
    expect(key('reminder-toggle-$read'), findsOneWidget);
    expect(key('reminder-toggle-$walk'), findsNothing);
    await tap('reminder-upcoming');
    await tap('reminder-manage');
    expect(tester.widget<TextField>(key('reminder-search')).controller!.text, '  books   READ  ');
    expect(key('reminder-toggle-$walk'), findsNothing);
    await tap('reminder-clear-search');
    expect(tester.widget<TextField>(key('reminder-search')).controller!.text, isEmpty);
    expect(key('reminder-toggle-$read'), findsOneWidget);
    expect(key('reminder-toggle-$walk'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, database);
  });

  testWidgets('permission is checked without prompting and requests only on explicit action',
      (tester) async {
    final database = AppDatabase.forTesting(NativeDatabase.memory());
    var allowed = false;
    var requests = 0;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        databaseProvider.overrideWithValue(database),
        reminderPermissionCheckProvider.overrideWithValue(() async => allowed),
        reminderPermissionRequestProvider.overrideWithValue(() async {
          requests++;
          allowed = true;
          return allowed;
        }),
      ],
      child: const MaterialApp(home: ReminderCenterScreen()),
    ));
    await settle(tester);
    expect(find.text(strings.reminderPermissionOff), findsOneWidget);
    expect(requests, 0);
    await tester.tap(find.byKey(const Key('reminder-permission-request')));
    await settle(tester);
    expect(requests, 1);
    expect(find.text(strings.reminderPermissionOn), findsOneWidget);
    await shutDown(tester, database);
  });
}

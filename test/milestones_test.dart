import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/history.dart';
import 'package:ember/core/protected_days.dart';
import 'package:ember/core/reminder_plan.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/backup.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/insights.dart';
import 'package:ember/data/milestones.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/widgets/home_screen_widget.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Milestones', _milestoneTests);

  test('schema 14 upgrades in place without losing history', () async {
    final today = currentDay();
    final dir = Directory.systemTemp.createTempSync('ember_schema_14');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/ember.sqlite');
    final old = AppDatabase.forTesting(NativeDatabase(file));
    final id = await old.insertHabit(HabitsCompanion.insert(name: 'Read', iconKey: 'book', colorValue: 1));
    await old.setCompletion(habitId: id, day: dayKey(today), amount: 1);
    await old.customStatement('ALTER TABLE habits DROP COLUMN smart_reminders');
    await old.customStatement('ALTER TABLE completions DROP COLUMN check_in_minute');
    await old.customStatement('DROP TABLE habit_challenges');
    await old.customStatement('DROP TABLE day_protections');
    await old.customStatement('PRAGMA user_version = 14');
    await old.close();
    final upgraded = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(upgraded.close);
    expect(await upgraded.loggedAmount(id, dayKey(today)), 1);
    await upgraded.startChallenge(id, 7);
    await upgraded.freezeDay(id, today);
    expect((await upgraded.protectionsNow()).single.habitId, id);
    expect((await upgraded.select(upgraded.habitChallenges).get()).single.targetDays, 7);
  });
}

void _milestoneTests() {
  final today = currentDay();
  DateTime day(int offset) => addDays(today, offset);
  String key(int offset) => dayKey(day(offset));
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> add({bool limit = false}) => db.insertHabit(HabitsCompanion.insert(
    name: 'Read', iconKey: 'book', colorValue: 1, createdAt: Value(day(-10)),
    taskType: Value(limit ? HabitTaskType.timed.index : HabitTaskType.normal.index),
    limitMode: Value(limit), dailyTarget: const Value(2),
  ));

  Future<Milestones> report() async => Milestones(
    today: today,
    habits: await db.select(db.habits).get(),
    completions: await db.select(db.completions).get(),
    goals: await db.select(db.habitGoals).get(),
    protections: await db.protectionsNow(),
    challenges: await db.select(db.habitChallenges).get(),
  );

  test('freezing a miss preserves the streak without inventing a completion', () async {
    final id = await add();
    for (final offset in [-3, -2, 0]) {
      await db.setCompletion(habitId: id, day: key(offset), amount: 2);
    }
    Future<HabitView> read() async => (await loadViewsOn(db, today)).single;
    expect((await read()).streak.length, 1);
    await db.freezeDay(id, day(-1));
    await db.freezeDay(id, day(-1));
    final frozen = await read();
    expect(frozen.streak.length, 3);
    expect(frozen.stats.bestStreak.length, 3);
    expect(frozen.stats.completedPeriods, 3);
    expect(frozen.stats.totalPeriods, 10);
    expect(frozen.stats.completionRate, closeTo(0.3, .001));
    expect(frozen.history.totalDone, 3);
    expect(await db.loggedAmount(id, key(-1)), 0);
    expect(await db.protectionsNow(), hasLength(1));
    await db.removeFreeze(id, key(-1));
    expect((await read()).streak.length, 1);
  });

  test('protection suppresses risk and a real completion wins over a freeze', () {
    final skipped = ProtectedDays(freezes: {key(-1), key(0)});
    final done = {key(-2)};
    bool risk(ProtectedDays p) => streakAtRisk(
      schedule: const Schedule(), doneDays: done, createdAt: day(-2), today: today, protectedDays: p,
    );
    expect(risk(skipped), isFalse);
    expect(risk(ProtectedDays(freezes: {key(-1)})), isTrue);
    done.add(key(0));
    final stats = calculateHabitStats(
      schedule: const Schedule(), createdAt: day(-2), today: today, doneDays: done, protectedDays: skipped,
    );
    expect(stats.currentStreak.length, 2);
    expect(stats.totalPeriods, 2);
    expect(stats.completionRate, 1);
    expect(dayStateFor(schedule: const Schedule(), amount: 0, target: 1, day: today,
        today: today, start: day(-2), protected: true), DayState.protected);
  });

  test('one protected date covers only one missing day of a weekly quota', () {
    final monday = DateTime(2026, 12, 7);
    final last = addDays(monday, 13);
    final protectedDays = ProtectedDays(freezes: {dayKey(addDays(monday, 9))});
    HabitStats stats(int n) => calculateHabitStats(
      schedule: const Schedule(type: ScheduleType.timesPerWeek, timesPerWeek: 3),
      doneDays: {
        for (final offset in [0, 1, 2]) dayKey(addDays(monday, offset)),
        for (var i = 0; i < n; i++) dayKey(addDays(monday, 7 + i)),
      },
      createdAt: monday, today: last, protectedDays: protectedDays,
    );
    expect(stats(1).totalPeriods, 2);
    expect(stats(2).totalPeriods, 1);
    expect(stats(2).completedPeriods, 1);
    expect(stats(3).currentStreak.length, 2);
  });

  test('vacation dates silence every reminder slot and resume on the next date', () {
    final plan = planReminders(
      now: today, startDate: day(-1), schedule: const Schedule(), days: 5,
      hour: 8, minute: 0, nudgeEnabled: true, nudgeHour: 20, nudgeMinute: 0,
      doneToday: false, extraTimes: const [(12, 0)],
      protectedDays: ProtectedDays(
        freezes: {key(0)}, vacations: [(first: key(1), last: key(3))],
      ),
    );
    expect(plan, hasLength(3));
    expect(plan.map((p) => dayKey(p.when)), everyElement(key(4)));
  });

  test('vacation ends automatically and early return preserves earlier dates', () async {
    final id = await add();
    await db.scheduleVacation(today, day(3));
    await expectLater(db.scheduleVacation(day(1), day(2)), throwsStateError);
    expect((await loadViewsOn(db, day(3))).single.isProtected, isTrue);
    expect((await loadViewsOn(db, day(4))).single.isProtected, isFalse);
    await db.endVacation((await db.protectionsNow()).single);
    expect(await db.protectionsNow(), isEmpty);
    await db.into(db.dayProtections).insert(DayProtectionsCompanion.insert(
      startsOn: key(-3), endsOn: key(1),
    ));
    await db.endVacation((await db.protectionsNow()).single);
    final p = protectionFor(await db.protectionsNow(), id);
    expect(p.contains(key(-3)), isTrue);
    expect(p.contains(key(-1)), isTrue);
    expect(p.contains(key(0)), isFalse);
  });

  test('protected zero-use limits do not earn wins, widget rows or heatmap credit', () async {
    final id = await add(limit: true);
    await db.scheduleVacation(today, day(1));
    await db.startChallenge(id, 3);
    final views = await loadViewsOn(db, today);
    expect(views.single.isDueOn(today), isFalse);
    expect(views.single.isDone, isFalse);
    expect(views.single.history.doneDays, isNot(contains(key(0))));
    expect((await report()).progress.single.days, isEmpty);
    expect(HomeScreenWidget.summaryFor(views, today).rows, isEmpty);
    final data = InsightData(
      through: today, habits: await db.activeHabitsNow(), completions: const [],
      goals: await db.select(db.habitGoals).get(), protections: await db.protectionsNow(),
    );
    expect(data.reportFor(data.available).days.last.goals, isEmpty);
    await db.setCompletion(habitId: id, day: key(0), amount: 120);
    expect((await report()).progress.single.days, [key(0)]);
  });

  test('challenges count distinct goal days, respect goal changes and update after undo', () async {
    final id = await add();
    await db.into(db.habitChallenges).insert(HabitChallengesCompanion.insert(
      habitId: id, startsOn: key(-4), targetDays: 3,
    ));
    await db.updateHabit(id, const HabitsCompanion(dailyTarget: Value(5)));
    await db.recordGoalFrom(id, key(-1));
    for (final offset in [-5, -4, -2, -1]) {
      await db.setCompletion(habitId: id, day: key(offset), amount: 2);
    }
    await db.freezeDay(id, day(-3));
    await db.setCompletion(habitId: id, day: key(0), amount: 15);
    final won = await report();
    expect(won.progress.single.days, [key(-4), key(-2), key(0)]);
    expect(won.progress.single.finishedOn, key(0));
    expect(won.achievements.singleWhere((b) => b.name == 'Challenge won').unlocked, isTrue);
    expect(won.eligible, isEmpty);
    await db.setCompletion(habitId: id, day: key(0), amount: 0);
    final undone = await report();
    expect(undone.progress.single.complete, isFalse);
    expect(undone.achievements.singleWhere((b) => b.name == 'Challenge won').unlocked, isFalse);
    await db.cancelChallenge(undone.progress.single.challenge);
    expect((await report()).eligible.single.id, id);
    expect(await db.loggedAmount(id, key(-4)), 2);
  });

  test('backups round-trip milestones, reject invalid rows and restore version 1', () async {
    final id = await add();
    await db.freezeDay(id, day(-1));
    await db.scheduleVacation(today, day(2));
    await db.startChallenge(id, 7);
    final json = await exportBackupJson(db);
    await db.deleteHabit(id);
    expect(await db.protectionsNow(), hasLength(1));
    expect(await db.select(db.habitChallenges).get(), isEmpty);
    await restoreBackupJson(db, json);
    final restored = await report();
    expect(restored.protections, hasLength(2));
    expect(restored.progress.single.challenge.targetDays, 7);
    final data = jsonDecode(json) as Map<String, dynamic>;
    final challenge = (data['habitChallenges'] as List).first as Map<String, dynamic>;
    final vacation = (data['dayProtections'] as List).last as Map<String, dynamic>;
    for (final bad in [
      {...data}..remove('dayProtections'),
      {...data, 'habitChallenges': [{...challenge, 'targetDays': 0}]},
      {...data, 'habitChallenges': [{...challenge, 'habitId': 999}]},
      {...data, 'dayProtections': [{...vacation, 'endsOn': key(-1)}]},
      {...data, 'dayProtections': [vacation, {...vacation, 'id': 100, 'startsOn': key(1)}]},
    ]) {
      await expectLater(restoreBackupJson(db, jsonEncode(bad)), throwsA(isA<BackupException>()));
      expect(await db.protectionsNow(), hasLength(2));
    }
    data['version'] = 1;
    data.remove('dayProtections');
    data.remove('habitChallenges');
    await restoreBackupJson(db, jsonEncode(data));
    expect(await db.protectionsNow(), isEmpty);
    expect((await report()).progress, isEmpty);
    expect((await db.activeHabitsNow()).single.id, id);
  });
}

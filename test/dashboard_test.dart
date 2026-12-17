import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/habit_category.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/backup.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/ui/home/dashboard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final day = DateTime(2026, 12, 16); // Wednesday
  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<int> add(String name, String category, {Schedule schedule = const Schedule()}) =>
      HabitActions(db).add(
        name: name, category: category, iconKey: 'book', colorValue: 1,
        dailyTarget: 1, sortOrder: 0, startDate: day, schedule: schedule,
      );

  test('categories keep their first spelling and ignore case and whitespace', () {
    expect(categoryNames(['  Deep   work ', ' ', 'deep WORK', 'Health']).values,
        ['Deep work', 'Health']);
  });

  test('groups preserve order and leave uncategorized habits last', () async {
    await add('Water', '');
    await add('Plan', ' Deep   work ');
    await add('Walk', 'Health');
    await add('Study', 'deep work');
    final views = await loadViewsOn(db, day);
    final dashboard = Dashboard(views, day, const DashboardFilter());
    expect(dashboard.categories.keys, ['deep work', 'health', '']);
    expect(dashboard.categoryTitle('deep work'), 'Deep work');
    expect(dashboard.groups['deep work']!.map((v) => v.habit.name), ['Plan', 'Study']);
    expect(dashboard.visible.map((v) => v.habit.name), ['Water', 'Plan', 'Walk', 'Study']);
    final unassigned = Dashboard(views, day, const DashboardFilter(category: ''));
    expect(unassigned.visible.single.habit.name, 'Water');
  });

  test('status counts use the selected category and the viewed day', () async {
    final id = await add('Run', 'Health');
    await add('Read', 'Learning');
    await add('Yoga', 'Health');
    await add('Swim', 'Health', schedule: const Schedule(type: ScheduleType.weekdays, weekdayMask: 8));
    await db.setCompletion(habitId: id, day: dayKey(day), amount: 1);
    final views = await loadViewsOn(db, day);
    Dashboard select(DashboardStatus status) =>
        Dashboard(views, day, DashboardFilter(category: 'health', status: status));
    final pending = select(DashboardStatus.pending);
    expect(pending.counts[DashboardStatus.all], 3);
    expect(pending.counts[DashboardStatus.pending], 1);
    expect(pending.visible.single.habit.name, 'Yoga');
    expect(select(DashboardStatus.done).visible.single.habit.name, 'Run');
    expect(select(DashboardStatus.off).visible.single.habit.name, 'Swim');
    final tomorrow = addDays(day, 1);
    final next = Dashboard(await loadViewsOn(db, tomorrow), tomorrow, const DashboardFilter());
    expect(next.counts[DashboardStatus.pending], 4);
    expect(next.counts[DashboardStatus.done], 0);
    expect(views, hasLength(4));
  });

  test('JSON restores categories and accepts old backups without them', () async {
    final id = await add('Sketch', '  Side   projects  ');
    await db.setCompletion(habitId: id, day: dayKey(day), amount: 1);
    final json = await exportBackupJson(db);
    await db.deleteHabit(id);
    await restoreBackupJson(db, json);
    expect((await db.activeHabitsNow()).single.category, 'Side projects');
    final data = jsonDecode(json) as Map<String, dynamic>;
    final row = (data['habits'] as List).single as Map<String, dynamic>;
    row['category'] = 8;
    expect(() => previewBackupJson(jsonEncode(data)), throwsA(isA<BackupException>()));
    row.remove('category');
    await restoreBackupJson(db, jsonEncode(data));
    expect((await db.activeHabitsNow()).single.category, isEmpty);
    expect(await db.loggedAmount(id, dayKey(day)), 1);
  });

  test('upgrading a version 13 database keeps the habit, goal and history', () async {
    final dir = Directory.systemTemp.createTempSync('ember_schema_13');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/habits.sqlite');
    final before = AppDatabase.forTesting(NativeDatabase(file));
    final id = await before.insertHabit(HabitsCompanion.insert(
      name: 'Read', iconKey: 'book', colorValue: 1, createdAt: Value(day),
    ));
    await before.setCompletion(habitId: id, day: dayKey(day), amount: 1);
    // Recreate the previous schema and reopen through the production migrator.
    await before.customStatement('ALTER TABLE habits DROP COLUMN smart_reminders');
    await before.customStatement('ALTER TABLE completions DROP COLUMN check_in_minute');
    await before.customStatement('DROP TABLE habit_challenges');
    await before.customStatement('DROP TABLE day_protections');
    await before.customStatement('ALTER TABLE habits DROP COLUMN category');
    await before.customStatement('PRAGMA user_version = 13');
    await before.close();

    final after = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(after.close);
    final habit = (await after.activeHabitsNow()).single;
    expect(habit.name, 'Read');
    expect(habit.category, isEmpty);
    expect((await after.select(after.habitGoals).getSingle()).habitId, id);
    expect(await after.loggedAmount(id, dayKey(day)), 1);
    await after.updateHabit(id, const HabitsCompanion(category: Value('Study')));
    expect((await after.activeHabitsNow()).single.category, 'Study');
  });
}

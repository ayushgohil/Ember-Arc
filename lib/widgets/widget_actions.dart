import 'package:flutter/widgets.dart';

import '../core/day.dart';
import '../l10n/language.dart';
import '../core/streak.dart';
import '../data/database.dart';
import '../data/day_start.dart';
import '../data/providers.dart';
import '../health/health_writer.dart';
import '../notifications/habit_notification_service.dart';
import 'home_screen_widget.dart';
import 'widget_cards.dart';

/// Logs one tap for [habitId] on [day]. Returns false (and changes nothing)
/// when the habit is gone, not scheduled that day, already done, timed or
/// linked to Health Connect: those are done inside the app.
Future<bool> logTapFromWidget(AppDatabase db, int habitId, DateTime day) async {
  return _log(db, habitId, day, complete: false);
}

/// Marks a habit done for the day in one go (for automation apps).
Future<bool> completeFromAutomation(AppDatabase db, int habitId, DateTime day) =>
    _log(db, habitId, day, complete: true);

/// Only read the tapped habit and its requested day. Read and update together
/// so that two taps cannot both start from the same amount.
Future<bool> _log(AppDatabase db, int habitId, DateTime day, {required bool complete}) async {
  final change = await db.transaction<(Habit, int, int)?>(() async {
    final habit = await (db.select(db.habits)..where((h) => h.id.equals(habitId))).getSingleOrNull();
    if (habit == null || habit.archivedAt != null || habit.pausedAt != null ||
        habit.healthMetric != 0 || habit.limitMode ||
        !hasStartedBy(habit.createdAt, day) || hasEndedBefore(habit.endDate, day) ||
        (!complete && habit.taskType == HabitTaskType.timed.index)) {
      return null;
    }
    final goals = await (db.select(db.habitGoals)..where((g) => g.habitId.equals(habitId))).get();
    final goal = timelineFor(habit, goals).at(day);
    if (!goal.schedule.isDue(day)) return null;

    final key = dayKey(day);
    final before = await db.loggedAmount(habitId, key);
    if (before >= goal.target) return null;
    final after = complete ? goal.target : before + habit.stepSize;
    await db.setCompletion(
      habitId: habitId, day: key, amount: after,
      checkedInAt: habit.smartReminders ? DateTime.now() : null,
    );
    return (habit, before, after);
  });
  if (change == null) return false;
  await mirrorToHealth(change.$1, change.$2, change.$3, day);
  return true;
}

Future<bool> _isTimed(AppDatabase db, int habitId) async {
  final habit = await (db.select(db.habits)..where((h) => h.id.equals(habitId))).getSingleOrNull();
  return habit != null && habit.taskType == HabitTaskType.timed.index;
}

/// Runs when a widget row is tapped, even if the app is closed.
@pragma('vm:entry-point')
Future<void> emberWidgetBackground(Uri? uri) async {
  const hosts = {'tap', 'complete', 'start', 'stop'};
  if (uri == null || !hosts.contains(uri.host)) return;
  final id = int.tryParse(uri.queryParameters['id'] ?? '');
  if (id == null) return;
  WidgetsFlutterBinding.ensureInitialized();
  await loadDayStart();
  await loadLanguage();
  final db = AppDatabase();
  try {
    final day = currentDay();
    switch (uri.host) {
      case 'tap':
        await logTapFromWidget(db, id, day);
      case 'complete':
        await completeFromAutomation(db, id, day);
      case 'start':
        if (await _isTimed(db, id)) await HabitActions(db).startTimer(id);
      case 'stop':
        if (await _isTimed(db, id)) await HabitActions(db).finishTimer(id);
    }
    final views = await loadViewsOn(db, day);
    if (uri.host != 'start') {
      await HabitNotificationService.instance.afterBackgroundLog(db, id);
    }
    // Redraw the widget right away with the new progress.
    await HomeScreenWidget.instance.sync(views, day);
    await WidgetCards.instance.sync(db, day, views: views);
  } catch (error) {
    debugPrint('Ember widget tap: $error');
  } finally {
    await db.close();
  }
}

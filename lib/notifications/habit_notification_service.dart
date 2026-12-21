import 'dart:ui';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../l10n/strings.dart';
import '../core/day.dart';
import '../l10n/language.dart';
import '../core/protected_days.dart';
import '../core/reminder_plan.dart';
import '../core/streak.dart';
import '../core/timer.dart';
import '../data/database.dart';
import '../data/day_start.dart';
import '../data/providers.dart' show targetForHabit;
import '../data/reminder_data.dart';
import '../health/health_writer.dart';

const reminderRefreshChannel = MethodChannel('com.nextlyr.ember/reminder_refresh');

/// One queue per app session. Keep whole-plan refreshes in order so that a
/// late refresh cannot put alarms back after vacation starts. Individual
/// habit edits and timer controls never have to wait for the entire plan.
class ReminderRefreshQueue {
  Future<void> _tail = Future<void>.value();

  Future<void> syncAll(
    List<Habit> habits, {
    required List<DayProtection> protections,
    Map<int, ReminderData> progress = const {},
  }) {
    final service = HabitNotificationService.instance;
    _tail = _tail.then((_) => service._safely(() async {
      final now = DateTime.now();
      await service._safely(() => reminderRefreshChannel.invokeMethod<void>(
            'setEnabled', habits.any((h) => needsReminder(h, now)),
          ));
      for (final habit in habits) {
        await service.syncHabit(
          habit, protections: protections, progress: progress[habit.id] ?? const ReminderData(),
        );
      }
    }));
    return _tail;
  }
}

class HabitNotificationService {
  HabitNotificationService._();

  static final HabitNotificationService instance = HabitNotificationService._();
  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channelId = 'habit_reminders';
  static String get _channelName => strings.habitReminders;

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();
    final localZone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(localZone));
    const android = AndroidInitializationSettings('ember_notification_icon');
    await _plugin.initialize(
      const InitializationSettings(android: android),
      onDidReceiveNotificationResponse: _handleResponse,
      onDidReceiveBackgroundNotificationResponse: habitNotificationBackground,
    );
    _initialized = true;
  }

  // Reminders are a convenience. A failure here (a missing plugin, a denied
  // permission, an unknown time zone) must never stop a habit from being
  // saved, paused, archived or deleted, so every public call below catches and
  // logs its own errors instead of throwing into the caller.
  Future<void> _safely(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      debugPrint('Ember reminders: $error');
    }
  }

  /// Null means permission could not be checked, not that it was denied.
  Future<bool?> notificationsEnabled() async {
    try {
      await initialize();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.areNotificationsEnabled();
    } catch (error) {
      debugPrint('Ember reminders: $error');
      return null;
    }
  }

  Future<bool> requestPermission() async {
    try {
      await initialize();
      final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (error) {
      debugPrint('Ember reminders: $error');
      return false;
    }
  }

  Future<void> syncHabit(
    Habit habit, {
    required List<DayProtection> protections,
    required ReminderData progress,
  }) => _safely(() => _syncHabit(habit, progress, protectionFor(protections, habit.id)));

  Future<void> _syncHabit(Habit habit, ReminderData progress, ProtectedDays protectedDays) async {
    await initialize();
    await _cancelHabit(habit.id, keepSnooze: progress.canRemindToday(habit, DateTime.now(), protectedDays));
    final now = DateTime.now();
    for (final reminder in progress.plan(habit, now, protectedDays)) {
      await _schedule(habit: habit, reminder: reminder,
          amount: currentDay(reminder.when) == currentDay(now) ? progress.amount : 0);
    }
  }

  /// The daily Android job only fills future gaps. It never renews a snooze.
  Future<void> renewReminders(
    List<Habit> habits, List<DayProtection> protections, Map<int, ReminderData> progress,
  ) async {
    final now = DateTime.now();
    final enabled = habits.where((h) => needsReminder(h, now));
    if (enabled.isEmpty) return;
    await initialize();
    final pending = {for (final r in await _plugin.pendingNotificationRequests()) r.id};
    for (final habit in enabled) {
      final data = progress[habit.id] ?? const ReminderData();
      final plan = data.plan(habit, now, protectionFor(protections, habit.id));
      for (final reminder in remindersToRenew(habit.id, now, plan, pending)) {
        await _schedule(habit: habit, reminder: reminder);
      }
    }
  }

  String _message(Habit habit, PlannedReminder reminder, int amount) {
    // A pending snooze can outlive a partial log. Keep its copy accurate
    // even when the user logs more before it fires.
    if (reminder.snoozed) return strings.snoozedReminder;
    if (habit.smartReminders && amount > 0 && amount < targetForHabit(habit)) {
      final left = targetForHabit(habit) - amount;
      if (habit.taskType == HabitTaskType.timed.index) return strings.timeLeft(formatClock(left));
      final unit = habit.unitLabel.trim();
      return unit.isEmpty ? strings.moreToGoal(left) : strings.amountLeft(left, unit);
    }
    if (reminder.nudge) return strings.reminderNudge(habit.name);
    if (reminder.extra) return strings.extraReminder(habit.name);
    return strings.mainReminder;
  }

  Future<void> _schedule({required Habit habit, required PlannedReminder reminder, int amount = 0}) async {
    final when = reminder.when;
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: strings.reminderChannelDescription,
        importance: Importance.high,
        priority: Priority.high,
        actions: [
          if (canMarkDone(habit)) AndroidNotificationAction('done', strings.done, showsUserInterface: false),
          for (final minutes in snoozeMinutes)
            if (snoozeTime(when, minutes) != null)
              AndroidNotificationAction('snooze_$minutes', strings.snoozeMinutes(minutes), showsUserInterface: false),
        ],
      ),
    );
    await _plugin.zonedSchedule(
      reminderNotificationId(habit.id, currentDay(when), slot: reminder.slot),
      habit.name,
      _message(habit, reminder, amount),
      tz.TZDateTime.from(when, tz.local),
      details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
      payload: reminderPayload(habit.id, when),
    );
  }

  Future<void> cancelHabit(int habitId) => _safely(() => _cancelHabit(habitId));

  Future<void> _cancelHabit(int habitId, {bool keepSnooze = false}) async {
    await initialize();
    // Older versions scheduled repeating reminders under these ids.
    for (var day = 0; day <= 7; day++) {
      await _plugin.cancel(_notificationId(habitId, day, false));
      await _plugin.cancel(_notificationId(habitId, day, true));
    }
    for (final pending in await _plugin.pendingNotificationRequests()) {
      if (!isReminderIdOf(pending.id, habitId)) continue;
      if (keepSnooze && pending.id == reminderNotificationId(habitId, currentDay(), slot: snoozeSlot) &&
          reminderHabitId(pending.payload ?? '', DateTime.now()) == habitId) {
        continue;
      }
      await _plugin.cancel(pending.id);
    }
  }

  /// Widget taps and notification actions can run without the app listening.
  /// Update the future plan when a check-in changes smart timing.
  Future<void> afterBackgroundLog(AppDatabase db, int habitId) => _safely(() async {
    final habit = await (db.select(db.habits)..where((h) => h.id.equals(habitId))).getSingleOrNull();
    if (habit == null || !habit.reminderEnabled) return;
    final progress = await ReminderData.forHabit(db, habitId);
    if (progress.done(habit)) await cancelToday(habitId);
    if (habit.smartReminders) {
      await syncHabit(habit, protections: await db.protectionsNow(), progress: progress);
    }
  });

  /// Drops today's reminders for a habit that was just finished (for example
  /// from the widget or the notification's Done button, when the app is closed).
  Future<void> cancelToday(int habitId) => _safely(() async {
        await initialize();
        final today = currentDay();
        await _plugin.cancel(reminderNotificationId(habitId, today, slot: snoozeSlot));
        for (var slot = 0; slot < firstExtraSlot + maxExtraReminders; slot++) {
          await _plugin.cancel(reminderNotificationId(habitId, today, slot: slot));
        }
      });

  static int _notificationId(int habitId, int weekday, bool nudge) =>
      habitId * 100 + (nudge ? 50 : 0) + weekday + 1;

  // ---- Timers -------------------------------------------------------------

  static const _timerChannelId = 'habit_timer';
  static String get _timerChannelName => strings.habitTimers;
  static const _timerPayloadPrefix = 'timer:';

  static int _timerNotificationId(int habitId) => 900000 + habitId;

  /// Shows (or refreshes) the ongoing notification for a habit's timer. While
  /// running the system draws a live clock, so the app does not need to wake up
  /// every second.
  Future<void> showTimer(Habit habit, TimerState timer, {List<TimerAlert> alerts = const []}) => _safely(() async {
        await initialize();
        final now = DateTime.now();
        final elapsed = timer.elapsedSeconds(now);
        final running = timer.isRunning;
        final startMs = now.millisecondsSinceEpoch - elapsed * 1000;
        await _plugin.show(
          _timerNotificationId(habit.id),
          habit.name,
          running ? strings.timerRunning : strings.pausedAt(formatClock(elapsed)),
          NotificationDetails(
            android: AndroidNotificationDetails(
              _timerChannelId,
              _timerChannelName,
              channelDescription: strings.timerChannelDescription,
              importance: Importance.low,
              priority: Priority.low,
              ongoing: true,
              autoCancel: false,
              onlyAlertOnce: true,
              showWhen: running,
              when: startMs,
              usesChronometer: running,
              // Shown in full on the lock screen, like Streaks' timer there.
              visibility: NotificationVisibility.public,
              color: Color(habit.colorValue),
              category: AndroidNotificationCategory.stopwatch,
              actions: [
                AndroidNotificationAction(running ? 'timer_pause' : 'timer_resume', running ? strings.pause : strings.resume, showsUserInterface: false),
                AndroidNotificationAction('timer_save', strings.save, showsUserInterface: false),
              ],
            ),
          ),
          payload: '$_timerPayloadPrefix${habit.id}',
        );
        await _syncTimerAlerts(habit, running ? alerts : const []);
      });

  /// Id of the alert for session [session] (1-based). The last session's alert
  /// is the goal, which keeps its own id from before sessions existed.
  static int _alertId(int habitId, int session, int sessions) =>
      session == sessions ? 910000 + habitId : 100000000 + habitId * 32 + session;

  /// Replaces the scheduled alerts for a timer: one per session end still
  /// ahead, the last being "goal reached". Nothing is scheduled when the timer
  /// is paused, saved or already past the goal.
  Future<void> _syncTimerAlerts(Habit habit, List<TimerAlert> alerts) async {
    await _cancelTimerAlerts(habit.id);
    final now = tz.TZDateTime.now(tz.local);
    for (final alert in alerts) {
      if (alert.secondsFromNow <= 0) continue;
      await _plugin.zonedSchedule(
        _alertId(habit.id, alert.session, alert.sessions),
        alert.isGoal && habit.limitMode
            ? strings.limitReached(habit.name)
            : alert.isGoal
            ? strings.timerGoalMet(habit.name)
            : strings.sessionDone(habit.name, alert.session, alert.sessions),
        alert.isGoal && habit.limitMode
            ? strings.limitAlert
            : alert.isGoal
            ? strings.goalAlert
            : strings.sessionAlert,
        now.add(Duration(seconds: alert.secondsFromNow)),
        NotificationDetails(
          android: AndroidNotificationDetails(
            _channelId,
            _channelName,
            channelDescription: strings.reminderChannelDescription,
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        uiLocalNotificationDateInterpretation: UILocalNotificationDateInterpretation.absoluteTime,
        payload: '$_timerPayloadPrefix${habit.id}',
      );
    }
  }

  Future<void> _cancelTimerAlerts(int habitId) async {
    await _plugin.cancel(910000 + habitId);
    for (var session = 1; session < maxTimerSessions; session++) {
      await _plugin.cancel(100000000 + habitId * 32 + session);
    }
  }

  Future<void> cancelTimer(int habitId) => _safely(() async {
        await initialize();
        await _plugin.cancel(_timerNotificationId(habitId));
        await _cancelTimerAlerts(habitId);
      });

  static Future<void> _dispatch(NotificationResponse response) async {
    await loadDayStart();
    await loadLanguage();
    final action = response.actionId;
    final payload = response.payload ?? '';
    if (action != null && (action == 'done' || action.startsWith('snooze_'))) {
      await instance._safely(() => instance._reminderAction(action, payload));
    } else if (payload.startsWith(_timerPayloadPrefix) && action != null && action.startsWith('timer_')) {
      await _timerAction(action, int.tryParse(payload.substring(_timerPayloadPrefix.length)));
    }
  }

  /// Handles Pause / Resume / Save pressed on the notification. This can run
  /// while the app is closed, so it talks to the database directly.
  static Future<void> _timerAction(String action, int? habitId) async {
    if (habitId == null) return;
    final db = AppDatabase();
    try {
      final now = DateTime.now();
      switch (action) {
        case 'timer_pause':
          await db.pauseTimer(habitId, now);
        case 'timer_resume':
          await db.startTimer(habitId, now);
        case 'timer_save':
          await db.finishTimer(habitId, now);
          await instance.afterBackgroundLog(db, habitId);
      }
      final timer = await db.getTimer(habitId);
      if (timer == null) {
        await instance.cancelTimer(habitId);
        return;
      }
      final habit = await (db.select(db.habits)..where((h) => h.id.equals(habitId))).getSingleOrNull();
      if (habit != null) {
        await instance.showTimer(
          habit,
          AppDatabase.stateOf(timer),
          alerts: await db.timerAlerts(habitId, now),
        );
      }
    } catch (error) {
      debugPrint('Ember timer: $error');
    } finally {
      await db.close();
    }
  }

  static Future<void> _handleResponse(NotificationResponse response) => _dispatch(response);

  @pragma('vm:entry-point')
  static Future<void> habitNotificationBackground(NotificationResponse response) async {
    WidgetsFlutterBinding.ensureInitialized();
    DartPluginRegistrant.ensureInitialized();
    await _dispatch(response);
  }

  Future<void> _reminderAction(String action, String payload) async {
    final db = AppDatabase();
    try {
      final now = DateTime.now();
      final result = await applyReminderAction(db, action, payload, now);
      if (result == null) return;
      final habit = result.habit;
      final later = result.snooze;
      if (later == null) {
        await afterBackgroundLog(db, habit.id);
        await mirrorToHealth(habit, result.before, targetForHabit(habit), currentDay(now));
      } else {
        await initialize();
        await _schedule(
          habit: habit, reminder: PlannedReminder(later, slot: snoozeSlot),
        );
      }
    } finally {
      await db.close();
    }
  }
}

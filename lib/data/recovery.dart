import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/analytics.dart';
import '../core/day.dart';
import '../core/streak.dart';
import 'providers.dart';

/// Look only at recently closed periods. A period beginning before this
/// window may still count when its end falls inside it.
const recoveryLookbackDays = 28;

class RecoveryItem {
  const RecoveryItem({
    required this.view,
    required this.lastUnfinished,
    required this.unfinishedPeriods,
    required this.completedPeriods,
    required this.restartedToday,
  });
  final HabitView view;
  final DateTime lastUnfinished;
  final int unfinishedPeriods;
  final int completedPeriods;
  /// Actual positive progress today, not a claim that the goal or streak
  /// has been completed, restored or retroactively changed.
  final bool restartedToday;
}

/// Recovery is a derived, read-only suggestion, never a new scoring rule.
/// Limits and Health Connect habits use different progress semantics and
/// are deliberately excluded from generic manual restart prompts.
RecoveryItem? recoveryFor(HabitView view, DateTime today) {
  today = startOfDay(today);
  final habit = view.habit;
  final history = view.history;
  if (habit.archivedAt != null || habit.pausedAt != null ||
      habit.healthMetric != 0 || habit.limitMode ||
      !hasStartedBy(habit.createdAt, today) || hasEndedBefore(habit.endDate, today) ||
      !view.isDueOn(today) || view.target <= 0) {
    return null;
  }
  final todayKey = dayKey(today);
  final yesterday = addDays(today, -1);
  final createdKey = dayKey(habit.createdAt);
  // No check-in history means a habit is still getting started, rather than
  // returning to an established routine.
  final priorActivity = history.amounts.entries.any((row) =>
      row.value > 0 && row.key.compareTo(createdKey) >= 0 &&
      row.key.compareTo(todayKey) < 0);
  if (!priorActivity) return null;

  final first = addDays(today, -recoveryLookbackDays);
  final start = schedulePeriodFor(history.timeline.scheduleOn(first), first).start;
  final periods = scorePeriods(
    AnalyticsHabit(
      id: habit.id, start: habit.createdAt, end: habit.endDate,
      timeline: history.timeline, amounts: history.amounts,
      limit: false, protectedDays: history.protectedDays,
    ),
    AnalyticsRange(start, yesterday), today,
  ).where((period) => !period.end.isBefore(first)).toList();
  if (periods.isEmpty || periods.last.outcome == PeriodOutcome.completed) return null;

  final last = periods.last.end;
  // A goal or schedule that was explicitly changed after the last gap is
  // already a fresh plan. Do not remind the user about the previous plan.
  if (history.timeline.at(today).from.compareTo(dayKey(last)) > 0) return null;

  // Flexible quota habits may have restarted earlier in the open period.
  // A genuine check-in after the gap is enough to stop asking them to restart.
  final lastKey = dayKey(last);
  final restartedEarlier = history.amounts.entries.any((row) =>
      row.value > 0 && row.key.compareTo(lastKey) > 0 &&
      row.key.compareTo(todayKey) < 0);
  if (restartedEarlier) return null;

  final restartedToday = view.countToday > 0;
  return RecoveryItem(
    view: view,
    lastUnfinished: last,
    unfinishedPeriods: periods.reversed
        .takeWhile((p) => p.outcome != PeriodOutcome.completed).length,
    completedPeriods: periods.where((p) => p.outcome == PeriodOutcome.completed).length,
    restartedToday: restartedToday,
  );
}

class RecoveryPlan {
  RecoveryPlan(Iterable<HabitView> views, DateTime today) : today = startOfDay(today) {
    final items = [
      for (final view in views)
        if (recoveryFor(view, today) case final item?) item,
    ]..sort((a, b) {
        final date = b.lastUnfinished.compareTo(a.lastUnfinished);
        if (date != 0) return date;
        final order = a.view.habit.sortOrder.compareTo(b.view.habit.sortOrder);
        return order != 0 ? order : a.view.habit.id.compareTo(b.view.habit.id);
      });
    ready = List.unmodifiable(items.where((item) => !item.restartedToday));
    restarted = List.unmodifiable(items.where((item) => item.restartedToday));
  }
  final DateTime today;
  late final List<RecoveryItem> ready;
  late final List<RecoveryItem> restarted;
}

final recoveryPlanProvider = Provider.autoDispose<AsyncValue<RecoveryPlan>>((ref) =>
    ref.watch(liveTodayViewsProvider).whenData((views) => RecoveryPlan(views, currentDay())));

const recoveryDismissedDayKey = 'recovery_prompt_dismissed_day';

/// Dismiss just the optional Home prompt for this logical day. The Progress
/// entry remains available. No habit or progress data is written.
class RecoveryPromptController extends StateNotifier<AsyncValue<String?>> {
  RecoveryPromptController() : super(const AsyncValue.loading()) {
    _load();
  }

  Future<void> _load() async {
    String? day;
    try {
      day = (await SharedPreferences.getInstance()).getString(recoveryDismissedDayKey);
    } catch (_) {}
    if (mounted && state.isLoading) state = AsyncValue.data(day);
  }

  Future<void> dismiss(DateTime today) async {
    final key = dayKey(today);
    state = AsyncValue.data(key);
    try {
      await (await SharedPreferences.getInstance()).setString(recoveryDismissedDayKey, key);
    } catch (_) {
      // Still dismiss for this session when local preference storage fails.
    }
  }
}

final recoveryPromptProvider =
    StateNotifierProvider<RecoveryPromptController, AsyncValue<String?>>(
      (_) => RecoveryPromptController(),
    );

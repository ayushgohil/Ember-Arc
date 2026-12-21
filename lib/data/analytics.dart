import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/analytics.dart';
import '../core/day.dart';
import '../core/habit_category.dart';
import '../core/review.dart';
import 'database.dart';
import 'providers.dart';

/// Keep saved inactive habits in the historical report. Reuse the live
/// database streams, goal timelines and protection records without migration.
final analyticsDataProvider = Provider.autoDispose<AsyncValue<AnalyticsData>>((ref) {
  final habits = ref.watch(allHabitsProvider);
  final completions = ref.watch(completionsProvider);
  final goals = ref.watch(goalsProvider);
  final protections = ref.watch(protectionsProvider);
  final error = habits.error ?? completions.error ?? goals.error ?? protections.error;
  if (error != null) return AsyncValue.error(error, StackTrace.current);
  if (!habits.hasValue || !completions.hasValue || !goals.hasValue || !protections.hasValue) {
    return const AsyncValue.loading();
  }
  return AsyncValue.data(AnalyticsData(
    habits: habits.requireValue,
    completions: completions.requireValue,
    goals: goals.requireValue,
    protections: protections.requireValue,
  ));
});

class AnalyticsData {
  AnalyticsData({
    required this.habits,
    required List<Completion> completions,
    required List<HabitGoal> goals,
    required List<DayProtection> protections,
  }) {
    final byHabit = <int, Map<String, int>>{};
    for (final completion in completions) {
      (byHabit[completion.habitId] ??= {})[completion.day] = completion.amount;
    }
    final versions = <int, List<HabitGoal>>{};
    for (final goal in goals) {
      (versions[goal.habitId] ??= []).add(goal);
    }
    for (final habit in habits) {
      // Pause/archive timestamps only record the current state; there is no
      // historical pause interval table. The day of a stop is left unscored.
      final bounds = [
        if (habit.endDate != null) startOfDay(habit.endDate!),
        if (habit.pausedAt != null) addDays(startOfDay(dayClock(habit.pausedAt!)), -1),
        if (habit.archivedAt != null) addDays(startOfDay(dayClock(habit.archivedAt!)), -1),
      ]..sort();
      _inputs[habit.id] = AnalyticsHabit(
        id: habit.id,
        start: habit.createdAt,
        end: bounds.firstOrNull,
        timeline: timelineFor(habit, versions[habit.id] ?? const []),
        amounts: byHabit[habit.id] ?? const {},
        limit: habit.limitMode,
        protectedDays: protectionFor(protections, habit.id),
      );
    }
  }

  final List<Habit> habits;
  final _inputs = <int, AnalyticsHabit>{};

  List<Habit> available(AnalyticsRange range) => [
    for (final habit in habits)
      if (_inputs[habit.id]!.overlaps(range)) habit,
  ];

  List<Habit> select(AnalyticsRange range, {int? habitId, String? category}) =>
      available(range).where((habit) => habitId != null
          ? habit.id == habitId
          : category == null || categoryKey(habit.category) == categoryKey(category)).toList();

  /// Use the exact same historical goal and lifecycle bounds as analytics.
  ReviewSnapshot reviewFor(ReviewWindow window) =>
      ReviewSnapshot(window: window, habits: _inputs.values);

  AnalyticsReport reportFor(AnalyticsRange range, List<Habit> selected, DateTime today) =>
      AnalyticsReport(range: range, habits: selected.map((habit) => _inputs[habit.id]!), today: today);
}

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/day.dart';
import '../core/habit_category.dart';
import '../core/insights.dart';
import 'database.dart';
import 'providers.dart';

/// Read the same streams as Home. Keep ended habits that were active during
/// the window, even though they no longer have a tile on the selected day.
final insightsProvider = Provider.autoDispose.family<AsyncValue<InsightData>, DateTime>((ref, through) {
  final habits = ref.watch(habitsProvider);
  final completions = ref.watch(completionsProvider);
  final goals = ref.watch(goalsProvider);
  final protections = ref.watch(protectionsProvider);
  final error = habits.error ?? completions.error ?? goals.error ?? protections.error;
  if (error != null) return AsyncValue.error(error, StackTrace.current);
  if (!habits.hasValue || !completions.hasValue || !goals.hasValue || !protections.hasValue) return const AsyncValue.loading();
  return AsyncValue.data(InsightData(
    through: through,
    habits: habits.requireValue,
    completions: completions.requireValue,
    goals: goals.requireValue,
    protections: protections.requireValue,
  ));
});

class InsightData {
  InsightData({
    required this.through,
    required List<Habit> habits,
    required List<Completion> completions,
    required List<HabitGoal> goals,
    List<DayProtection> protections = const [],
  }) {
    final start = insightStart(through);
    final firstKey = dayKey(start);
    final lastKey = dayKey(through);
    final amounts = <int, Map<String, int>>{};
    for (final c in completions) {
      if (c.day.compareTo(firstKey) < 0 || c.day.compareTo(lastKey) > 0) continue;
      (amounts[c.habitId] ??= {})[c.day] = c.amount;
    }
    final versions = <int, List<HabitGoal>>{};
    for (final g in goals) {
      (versions[g.habitId] ??= []).add(g);
    }
    for (final h in habits) {
      if (h.pausedAt != null || h.archivedAt != null ||
          !hasStartedBy(h.createdAt, through) || hasEndedBefore(h.endDate, start)) {
        continue;
      }
      available.add(h);
      final protected = protectionFor(protections, h.id);
      final timeline = timelineFor(h, versions[h.id] ?? const []);
      for (var day = start; !day.isAfter(through); day = addDays(day, 1)) {
        final amount = amounts[h.id]?[dayKey(day)] ?? 0;
        if (amount == 0 && protected.contains(dayKey(day))) continue;
        final goal = dailyGoalOn(
          day: day, start: h.createdAt, end: h.endDate, timeline: timeline,
          amount: amount, limit: h.limitMode,
        );
        if (goal != null) (_byDay[day] ??= {})[h.id] = goal;
      }
    }
  }

  final DateTime through;
  final available = <Habit>[];
  final _byDay = <DateTime, Map<int, DailyGoal>>{};
  late final categories = categoryNames(available.map((h) => h.category));

  List<Habit> select({int? habitId, String? category}) {
    if (habitId != null) return available.where((h) => h.id == habitId).toList();
    if (category == null) return available;
    final key = categoryKey(category);
    return available.where((h) => categoryKey(h.category) == key).toList();
  }

  InsightReport reportFor(List<Habit> selected) {
    final ids = selected.map((h) => h.id).toSet();
    return InsightReport(
      through: through,
      goalsOn: (day) {
        final goals = _byDay[day];
        if (goals == null) return const {};
        if (ids.length == available.length) return goals;
        return {for (final e in goals.entries) if (ids.contains(e.key)) e.key: e.value};
      },
    );
  }
}

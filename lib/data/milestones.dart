import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/strings.dart';
import '../core/day.dart';
import '../core/goals.dart';
import '../core/streak.dart';
import 'database.dart';
import 'providers.dart';

/// Recalculate from saved history so edits, undo and restores apply to both
/// badges and challenges. No writes happen when this screen opens.
final milestonesProvider = Provider.autoDispose<AsyncValue<Milestones>>((ref) {
  ref.watch(dayStartProvider);
  ref.watch(todayProvider);
  final habits = ref.watch(allHabitsProvider);
  final completions = ref.watch(completionsProvider);
  final goals = ref.watch(goalsProvider);
  final protections = ref.watch(protectionsProvider);
  final challenges = ref.watch(challengesProvider);
  final error = habits.error ?? completions.error ?? goals.error ?? protections.error ?? challenges.error;
  if (error != null) return AsyncValue.error(error, StackTrace.current);
  if (!habits.hasValue || !completions.hasValue || !goals.hasValue ||
      !protections.hasValue || !challenges.hasValue) {
    return const AsyncValue.loading();
  }
  return AsyncValue.data(Milestones(
    today: currentDay(),
    habits: habits.requireValue,
    completions: completions.requireValue,
    goals: goals.requireValue,
    protections: protections.requireValue,
    challenges: challenges.requireValue,
  ));
});

class Achievement {
  const Achievement(this.name, this.description, this.count, this.target);
  final String name;
  final String description;
  final int count;
  final int target;
  bool get unlocked => count >= target;
}

class ChallengeProgress {
  ChallengeProgress(this.habit, this.challenge, this.days);
  final Habit habit;
  final HabitChallenge challenge;
  final List<String> days;
  bool get complete => days.length >= challenge.targetDays;
  String? get finishedOn => complete ? days[challenge.targetDays - 1] : null;
}

class Milestones {
  Milestones({
    required this.today,
    required List<Habit> habits,
    required List<Completion> completions,
    required List<HabitGoal> goals,
    required this.protections,
    required List<HabitChallenge> challenges,
  }) {
    final amounts = <int, Map<String, int>>{};
    for (final c in completions) {
      (amounts[c.habitId] ??= {})[c.day] = c.amount;
    }
    final versions = <int, List<HabitGoal>>{};
    for (final g in goals) {
      (versions[g.habitId] ??= []).add(g);
    }
    var total = 0;
    var different = 0;
    var best = 0;
    final lastKey = dayKey(today);
    for (final h in habits) {
      names[h.id] = h.name;
      var through = today;
      for (final bound in [h.pausedAt, h.archivedAt, h.endDate]) {
        if (bound != null && hasEndedBefore(bound, through)) through = startOfDay(bound);
      }
      if (!hasStartedBy(h.createdAt, through)) continue;
      final history = buildHistory(
        h, timelineFor(h, versions[h.id] ?? const []), amounts[h.id] ?? const {}, through,
        protectedDays: protectionFor(protections, h.id),
      );
      final earned = history.doneDays.where((key) {
        final date = parseDayKey(key);
        if (!hasStartedBy(h.createdAt, date) || date.isAfter(through)) return false;
        final schedule = history.scheduleOn(date);
        return schedule.type != ScheduleType.weekdays || schedule.isDue(date);
      }).toList()..sort();
      total += earned.length;
      if (earned.isNotEmpty) different++;
      if (history.stats.bestStreak.length > best) best = history.stats.bestStreak.length;

      final available = h.archivedAt == null && h.pausedAt == null && !hasEndedBefore(h.endDate, today);
      if (available) active.add(history);
      final attempts = challenges.where((c) => c.habitId == h.id).toList()
        ..sort((a, b) => b.startsOn.compareTo(a.startsOn));
      String? next;
      var canStart = available;
      for (final challenge in attempts) {
        final days = [
          for (final key in earned)
            if (key.compareTo(challenge.startsOn) >= 0 && (next == null || key.compareTo(next) < 0)) key,
        ];
        final result = ChallengeProgress(h, challenge, days);
        if (next == null && (!result.complete || result.finishedOn == lastKey)) canStart = false;
        progress.add(result);
        next = challenge.startsOn;
      }
      if (canStart) eligible.add(h);
    }

    final wins = progress.where((p) => p.complete).length;
    achievements = [
      Achievement(strings.firstSpark, strings.meetADailyGoal, total, 1),
      Achievement(strings.variety, strings.meetGoalsForDifferentHabits, different, 3),
      Achievement(strings.doubleDigits, strings.meetDailyGoals, total, 10),
      Achievement(strings.onARoll, strings.buildAStreakOfPeriodsIn, best, 7),
      Achievement(strings.challengeWon, strings.finishAHabitChallenge, wins, 1),
      Achievement(strings.century, strings.meetDailyGoalsLabel, total, 100),
    ];
  }

  final DateTime today;
  final List<DayProtection> protections;
  final names = <int, String>{};
  final active = <HabitHistory>[];
  final eligible = <Habit>[];
  final progress = <ChallengeProgress>[];
  late final List<Achievement> achievements;
  DayProtection? get vacation => protections.where((p) =>
      p.habitId == null && p.endsOn.compareTo(dayKey(today)) >= 0).firstOrNull;
}

import '../../core/goals.dart';
import '../../core/review.dart';
import '../../data/milestones.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';

enum ProgressCardKind { daily, weekly, streak, badge, challenge }

/// Only the selected, already-computed summary is transferred to the composer.
/// No raw history, journal text, health quantities, category or database IDs
/// are accepted by the card. Names are optional and excluded from the image
/// until explicitly enabled.
class ProgressCardData {
  const ProgressCardData({
    required this.kind,
    required this.title,
    required this.value,
    required this.label,
    required this.detail,
    this.status,
    this.rate,
    this.habitName,
    this.start,
    this.end,
  });

  final ProgressCardKind kind;
  final String title;
  final String value;
  final String label;
  final String detail;
  final String? status;
  final double? rate;
  final String? habitName;
  final DateTime? start;
  final DateTime? end;

  factory ProgressCardData.review(ReviewSnapshot snapshot) {
    final window = snapshot.window;
    if (window.mode == ReviewMode.daily) {
      final day = snapshot.days.single;
      return ProgressCardData(
        kind: ProgressCardKind.daily, title: strings.reviewDaily,
        value: day.dailyRate == null ? '—' : '${day.dailyMet}/${day.dailyTotal}',
        label: day.dailyRate == null ? strings.reviewNoFixedGoals : strings.reviewFixedGoals,
        detail: strings.reviewLogs(day.logged),
        status: window.isCurrent ? strings.reviewOpenDay : null,
        rate: day.dailyRate, start: window.selected, end: window.selected,
      );
    }
    final totals = snapshot.closed.current;
    return ProgressCardData(
      kind: ProgressCardKind.weekly, title: strings.reviewWeekly,
      value: totals.percent == null ? '—' : '${totals.percent}%',
      label: strings.reviewClosedGoals,
      detail: totals.total == 0 ? strings.analysisNoPeriods
          : strings.analysisCompleted(totals.completed, totals.total),
      status: window.isCurrent ? strings.reviewOpenWeek : null,
      rate: totals.rate, start: window.start, end: window.end,
    );
  }

  factory ProgressCardData.streak(HabitHistory history) => ProgressCardData(
    kind: ProgressCardKind.streak, title: strings.shareStreakTitle,
    value: history.stats.currentStreak.longLabel,
    label: strings.currentStreak,
    detail: '${strings.bestStreak}: ${history.stats.bestStreak.longLabel}',
    habitName: history.habit.name,
  );

  /// Locked badges and unfinished challenges must never be described as earned.
  static ProgressCardData? badge(Achievement badge) => !badge.unlocked ? null : ProgressCardData(
    kind: ProgressCardKind.badge, title: strings.shareBadgeTitle,
    value: badge.name, label: strings.earned, detail: badge.description,
  );

  static ProgressCardData? challenge(ChallengeProgress challenge) {
    if (!challenge.complete) return null;
    final date = parseDayKey(challenge.finishedOn!);
    return ProgressCardData(
      kind: ProgressCardKind.challenge, title: strings.challengeWon,
      value: strings.daysValue(challenge.challenge.targetDays),
      label: strings.completed,
      detail: strings.analysisCompleted(challenge.challenge.targetDays, challenge.challenge.targetDays),
      habitName: challenge.habit.name, start: date, end: date,
    );
  }
}

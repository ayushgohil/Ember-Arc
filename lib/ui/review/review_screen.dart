import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/goals.dart';
import '../../core/habit_icons.dart';
import '../../core/review.dart';
import '../../core/streak.dart';
import '../../core/timer.dart';
import '../../data/analytics.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_empty_state.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../common/loading_state.dart';
import '../common/text_dialogs.dart';
import '../stats/habit_stats_screen.dart';
import '../share/progress_card_data.dart';
import '../share/progress_card_screen.dart';
import '../notes/journal_editor_screen.dart';
import '../stats/insight_progress.dart';

/// A quiet, read-only recap of saved habit progress. The reflection editor
/// writes the same day note used by Home and Notes; there is no new storage.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key, required this.initialDay, this.initialMode = ReviewMode.daily});
  final DateTime initialDay;
  final ReviewMode initialMode;

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  late DateTime _selected = startOfDay(widget.initialDay);
  late ReviewMode _mode = widget.initialMode;
  bool _saving = false;

  DateTime _firstDate(DateTime today) => DateTime(today.year - 10);
  DateTime _bounded(DateTime day, DateTime today) {
    final first = _firstDate(today);
    if (day.isBefore(first)) return first;
    if (day.isAfter(today)) return today;
    return startOfDay(day);
  }

  void _select(DateTime day, ReviewMode mode) {
    setState(() {
      _selected = _bounded(day, currentDay());
      _mode = mode;
    });
    EmberHaptics.selection(context);
  }

  Future<void> _pick(ReviewWindow window) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _bounded(window.selected, window.today),
      firstDate: _firstDate(window.today),
      lastDate: window.today,
      helpText: strings.reviewDayHint,
    );
    if (picked != null && mounted) _select(picked, _mode);
  }

  Future<void> _reflect(DateTime day) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final actions = ref.read(habitActionsProvider);
      final existing = await actions.loadNote(day);
      if (!mounted) return;
      final answer = await showNoteDialog(
        context,
        title: strings.reviewReflection,
        initialText: existing ?? '',
        onSave: (draft) => actions.saveNoteIfUnchanged(day, existing ?? '', draft),
        hintText: strings.reviewReflectionPrompt,
      );
      if (answer == null || !mounted) return;
      if (mounted) EmberHaptics.selection(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.saveFailed)));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _history(Habit habit, DateTime day) {
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => HabitStatsScreen(habitId: habit.id, initialHabit: habit, initialDay: day),
    ));
  }

  void _retry() {
    ref.invalidate(allHabitsProvider);
    ref.invalidate(completionsProvider);
    ref.invalidate(goalsProvider);
    ref.invalidate(protectionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(dayStartProvider);
    final today = currentDay();
    final window = ReviewWindow(_bounded(_selected, today), today, _mode);
    final data = ref.watch(analyticsDataProvider);
    final notes = ref.watch(allNotesProvider);
    final daily = _mode == ReviewMode.daily;
    final step = daily ? 1 : 7;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.reviewTitle),
        actions: [
          IconButton(
            key: const Key('review-share-card'),
            tooltip: strings.shareCardTitle,
            icon: const Icon(Icons.share_outlined),
            onPressed: !data.hasValue || data.hasError ? null : () =>
                openProgressCard(context, ProgressCardData.review(data.requireValue.reviewFor(window))),
          ),
        ],
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620),
            child: data.when(
              loading: () => const LoadingState(),
              error: (_, __) => LoadErrorState(onRetry: _retry),
              data: (source) {
                final snapshot = source.reviewFor(window);
                final habits = {for (final habit in source.habits) habit.id: habit};
                final dateLabel = daily
                    ? DateFormat.yMMMd().format(window.selected)
                    : '${DateFormat.yMMMd().format(window.start)} – ${DateFormat.yMMMd().format(window.end)}';
                final previous = addDays(window.selected, -step);
                final next = addDays(window.selected, step);
                return ListView(
                  key: PageStorageKey('review-${_mode.name}-${dayKey(window.start)}'),
                  padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.sm, EmberSpace.page, EmberSpace.xxl),
                  children: [
                    Wrap(
                      spacing: EmberSpace.sm,
                      runSpacing: EmberSpace.xs,
                      children: [
                        ChoiceChip(
                          key: const Key('review-daily'),
                          label: Text(strings.reviewDaily),
                          selected: daily,
                          onSelected: (_) => _select(window.selected, ReviewMode.daily),
                        ),
                        ChoiceChip(
                          key: const Key('review-weekly'),
                          label: Text(strings.reviewWeekly),
                          selected: !daily,
                          onSelected: (_) => _select(window.selected, ReviewMode.weekly),
                        ),
                      ],
                    ),
                    const SizedBox(height: EmberSpace.sm),
                    Row(
                      children: [
                        IconButton(
                          key: const Key('review-previous'),
                          tooltip: daily ? strings.previousDay : strings.reviewPreviousWeek,
                          onPressed: window.start.isAfter(daily ? _firstDate(today) : startOfWeek(_firstDate(today)))
                              ? () => _select(previous, _mode) : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Expanded(
                          child: TextButton.icon(
                            key: const Key('review-date-picker'),
                            onPressed: () => _pick(window),
                            icon: const Icon(Icons.calendar_month_outlined, size: 20),
                            label: Text(dateLabel, textAlign: TextAlign.center),
                          ),
                        ),
                        IconButton(
                          key: const Key('review-next'),
                          tooltip: daily ? strings.nextDay : strings.reviewNextWeek,
                          onPressed: window.isCurrent ? null : () => _select(next, _mode),
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                    if (!window.isCurrent)
                      Align(
                        alignment: Alignment.center,
                        child: TextButton(
                          key: const Key('review-current'),
                          onPressed: () => _select(today, _mode),
                          child: Text(daily ? strings.today : strings.reviewCurrentWeek),
                        ),
                      ),
                    const SizedBox(height: EmberSpace.md),
                    if (daily) ...[
                      _DailyOverview(day: snapshot.days.single, isToday: window.isCurrent),
                      const SizedBox(height: EmberSpace.md),
                      _ReflectionCard(
                        notes: notes,
                        date: window.selected,
                        saving: _saving,
                        onEdit: () => _reflect(window.selected),
                        onOpenJournal: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => JournalEditorScreen(day: window.selected),
                        )),
                        onRetry: () => ref.invalidate(allNotesProvider),
                      ),
                      const SizedBox(height: EmberSpace.lg),
                      _SectionTitle(strings.reviewHabitRecap),
                      if (snapshot.days.single.entries.isEmpty)
                        EmberEmptyState(
                          icon: Icons.event_available_outlined,
                          title: strings.reviewEmptyDay,
                          compact: true,
                        ),
                      for (final entry in snapshot.days.single.entries)
                        if (habits[entry.habitId] case final habit?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                            child: _DailyHabit(
                              habit: habit,
                              entry: entry,
                              onTap: () => _history(habit, window.selected),
                            ),
                          ),
                      if (snapshot.days.single.entries.any((entry) => !entry.fixed))
                        Padding(
                          padding: const EdgeInsets.only(top: EmberSpace.sm),
                          child: Text(strings.reviewFlexibleHint, style: Theme.of(context).textTheme.bodySmall),
                        ),
                    ] else ...[
                      _WeeklyOverview(snapshot: snapshot),
                      const SizedBox(height: EmberSpace.lg),
                      _SectionTitle(strings.reviewDayByDay),
                      for (final day in snapshot.days)
                        Padding(
                          padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                          child: _WeekDay(
                            day: day,
                            onTap: () => _select(day.date, ReviewMode.daily),
                          ),
                        ),
                      const SizedBox(height: EmberSpace.lg),
                      _SectionTitle(strings.reviewHabitRecap),
                      if (snapshot.habitSummaries.isEmpty)
                        EmberEmptyState(icon: Icons.event_available_outlined, title: strings.reviewEmptyWeek, compact: true),
                      for (final summary in snapshot.habitSummaries)
                        if (habits[summary.habitId] case final habit?)
                          Padding(
                            padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                            child: _WeekHabit(habit: habit, summary: summary,
                              onTap: () => _history(habit, snapshot.days.lastWhere(
                                (day) => day.entries.any((entry) => entry.habitId == habit.id),
                              ).date)),
                          ),
                      const SizedBox(height: EmberSpace.md),
                      _WeekReflections(
                        notes: notes,
                        window: window,
                        onTap: (day) => _select(day, ReviewMode.daily),
                        onRetry: () => ref.invalidate(allNotesProvider),
                      ),
                    ],
                    const SizedBox(height: EmberSpace.md),
                    Text(strings.reviewHistoryHint, style: Theme.of(context).textTheme.bodySmall),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);
  final String label;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: EmberSpace.sm),
    child: Semantics(header: true, child: Text(label, style: Theme.of(context).textTheme.titleMedium)),
  );
}

class _DailyOverview extends StatelessWidget {
  const _DailyOverview({required this.day, required this.isToday});
  final ReviewDay day;
  final bool isToday;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final rate = day.dailyRate;
    final statuses = [
      (ReviewOutcome.partial, strings.calendarPartial),
      (ReviewOutcome.pending, strings.toDo),
      (ReviewOutcome.missed, strings.calendarMissed),
      (ReviewOutcome.overLimit, strings.overLimitLabel),
      (ReviewOutcome.protected, strings.streakProtected),
    ];
    return EmberSurface(
      key: const Key('review-day-overview'),
      raised: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isToday) Text(strings.reviewOpenDay, style: theme.labelMedium),
          const SizedBox(height: EmberSpace.xs),
          Text(rate == null ? '—' : '${day.dailyMet}/${day.dailyTotal}',
              key: const Key('review-daily-score'),
              style: theme.headlineLarge?.copyWith(color: EmberColors.accentText, fontWeight: FontWeight.w700)),
          Text(rate == null ? strings.reviewNoFixedGoals : strings.reviewFixedGoals, style: theme.titleMedium),
          if (rate != null) ...[
            const SizedBox(height: EmberSpace.md),
            InsightProgress(value: rate, height: 10, semanticLabel: strings.reviewFixedGoals),
          ],
          const SizedBox(height: EmberSpace.md),
          Wrap(
            spacing: EmberSpace.lg,
            runSpacing: EmberSpace.xs,
            children: [
              Text(strings.reviewLogs(day.logged), style: theme.labelLarge),
              for (final (outcome, label) in statuses)
                if (day.count(outcome) > 0) Text('${day.count(outcome)} · $label', style: theme.labelLarge),
            ],
          ),
        ],
      ),
    );
  }
}

String _outcomeLabel(ReviewEntry entry) => switch (entry.outcome) {
  ReviewOutcome.completed => entry.limit ? strings.withinLimit : strings.completed,
  ReviewOutcome.partial => strings.calendarPartial,
  ReviewOutcome.pending => strings.toDo,
  ReviewOutcome.missed => strings.calendarMissed,
  ReviewOutcome.overLimit => strings.overLimitLabel,
  ReviewOutcome.protected => strings.streakProtected,
  ReviewOutcome.flexible => strings.reviewFlexible,
  ReviewOutcome.offDay => strings.offDay,
};

IconData _outcomeIcon(ReviewOutcome outcome) => switch (outcome) {
  ReviewOutcome.completed => Icons.check_circle_outline_rounded,
  ReviewOutcome.partial => Icons.timelapse_rounded,
  ReviewOutcome.pending => Icons.radio_button_unchecked_rounded,
  ReviewOutcome.missed => Icons.remove_circle_outline_rounded,
  ReviewOutcome.overLimit => Icons.warning_amber_rounded,
  ReviewOutcome.protected => Icons.shield_outlined,
  ReviewOutcome.flexible => Icons.event_repeat_rounded,
  ReviewOutcome.offDay => Icons.event_available_outlined,
};

String _amountLabel(Habit habit, ReviewEntry entry) {
  final timed = habit.taskType == HabitTaskType.timed.index;
  final amount = timed ? formatClock(entry.amount) : '${entry.amount}';
  final unit = habit.unitLabel.trim();
  final target = timed ? formatClock(entry.target) : '${entry.target}${unit.isEmpty ? '' : ' $unit'}';
  if (entry.limit) {
    return strings.usedOf(timed || unit.isEmpty ? amount : '$amount $unit', target);
  }
  return '$amount / $target';
}

class _DailyHabit extends StatelessWidget {
  const _DailyHabit({required this.habit, required this.entry, required this.onTap});
  final Habit habit;
  final ReviewEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final color = emberReadableForeground(Color(habit.colorValue), [EmberColors.surface], minimum: 3);
    final label = _outcomeLabel(entry);
    return EmberSurface(
      key: Key('review-habit-${habit.id}'),
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EmberSpace.cardPadding,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: Color.alphaBlend(color.withValues(alpha: .13), EmberColors.surface),
                child: Icon(habitIconFor(habit.iconKey), color: color),
              ),
              const SizedBox(width: EmberSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name, style: theme.titleSmall),
                    const SizedBox(height: EmberSpace.xs),
                    Text(entry.schedule.describe(), style: theme.bodySmall),
                    if (entry.outcome != ReviewOutcome.offDay || entry.logged)
                      Text(_amountLabel(habit, entry), style: theme.bodyMedium),
                    const SizedBox(height: EmberSpace.xs),
                    Row(
                      children: [
                        Icon(_outcomeIcon(entry.outcome), size: 18,
                            color: entry.met ? EmberColors.accentText : EmberColors.textMuted),
                        const SizedBox(width: EmberSpace.xs),
                        Expanded(child: Text(label, style: theme.labelMedium)),
                      ],
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeeklyOverview extends StatelessWidget {
  const _WeeklyOverview({required this.snapshot});
  final ReviewSnapshot snapshot;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final totals = snapshot.closed.current;
    final comparison = snapshot.closed.changePoints;
    return EmberSurface(
      key: const Key('review-week-overview'),
      raised: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (snapshot.window.isCurrent)
            Text(strings.reviewOpenWeek, style: theme.labelMedium),
          const SizedBox(height: EmberSpace.xs),
          Text(totals.percent == null ? '—' : '${totals.percent}%',
              key: const Key('review-weekly-score'),
              style: theme.headlineLarge?.copyWith(color: EmberColors.accentText, fontWeight: FontWeight.w700)),
          Text(strings.reviewClosedGoals, style: theme.titleMedium),
          const SizedBox(height: EmberSpace.xs),
          Text(totals.total == 0 ? strings.analysisNoPeriods : strings.analysisCompleted(totals.completed, totals.total)),
          if (totals.rate != null) ...[
            const SizedBox(height: EmberSpace.md),
            InsightProgress(value: totals.rate!, partial: totals.partial / totals.total, height: 10,
                semanticLabel: strings.reviewClosedGoals),
            const SizedBox(height: EmberSpace.xs),
            Text(strings.analysisMonthCounts(totals.completed, totals.partial, totals.missed), style: theme.bodySmall),
          ],
          const SizedBox(height: EmberSpace.sm),
          Text(strings.analysisClosedHint, style: theme.bodySmall),
          const Divider(height: 24),
          Wrap(
            spacing: EmberSpace.lg,
            runSpacing: EmberSpace.xs,
            children: [
              Text(strings.reviewLoggedDays(snapshot.activeDays), style: theme.labelLarge),
              Text(strings.reviewLogs(snapshot.logs), style: theme.labelLarge),
            ],
          ),
          const SizedBox(height: EmberSpace.sm),
          Text(comparison == null ? strings.analysisNoComparison : strings.analysisPoints(comparison), style: theme.titleSmall),
          if (comparison != null)
            Text(strings.reviewComparedLastWeek, style: theme.bodySmall),
        ],
      ),
    );
  }
}

class _WeekDay extends StatelessWidget {
  const _WeekDay({required this.day, required this.onTap});
  final ReviewDay day;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return EmberSurface(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('review-week-day-${dayKey(day.date)}'),
        onTap: onTap,
        child: Padding(
          padding: EmberSpace.cardPadding,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(DateFormat.MMMEd().format(day.date), style: theme.titleSmall),
                    Text(day.dailyRate == null ? strings.reviewNoFixedGoals
                        : '${day.dailyMet}/${day.dailyTotal} · ${strings.reviewFixedGoals}',
                        style: theme.bodySmall),
                    Text(strings.reviewLogs(day.logged), style: theme.bodySmall),
                    if (day.dailyRate != null) ...[
                      const SizedBox(height: EmberSpace.sm),
                      InsightProgress(value: day.dailyRate!, semanticLabel: strings.reviewFixedGoals),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: EmberSpace.sm),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

class _WeekHabit extends StatelessWidget {
  const _WeekHabit({required this.habit, required this.summary, required this.onTap});
  final Habit habit;
  final ReviewHabit summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final totals = summary.closed;
    return EmberSurface(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('review-week-habit-${habit.id}'),
        onTap: onTap,
        child: Padding(
          padding: EmberSpace.cardPadding,
          child: Row(
            children: [
              Icon(habitIconFor(habit.iconKey),
                  color: emberReadableForeground(Color(habit.colorValue), [EmberColors.surface], minimum: 3)),
              const SizedBox(width: EmberSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(habit.name, style: theme.titleSmall),
                    Text('${strings.reviewLoggedDays(summary.loggedDays)} · ${strings.reviewMetDays(summary.metDays)}', style: theme.bodySmall),
                    const SizedBox(height: EmberSpace.xs),
                    Text(totals.total == 0 ? strings.analysisNoPeriods : strings.analysisCompleted(totals.completed, totals.total), style: theme.bodyMedium),
                    if (totals.rate != null) ...[
                      const SizedBox(height: EmberSpace.sm),
                      InsightProgress(value: totals.rate!, partial: totals.partial / totals.total,
                          color: Color(habit.colorValue), semanticLabel: strings.reviewClosedGoals),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: EmberSpace.sm),
              const Icon(Icons.chevron_right_rounded, size: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _ReflectionCard extends StatelessWidget {
  const _ReflectionCard({required this.notes, required this.date, required this.saving,
    required this.onEdit, required this.onOpenJournal, required this.onRetry});
  final AsyncValue<List<DayNote>> notes;
  final DateTime date;
  final bool saving;
  final VoidCallback onEdit;
  final VoidCallback onOpenJournal;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => EmberSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(strings.reviewReflection),
        notes.when(
          loading: () => Text(strings.loadingHabits),
          error: (_, __) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.reviewNoteUnavailable),
              TextButton(onPressed: onRetry, child: Text(strings.tryAgain)),
            ],
          ),
          data: (rows) {
            final note = rows.where((n) => n.day == dayKey(date)).firstOrNull;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(note?.note ?? strings.reviewReflectionPrompt,
                    key: const Key('review-reflection-text'), maxLines: 6, overflow: TextOverflow.ellipsis),
                const SizedBox(height: EmberSpace.sm),
                Wrap(
                  spacing: EmberSpace.sm,
                  runSpacing: EmberSpace.xs,
                  children: [
                    TextButton.icon(
                      key: const Key('review-edit-reflection'),
                      onPressed: saving ? null : onEdit,
                      icon: const Icon(Icons.edit_note_rounded),
                      label: Text(note == null ? strings.reviewAddReflection : strings.reviewEditReflection),
                    ),
                    TextButton.icon(
                      key: const Key('review-open-journal'),
                      onPressed: saving ? null : onOpenJournal,
                      icon: const Icon(Icons.menu_book_rounded),
                      label: Text(strings.journalOpen),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

class _WeekReflections extends StatelessWidget {
  const _WeekReflections({required this.notes, required this.window, required this.onTap, required this.onRetry});
  final AsyncValue<List<DayNote>> notes;
  final ReviewWindow window;
  final ValueChanged<DateTime> onTap;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => EmberSurface(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _SectionTitle(strings.reviewReflections),
        notes.when(
          loading: () => Text(strings.loadingHabits),
          error: (_, __) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(strings.reviewNoteUnavailable),
              TextButton(onPressed: onRetry, child: Text(strings.tryAgain)),
            ],
          ),
          data: (rows) {
            final first = dayKey(window.start);
            final last = dayKey(window.end);
            final found = rows.where((n) => n.day.compareTo(first) >= 0 && n.day.compareTo(last) <= 0).toList()
              ..sort((a, b) => a.day.compareTo(b.day));
            return found.isEmpty ? Text(strings.reviewNoReflections) : Column(
              children: [
                for (final note in found)
                  ListTile(
                    key: Key('review-note-${note.day}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(DateFormat.MMMEd().format(parseDayKey(note.day))),
                    subtitle: Text(note.note, maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => onTap(parseDayKey(note.day)),
                  ),
              ],
            );
          },
        ),
      ],
    ),
  );
}

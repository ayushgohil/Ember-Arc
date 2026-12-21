import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/habit_icons.dart';
import '../../core/streak.dart';
import '../../data/providers.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_navigation.dart';
import '../add_habit/add_habit_screen.dart';
import '../common/open_link.dart';
import '../common/text_dialogs.dart';
import '../stats/habit_stats_screen.dart';
import '../stats/habit_day_summary.dart';
import '../timer/timer_screen.dart';
import 'habit_log_feedback.dart';
import 'dashboard_preferences.dart';

enum _HabitDestination { timer, history, edit }

Future<void> showHabitDetails(
  BuildContext context, WidgetRef ref, HabitView view, DateTime day, {
  HabitHeroTag? heroTag,
}) async {
  final actions = ref.read(habitActionsProvider);
  final habit = view.habit;
  final display = ref.read(dashboardPreferencesProvider.notifier);
  final pinned = ref.read(dashboardPreferencesProvider).pinnedIds.contains(habit.id);
  Future<_HabitDestination?>? sheetDismissed;
  final destination = await showModalBottomSheet<_HabitDestination>(
    context: context,
    sheetAnimationStyle: EmberMotion.sheetStyle(context),
    backgroundColor: EmberColors.surfaceHigh,
    showDragHandle: true,
    // Without this the sheet is capped at 9/16 of the screen height and the
    // menu overflows on most phones.
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      // showModalBottomSheet's result arrives when pop begins, not when its
      // overlay is gone. Wait for the actual route completion before pushing.
      sheetDismissed = ModalRoute.of<_HabitDestination>(sheetContext)?.completed;
      void choose(_HabitDestination destination) {
        if (ModalRoute.of(sheetContext)?.isCurrent ?? false) {
          Navigator.of(sheetContext).pop(destination);
        }
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
          // Scrollable so a short screen or a large font never overflows.
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: Color(habit.colorValue).withValues(alpha: .18),
                      child: Icon(habitIconFor(habit.iconKey), color: Color(habit.colorValue)),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(habit.name, style: Theme.of(context).textTheme.titleLarge),
                          if (habit.category.isNotEmpty)
                            Text(habit.category, style: TextStyle(color: EmberColors.glow)),
                          Text(view.schedule.describe(), style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: EmberColors.textMuted)),
                        ],
                      ),
                    ),
                    IconButton(
                      key: Key('dashboard-pin-${habit.id}'),
                      tooltip: pinned ? strings.dashboardUnpin : strings.dashboardPin,
                      icon: Icon(pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined, color: EmberColors.accentText),
                      onPressed: () async {
                        await display.togglePin(habit.id);
                        if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                HabitDayProgressCard(
                  summary: HabitDaySummary(view.history, day, through: currentDay()),
                  compact: true,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 18,
                  runSpacing: 10,
                  children: [
                    _Stat(label: strings.current, value: view.stats.currentStreak.longLabel),
                    _Stat(label: strings.best, value: view.stats.bestStreak.longLabel),
                    _Stat(label: strings.completion, value: '${(view.stats.completionRate * 100).round()}%'),
                  ],
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.insights_rounded),
                  title: Text(strings.statsHistory),
                  subtitle: Text(strings.historyHint),
                  onTap: () => choose(_HabitDestination.history),
                ),
                if (habit.linkUrl.isNotEmpty)
                  ListTile(
                    key: const Key('open-link'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.open_in_new_rounded),
                    title: Text(strings.openLink),
                    subtitle: Text(habit.linkUrl, maxLines: 1, overflow: TextOverflow.ellipsis),
                    onTap: () async {
                      final opened = await linkOpener.open(habit.linkUrl);
                      if (!opened && sheetContext.mounted) {
                        ScaffoldMessenger.of(sheetContext).showSnackBar(
                          SnackBar(content: Text(strings.couldNotOpenThatLink)),
                        );
                      }
                    },
                  ),
                if (habit.taskType == HabitTaskType.timed.index)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.timer_outlined),
                    title: Text(strings.timer),
                    subtitle: Text(strings.timerHint),
                    onTap: () => choose(_HabitDestination.timer),
                  ),
                if (habit.taskType != HabitTaskType.timed.index && habit.healthMetric == 0 && (habit.unitLabel.trim().isNotEmpty || habit.stepSize > 1))
                  ListTile(
                    key: const Key('log-amount'),
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.add_circle_outline_rounded),
                    title: Text(strings.logAnAmount),
                    subtitle: Text(strings.addAmountFor(habit.unitLabel.trim().isEmpty ? '' : ' (${habit.unitLabel.trim()})', DateFormat('d MMM').format(day))),
                    onTap: () async {
                      final amount = await showAmountDialog(sheetContext, habitName: habit.name, unit: habit.unitLabel.trim());
                      if (amount != null && sheetContext.mounted) {
                        final before = ref.read(habitViewsProvider).valueOrNull;
                        final nextAmount = view.countToday + amount;
                        await actions.setAmount(view, day, nextAmount);
                        if (sheetContext.mounted) {
                          playHabitLogFeedback(
                            sheetContext,
                            ref,
                            view: view,
                            savedAmount: nextAmount,
                            day: day,
                            before: before,
                          );
                        }
                      }
                      if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                    },
                  ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.edit_outlined),
                  title: Text(strings.editHabit),
                  onTap: () => choose(_HabitDestination.edit),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.note_alt_outlined),
                  title: Text(strings.dayNote),
                  subtitle: Text(strings.noteFor(DateFormat('d MMM yyyy').format(day))),
                  onTap: () async {
                    final existing = await actions.loadNote(day);
                    if (!sheetContext.mounted) return;
                    await showNoteDialog(
                      sheetContext,
                      title: strings.dailyNote,
                      initialText: existing ?? '',
                      onSave: (draft) => actions.saveNoteIfUnchanged(day, existing ?? '', draft),
                      hintText: strings.howDidThisDayGo,
                      maxLength: 500,
                    );
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(habit.pausedAt == null ? Icons.pause_circle_outline : Icons.play_circle_outline),
                  title: Text(habit.pausedAt == null ? strings.pause : strings.resume),
                  subtitle: Text(strings.pauseHint),
                  onTap: () async {
                    if (habit.pausedAt == null) {
                      await actions.pause(habit.id);
                    } else {
                      await actions.resume(habit.id);
                    }
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.inventory_2_outlined),
                  title: Text(strings.archive),
                  subtitle: Text(strings.archiveHint),
                  onTap: () async {
                    await actions.archive(habit.id);
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.delete_outline_rounded),
                  title: Text(strings.delete),
                  subtitle: Text(strings.deleteHint),
                  onTap: () async {
                    final confirmed = await showDialog<bool>(
                      context: sheetContext,
                      builder: (dialogContext) => AlertDialog(
                        title: Text(strings.deleteHabit),
                        content: Text(strings.deleteWarning(habit.name)),
                        actions: [
                          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(strings.cancel)),
                          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(strings.delete)),
                        ],
                      ),
                    );
                    if (confirmed != true) return;
                    await actions.delete(habit.id);
                    await display.removePin(habit.id);
                    if (sheetContext.mounted) Navigator.of(sheetContext).pop();
                  },
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
  if (destination == null) return;
  final dismissed = sheetDismissed;
  if (dismissed != null) await dismissed;
  if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
  final screen = switch (destination) {
    _HabitDestination.timer => TimerScreen(habitId: habit.id, heroTag: heroTag, initialHabit: habit),
    _HabitDestination.history => HabitStatsScreen(habitId: habit.id, heroTag: heroTag, initialHabit: habit, initialDay: day),
    _HabitDestination.edit => AddHabitScreen(habit: habit),
  };
  await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.labelMedium?.copyWith(color: EmberColors.textMuted)),
      Text(value, style: Theme.of(context).textTheme.titleMedium),
    ],
  );
}

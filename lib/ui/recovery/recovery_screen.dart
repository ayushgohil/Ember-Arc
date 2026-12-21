import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/habit_icons.dart';
import '../../data/providers.dart';
import '../../data/recovery.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../add_habit/add_habit_screen.dart';
import '../common/ember_empty_state.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../common/loading_state.dart';
import '../milestones/milestones_screen.dart';
import '../stats/habit_stats_screen.dart';

Future<void> openRecoveryScreen(BuildContext context) async {
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => const RecoveryScreen(),
  ));
}

/// Non-blocking Today entry. Only shown for the real current habit day and
/// when the user has not already dismissed it or restarted all suggestions.
class HomeRecoveryPrompt extends ConsumerWidget {
  const HomeRecoveryPrompt({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(recoveryPlanProvider).asData?.value;
    final preference = ref.watch(recoveryPromptProvider);
    if (plan == null || plan.ready.isEmpty || !preference.hasValue ||
        preference.valueOrNull == dayKey(plan.today)) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.xs, EmberSpace.page, EmberSpace.sm),
      child: EmberSurface(
        padding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          Expanded(
            child: ListTile(
              key: const Key('home-recovery'),
              leading: Icon(Icons.restart_alt_rounded, color: EmberColors.accentText),
              title: Text(strings.recoveryTitle),
              subtitle: Text(strings.recoveryReadyCount(plan.ready.length)),
              onTap: () => openRecoveryScreen(context),
            ),
          ),
          IconButton(
            key: const Key('home-recovery-dismiss'),
            tooltip: strings.recoveryHideToday,
            icon: const Icon(Icons.close_rounded),
            onPressed: () {
              EmberHaptics.selection(context);
              ref.read(recoveryPromptProvider.notifier).dismiss(plan.today);
            },
          ),
          const SizedBox(width: 4),
        ]),
      ),
    );
  }
}

class RecoveryScreen extends ConsumerWidget {
  const RecoveryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(recoveryPlanProvider);
    return Scaffold(
      appBar: AppBar(title: Text(strings.recoveryTitle)),
      body: SafeArea(
        child: state.when(
          loading: () => const LoadingState(),
          error: (_, __) => LoadErrorState(onRetry: () {
            ref.invalidate(habitsProvider);
            ref.invalidate(completionsProvider);
            ref.invalidate(goalsProvider);
            ref.invalidate(protectionsProvider);
          }),
          data: (plan) => Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: EmberSpace.pagePadding,
                children: [
                  EmberSurface(
                    raised: true,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Icon(Icons.restart_alt_rounded, size: 32, color: EmberColors.accentText),
                      const SizedBox(height: EmberSpace.sm),
                      Text(strings.recoveryFreshStart, style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: EmberSpace.xs),
                      Text(strings.recoveryEncouragement),
                    ]),
                  ),
                  const SizedBox(height: EmberSpace.md),
                  if (plan.ready.isEmpty && plan.restarted.isEmpty)
                    EmberEmptyState(
                      icon: Icons.check_circle_outline_rounded,
                      title: strings.recoveryEmptyTitle,
                      message: strings.recoveryEmptyHint,
                      compact: true,
                    ),
                  if (plan.ready.isNotEmpty) ...[
                    _SectionTitle(strings.recoveryReady),
                    for (final item in plan.ready)
                      Padding(
                        padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                        child: _RecoveryCard(item: item),
                      ),
                  ],
                  if (plan.restarted.isNotEmpty) ...[
                    _SectionTitle(strings.recoveryRestarted),
                    for (final item in plan.restarted)
                      Padding(
                        padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                        child: _RecoveryCard(item: item),
                      ),
                  ],
                  const SizedBox(height: EmberSpace.md),
                  EmberSurface(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(strings.recoveryNeedBreak, style: Theme.of(context).textTheme.titleMedium),
                      const SizedBox(height: EmberSpace.xs),
                      Text(strings.recoveryBreakHint),
                      const SizedBox(height: EmberSpace.sm),
                      TextButton.icon(
                        key: const Key('recovery-time-off'),
                        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                          builder: (_) => const MilestonesScreen(initialTab: 2),
                        )),
                        icon: const Icon(Icons.beach_access_rounded),
                        label: Text(strings.timeOff),
                      ),
                    ]),
                  ),
                  const SizedBox(height: EmberSpace.md),
                  Text(strings.recoveryRulesHint, style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: EmberSpace.sm),
    child: Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
  );
}

class _RecoveryCard extends StatelessWidget {
  const _RecoveryCard({required this.item});
  final RecoveryItem item;

  @override
  Widget build(BuildContext context) {
    final view = item.view;
    final habit = view.habit;
    final colors = Theme.of(context).colorScheme;
    final color = emberReadableForeground(Color(habit.colorValue), [colors.surface], minimum: 3);
    final date = MaterialLocalizations.of(context).formatMediumDate(item.lastUnfinished);
    return EmberSurface(
      key: Key('recovery-habit-${habit.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CircleAvatar(
            backgroundColor: color.withValues(alpha: .13),
            child: Icon(habitIconFor(habit.iconKey), color: color),
          ),
          const SizedBox(width: EmberSpace.sm),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(habit.name, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: EmberSpace.xs),
            Text(view.schedule.describe(), style: Theme.of(context).textTheme.bodySmall),
          ])),
          if (item.restartedToday)
            Icon(Icons.check_circle_outline_rounded, color: EmberColors.accentText, semanticLabel: strings.recoveryRestarted),
        ]),
        const SizedBox(height: EmberSpace.sm),
        if (item.restartedToday)
          Text(strings.recoveryLoggedToday, style: Theme.of(context).textTheme.bodyMedium)
        else ...[
          Text(strings.recoveryLastUnfinished(date), style: Theme.of(context).textTheme.bodyMedium),
          Text(strings.recoveryUnfinishedPeriods(item.unfinishedPeriods),
              style: Theme.of(context).textTheme.bodySmall),
          if (item.completedPeriods > 0)
            Text(strings.recoveryPreviousWins(item.completedPeriods),
                style: Theme.of(context).textTheme.bodySmall),
          const SizedBox(height: EmberSpace.sm),
          Text(strings.recoveryNextStep, style: Theme.of(context).textTheme.bodyMedium),
        ],
        const SizedBox(height: EmberSpace.sm),
        Wrap(spacing: EmberSpace.sm, runSpacing: EmberSpace.xs, children: [
          FilledButton.tonalIcon(
            key: Key('recovery-open-${habit.id}'),
            icon: Icon(item.restartedToday ? Icons.insights_rounded : Icons.arrow_forward_rounded),
            label: Text(item.restartedToday ? strings.recoveryViewProgress : strings.recoveryOpenHabit),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => HabitStatsScreen(habitId: habit.id, initialHabit: habit, initialDay: currentDay()),
            )),
          ),
          if (!item.restartedToday)
            OutlinedButton.icon(
              key: Key('recovery-edit-${habit.id}'),
              icon: const Icon(Icons.edit_calendar_outlined),
              label: Text(strings.recoveryReviewGoal),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => AddHabitScreen(habit: habit),
              )),
            ),
        ]),
        if (!item.restartedToday)
          Padding(
            padding: const EdgeInsets.only(top: EmberSpace.xs),
            child: Text(strings.recoveryAdjustHint, style: Theme.of(context).textTheme.bodySmall),
          ),
      ]),
    );
  }
}

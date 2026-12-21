import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../core/timer.dart';
import '../../core/habit_icons.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../common/ember_surface.dart';
import '../../theme/ember_design.dart';
import '../common/ember_navigation.dart';
import 'timer_screen.dart';

/// Shows a tappable row on Home for every timer that is running or paused.
class RunningTimersBanner extends ConsumerWidget {
  const RunningTimersBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timers = ref.watch(timersProvider).valueOrNull ?? const <ActiveTimer>[];
    final habits = ref.watch(allHabitsProvider).valueOrNull ?? const <Habit>[];
    final rows = <Widget>[];
    for (final timer in timers) {
      final habit = habits.where((h) => h.id == timer.habitId).firstOrNull;
      if (habit == null) continue;
      final state = AppDatabase.stateOf(timer);
      final tag = (
        habitId: habit.id,
        day: timer.day,
        origin: HabitHeroOrigin.timerBanner,
      );
      rows.add(
        Padding(
          padding: const EdgeInsets.only(bottom: EmberSpace.sm),
          child: EmberSurface(
            padding: EdgeInsets.zero,
            raised: true,
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              key: Key('timer-banner-${habit.id}'),
              leading: HabitSharedIcon(
                tag: tag,
                icon: habitIconFor(habit.iconKey),
                color: Color(habit.colorValue),
                size: 24,
              ),
              title: Text(habit.name),
              subtitle: Text(
                state.isRunning
                    ? strings.timerRunning
                    : strings.pausedAt(formatClock(state.elapsedSeconds(DateTime.now()))),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => TimerScreen(habitId: habit.id, heroTag: tag, initialHabit: habit)),
              ),
            ),
          ),
        ),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.xs, EmberSpace.page, EmberSpace.sm),
      child: Column(children: rows),
    );
  }
}

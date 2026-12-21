import 'dart:async';
import 'dart:ui' as ui show FontFeature;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../core/timer.dart';
import '../../core/habit_icons.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_surface.dart';
import '../../theme/ember_design.dart';
import '../common/ember_navigation.dart';
import 'timer_screen.dart';

/// Shows a tappable row on Home for every timer that is running or paused.
/// One presentation ticker refreshes all running rows; paused rows stay still.
/// Nothing is written to the database by this ticker.
class RunningTimersBanner extends ConsumerStatefulWidget {
  const RunningTimersBanner({super.key});

  @override
  ConsumerState<RunningTimersBanner> createState() => _RunningTimersBannerState();
}

class _RunningTimersBannerState extends ConsumerState<RunningTimersBanner> {
  Timer? _ticker;

  void _syncTicker(bool running) {
    if (running && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!running && _ticker != null) {
      _ticker!.cancel();
      _ticker = null;
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final timers = ref.watch(timersProvider).valueOrNull ?? const <ActiveTimer>[];
    final habits = ref.watch(allHabitsProvider).valueOrNull ?? const <Habit>[];
    final now = DateTime.now();
    final rows = <Widget>[];
    var running = false;
    for (final timer in timers) {
      final habit = habits.where((h) => h.id == timer.habitId).firstOrNull;
      if (habit == null) continue;
      final state = AppDatabase.stateOf(timer);
      running = running || state.isRunning;
      final elapsed = formatClock(state.elapsedSeconds(now));
      final tag = (
        habitId: habit.id,
        day: timer.day,
        origin: HabitHeroOrigin.timerBanner,
      );
      final accent = emberReadableForeground(Color(habit.colorValue), [EmberColors.surfaceHigh]);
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
              subtitle: Row(
                children: [
                  Icon(
                    state.isRunning ? Icons.play_circle_outline_rounded : Icons.pause_circle_outline_rounded,
                    color: state.isRunning ? accent : EmberColors.textMuted,
                    size: 16,
                  ),
                  const SizedBox(width: EmberSpace.xs),
                  Expanded(
                    child: Text(
                      state.isRunning
                          ? '${strings.timerRunning} · $elapsed'
                          : strings.pausedAt(elapsed),
                      key: Key('timer-banner-clock-${habit.id}'),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: EmberColors.textMuted,
                        fontFeatures: const [ui.FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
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
    // Keep compatibility with the minimum Flutter SDK (3.27).
    // ignore: deprecated_member_use
    _syncTicker(running && TickerMode.of(context));
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.xs, EmberSpace.page, EmberSpace.sm),
      child: Column(children: rows),
    );
  }
}

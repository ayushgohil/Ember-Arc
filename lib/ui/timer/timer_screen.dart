import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/goals.dart';
import '../../core/habit_icons.dart';
import '../../core/timer.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../common/ember_navigation.dart';
import 'focus_timer_dial.dart';
import 'focus_sessions.dart';

/// Sessions longer than this (4 hours) ask for confirmation before saving.
const longSessionSeconds = 4 * 3600;

/// Full-screen timer for a timed habit.
class TimerScreen extends ConsumerStatefulWidget {
  const TimerScreen({super.key, required this.habitId, this.heroTag, this.initialHabit});
  final int habitId;
  final HabitHeroTag? heroTag;
  final Habit? initialHabit;

  @override
  ConsumerState<TimerScreen> createState() => _TimerScreenState();
}

class _TimerScreenState extends ConsumerState<TimerScreen> {
  Timer? _ticker;
  bool _focus = false;
  bool _working = false;

  /// Serialize explicit actions while a DB write or confirmation is pending.
  /// The timer continues to derive its time from persisted wall-clock state.
  Future<void> _perform(Future<void> Function() action) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await action();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.timerActionFailed)),
        );
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  /// Redraws every second, but only while a timer is actually running.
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

  Widget _title(Habit habit) => HabitNavigationTitle(
    name: habit.name,
    icon: habitIconFor(habit.iconKey),
    color: Color(habit.colorValue),
    tag: widget.heroTag,
  );

  @override
  Widget build(BuildContext context) {
    final habits = ref.watch(allHabitsProvider).valueOrNull;
    final timers = ref.watch(timersProvider).valueOrNull;
    final completions = ref.watch(completionsProvider).valueOrNull;
    final goals = ref.watch(goalsProvider).valueOrNull;
    final habit = habits?.where((h) => h.id == widget.habitId).firstOrNull;
    if (habits == null || timers == null || completions == null || goals == null || habit == null) {
      _syncTicker(false);
      final initial = habit ?? widget.initialHabit;
      return Scaffold(
        appBar: AppBar(title: initial == null ? null : _title(initial)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final row = timers.where((t) => t.habitId == widget.habitId).firstOrNull;
    final state = row == null ? const TimerState() : AppDatabase.stateOf(row);
    // Keep compatibility with the minimum Flutter SDK (3.27).
    // ignore: deprecated_member_use
    _syncTicker(state.isRunning && TickerMode.of(context));

    final now = DateTime.now();
    final elapsed = state.elapsedSeconds(now);
    // The goal and what is already logged are for the day the timer belongs
    // to (the day it started, or today), so the ring starts from time that is
    // already counted.
    final day = row?.day ?? currentDayKey(now);
    final logged = completions
            .where((c) => c.habitId == habit.id && c.day == day)
            .firstOrNull
            ?.amount ??
        0;
    final target = timelineFor(habit, goals).targetOn(parseDayKey(day));
    final total = logged + elapsed;
    final color = Color(habit.colorValue);
    final actions = ref.read(habitActionsProvider);
    final reached = target > 0 && total >= target;
    final over = reached ? total - target : 0;
    final limit = habit.limitMode;
    final plan = SessionPlan(goalSeconds: target, sessionSeconds: habit.sessionSeconds);
    final session = plan.sessionAt(total);

    // Limit adherence and positive timed goals retain their distinct states.
    final split = plan.isSplit && !limit;
    final completedSessions = !split
        ? (reached ? 1 : 0)
        : reached ? plan.count : session - 1;
    final progress = split && !reached
        ? plan.sessionProgress(total)
        : target <= 0 ? 0.0 : (total / target).clamp(0.0, 1.0).toDouble();
    final goalText = limit
        ? reached
            ? over > 0 ? strings.overLimit(formatClock(over)) : strings.timerLimitReached
            : strings.timeRemaining(formatClock(target - total), formatClock(target))
        : reached
            ? over > 0 ? strings.overGoal(formatClock(over)) : strings.goalReached
            : split
                ? strings.sessionProgress(formatClock(plan.secondsIntoSession(total)), formatClock(plan.lengthOf(session)))
                : strings.goalTime(formatClock(target));
    final accent = emberReadableForeground(
      limit && over > 0 ? Theme.of(context).colorScheme.error
          : reached && !limit ? EmberColors.glow : color,
      [EmberColors.background, EmberColors.surface],
      minimum: 3,
    );
    final buttonColor = emberReadableForeground(
      color, [EmberColors.background], minimum: 3,
    );
    final onButton = emberReadableForeground(EmberColors.onEmber, [buttonColor]);
    final text = Theme.of(context).textTheme;

    Future<void> save() => _perform(() async {
      final navigator = Navigator.of(context);
      final messenger = ScaffoldMessenger.of(context);
      // Keep the existing confirmation for very long timers.
      if (elapsed > longSessionSeconds) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(strings.saveAVeryLongSession),
            content: Text(strings.longSessionMessage(formatClock(elapsed))),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(strings.cancel)),
              FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(strings.save)),
            ],
          ),
        );
        if (ok != true || !mounted) return;
      }
      final seconds = await actions.finishTimer(habit.id);
      if (!mounted) return;
      if (seconds > 0) unawaited(EmberHaptics.confirmation(this.context));
      messenger.showSnackBar(SnackBar(
        content: Text(seconds > 0 ? strings.timeSaved(habit.name, formatClock(seconds)) : strings.nothingToSaveYet),
      ));
      if (ModalRoute.of(this.context)?.isCurrent == true) navigator.pop();
    });

    Future<void> discard() => _perform(() async {
      final navigator = Navigator.of(context);
      await actions.discardTimer(habit.id);
      if (mounted && ModalRoute.of(this.context)?.isCurrent == true) navigator.pop();
    });

    return Scaffold(
      appBar: AppBar(
        title: _title(habit),
        actions: [
          IconButton(
            key: const Key('timer-focus-mode'),
            tooltip: _focus ? strings.exitTimerFocus : strings.timerFocusMode,
            isSelected: _focus,
            icon: const Icon(Icons.fullscreen_rounded),
            selectedIcon: const Icon(Icons.fullscreen_exit_rounded),
            onPressed: () {
              unawaited(EmberHaptics.selection(context));
              setState(() => _focus = !_focus);
            },
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EmberSpace.pagePadding,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: (constraints.maxHeight - EmberSpace.sm - EmberSpace.xxl).clamp(0.0, double.infinity).toDouble()),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    children: [
                      const SizedBox(height: EmberSpace.lg),
                      _TimerStatus(
                        running: state.isRunning,
                        started: row != null,
                        accent: accent,
                      ),
                      const SizedBox(height: EmberSpace.lg),
                      Center(
                        child: AnimatedContainer(
                          duration: EmberMotion.duration(context, EmberMotion.standard),
                          curve: EmberMotion.curve,
                          constraints: BoxConstraints(maxWidth: _focus ? 340 : 290),
                          child: FocusTimerDial(
                            elapsed: elapsed,
                            progress: progress,
                            color: accent,
                            running: state.isRunning,
                            completedSessions: completedSessions,
                            reached: reached,
                            limit: limit,
                            window: (habit.id, day, target, plan.sessionSeconds, limit),
                            session: split ? session : 1,
                          ),
                        ),
                      ),
                      const SizedBox(height: EmberSpace.md),
                      AnimatedSwitcher(
                        duration: EmberMotion.duration(context, EmberMotion.standard),
                        child: split && !reached
                            ? Text(
                                strings.sessionOf(session, plan.count),
                                key: const Key('timer-session'),
                                style: text.titleMedium,
                                textAlign: TextAlign.center,
                              )
                            : const SizedBox.shrink(),
                      ),
                      const SizedBox(height: EmberSpace.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (reached && !limit) ...[
                            Icon(Icons.check_circle_rounded, size: 20, color: accent),
                            const SizedBox(width: EmberSpace.xs),
                          ],
                          Flexible(
                            child: Text(
                              goalText,
                              key: const Key('timer-goal'),
                              textAlign: TextAlign.center,
                              style: text.titleMedium?.copyWith(
                                color: reached
                                    ? emberReadableForeground(accent, [EmberColors.background])
                                    : EmberColors.text,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (reached && !limit && row != null)
                        Padding(
                          padding: const EdgeInsets.only(top: EmberSpace.xs),
                          child: Text(strings.timerSaveToLog, textAlign: TextAlign.center, style: text.bodySmall),
                        ),
                      if (row != null && !state.isRunning)
                        Padding(
                          padding: const EdgeInsets.only(top: EmberSpace.sm),
                          child: Text(
                            strings.timerPausedHint,
                            key: const Key('timer-break-hint'),
                            textAlign: TextAlign.center,
                            style: text.bodySmall,
                          ),
                        ),
                      // The ring includes previously logged time. Keep that
                      // context in focus mode so its progress is never ambiguous.
                      if (logged > 0)
                        Padding(
                          padding: const EdgeInsets.only(top: EmberSpace.sm),
                          child: Text(
                            strings.timeLoggedAlready(formatClock(logged)),
                            key: const Key('timer-logged'),
                            textAlign: TextAlign.center,
                            style: text.bodySmall,
                          ),
                        ),
                      // Focus mode expands the clock and removes the session
                      // breakdown, not the goal or the save/discard controls.
                      AnimatedSize(
                        duration: EmberMotion.duration(context, EmberMotion.standard),
                        curve: EmberMotion.curve,
                        child: _focus
                            ? const SizedBox(width: double.infinity, height: 0)
                            : Column(
                                key: const Key('timer-secondary-details'),
                                children: [
                                  if (split) ...[
                                    const SizedBox(height: EmberSpace.lg),
                                    FocusSessions(plan: plan, total: total, color: color),
                                  ],
                                ],
                              ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: EmberSpace.xl),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        FilledButton.icon(
                          key: const Key('timer-toggle'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 56),
                            backgroundColor: buttonColor,
                            foregroundColor: onButton,
                          ),
                          onPressed: _working ? null : () => _perform(() async {
                            if (state.isRunning) {
                              await actions.pauseTimer(habit.id);
                            } else {
                              await actions.startTimer(habit.id);
                            }
                            if (mounted) unawaited(EmberHaptics.selection(this.context));
                          }),
                          icon: AnimatedSwitcher(
                            duration: EmberMotion.duration(context, EmberMotion.quick),
                            child: Icon(
                              state.isRunning ? Icons.pause_rounded : Icons.play_arrow_rounded,
                              key: ValueKey(state.isRunning),
                            ),
                          ),
                          label: Text(state.isRunning ? strings.pause : row == null ? strings.start : strings.resume),
                        ),
                        if (row != null) ...[
                          const SizedBox(height: EmberSpace.md),
                          FilledButton.tonalIcon(
                            key: const Key('timer-save'),
                            style: FilledButton.styleFrom(minimumSize: const Size(0, 52)),
                            onPressed: _working ? null : save,
                            icon: const Icon(Icons.check_rounded),
                            label: Text(strings.saveTime),
                          ),
                          TextButton(
                            key: const Key('timer-discard'),
                            onPressed: _working ? null : discard,
                            child: Text(strings.discard),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _TimerStatus extends StatelessWidget {
  const _TimerStatus({required this.running, required this.started, required this.accent});
  final bool running;
  final bool started;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final status = running ? strings.timerRunning : started ? strings.timerPaused : strings.timerReady;
    final colors = Theme.of(context).colorScheme;
    final foreground = running
        ? emberReadableForeground(accent, [colors.surfaceContainerHigh])
        : colors.onSurfaceVariant;
    return EmberSurface(
      raised: true,
      padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md, vertical: EmberSpace.sm),
      child: AnimatedSwitcher(
        duration: EmberMotion.duration(context, EmberMotion.quick),
        child: Row(
          key: ValueKey(status),
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              running ? Icons.play_circle_outline_rounded
                  : started ? Icons.pause_circle_outline_rounded : Icons.timer_outlined,
              size: 18,
              color: foreground,
            ),
            const SizedBox(width: EmberSpace.sm),
            Flexible(child: Text(status, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: foreground))),
          ],
        ),
      ),
    );
  }
}

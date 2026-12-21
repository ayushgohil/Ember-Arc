import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/habit_icons.dart';
import '../../core/streak.dart';
import '../../core/timer.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../health/health_sync.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../common/text_dialogs.dart';
import '../timer/timer_screen.dart';
import 'dashboard_preferences.dart';
import 'habit_log_feedback.dart';

/// A focused due-habit session independent of dashboard layout and filters.
Future<void> showQuickCheckIn(
  BuildContext context, DateTime day, List<HabitView> views,
) async {
  Future<Habit?>? dismissed;
  final habit = await showModalBottomSheet<Habit>(
    context: context,
    sheetAnimationStyle: EmberMotion.sheetStyle(context),
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (sheetContext) {
      dismissed = ModalRoute.of<Habit>(sheetContext)?.completed;
      return _QuickCheckInSheet(day: day, initialViews: views);
    },
  );
  if (habit == null) return;
  final finished = dismissed;
  if (finished != null) await finished;
  if (!context.mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
  await Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => TimerScreen(habitId: habit.id, initialHabit: habit),
  ));
}

typedef _CheckInUndo = ({int habitId, int before, int after, String name});

/// Keep the day fixed even if midnight passes or a reminder updates Home.
class _QuickCheckInSheet extends ConsumerStatefulWidget {
  const _QuickCheckInSheet({required this.day, required this.initialViews});
  final DateTime day;
  final List<HabitView> initialViews;

  @override
  ConsumerState<_QuickCheckInSheet> createState() => _QuickCheckInSheetState();
}

class _QuickCheckInSheetState extends ConsumerState<_QuickCheckInSheet> {
  late List<HabitView> _views = widget.initialViews;
  bool _showCompleted = false;
  bool _busy = false;
  String? _message;
  _CheckInUndo? _undo;

  bool get _isToday => dayKey(widget.day) == currentDayKey();

  /// Prepare from fresh stored data, not from a possibly stale card. One
  /// operation at a time prevents repeated taps from overwriting each other.
  Future<void> _run(Future<void> Function() operation) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await operation();
    } catch (_) {
      if (mounted) setState(() => _message = strings.saveFailed);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<List<HabitView>> _freshViews() => loadViewsOn(ref.read(databaseProvider), widget.day);

  HabitView? _eligible(List<HabitView> views, int id) => views.where(
    (v) => v.habit.id == id && v.isDueOn(widget.day) && v.habit.healthMetric == 0,
  ).firstOrNull;

  Future<bool> _timerActive(HabitView view) async {
    if (view.habit.taskType != HabitTaskType.timed.index) return false;
    final timer = await ref.read(databaseProvider).getTimer(view.habit.id);
    return timer?.day == dayKey(widget.day);
  }

  // Preserve all HabitView fields used to render the session while the
  // database's normal Home providers refresh full history and statistics.
  List<HabitView> _withAmount(List<HabitView> fresh, int id, int amount) => [
    for (final v in fresh)
      if (v.habit.id == id)
        HabitView(history: v.history, countToday: amount, schedule: v.schedule,
            target: v.target, atRisk: v.atRisk, isProtected: v.isProtected)
      else v,
  ];

  Future<void> _log(int id, int Function(HabitView) next, {int? expectedAmount}) => _run(() async {
    final fresh = await _freshViews();
    if (!mounted) return;
    final view = _eligible(fresh, id);
    if (view == null || (expectedAmount != null && view.countToday != expectedAmount) || await _timerActive(view)) {
      if (mounted) setState(() { _views = fresh; _message = strings.quickCheckUnavailable; });
      return;
    }
    if (!mounted) return;
    final amount = next(view);
    // The database and Android widget amounts share a signed 32-bit range.
    // Never allow a negative or wrapped custom increment to clear a log.
    if (amount == view.countToday) {
      setState(() { _views = fresh; _message = strings.quickCheckUnavailable; });
      return;
    }
    if (amount < 0 || amount > 0x7fffffff) {
      setState(() { _views = fresh; _message = strings.quickCheckInvalidAmount; });
      return;
    }
    final actions = ref.read(habitActionsProvider);
    await actions.setAmount(view, widget.day, amount);
    if (!mounted) return;
    final reward = playHabitLogFeedback(context, ref, view: view, savedAmount: amount,
        day: widget.day, before: fresh);
    setState(() {
      _views = _withAmount(fresh, id, amount);
      _undo = (habitId: id, before: view.countToday, after: amount, name: view.habit.name);
      _message = reward
          ? strings.dailyGoalsComplete
          : amount == 0
              ? (view.habit.taskType == HabitTaskType.timed.index
                  ? strings.timeCleared(view.habit.name) : strings.markedIncomplete(view.habit.name))
              : strings.habitLogged(view.habit.name);
    });
  });

  Future<void> _undoLatest() => _run(() async {
    final undo = _undo;
    if (undo == null) return;
    final fresh = await _freshViews();
    if (!mounted) return;
    final view = _eligible(fresh, undo.habitId);
    if (view == null || view.countToday != undo.after || await _timerActive(view)) {
      if (mounted) {
        setState(() {
          _views = fresh;
          _undo = null;
          _message = strings.quickCheckUndoChanged;
        });
      }
      return;
    }
    if (!mounted) return;
    await ref.read(habitActionsProvider).setAmount(view, widget.day, undo.before);
    if (!mounted) return;
    EmberHaptics.selection(context);
    setState(() {
      _views = _withAmount(fresh, undo.habitId, undo.before);
      _undo = null;
      _message = strings.quickCheckUndone(undo.name);
    });
  });

  Future<void> _refreshHealth() => _run(() async {
    if (!_isToday) return;
    final changed = await ref.read(healthSyncProvider).syncNow();
    if (!mounted) return;
    final fresh = await _freshViews();
    if (!mounted) return;
    setState(() {
      _views = fresh;
      _message = changed > 0 ? strings.updatedFromHealthConnect : strings.nothingNewInHealthConnect;
    });
  });

  Future<void> _customCount(HabitView view) async {
    final amount = await showAmountDialog(context, habitName: view.habit.name, unit: view.habit.unitLabel.trim());
    if (amount == null || !mounted) return;
    await _log(view.habit.id, (fresh) => amount > 0x7fffffff - fresh.countToday
        ? -1 : fresh.countToday + amount);
  }

  Future<void> _customTime(HabitView view) async {
    final minutes = await showLogTimeDialog(context, habitName: view.habit.name, canClear: view.countToday > 0);
    if (minutes == null || !mounted) return;
    await _log(view.habit.id, (fresh) {
      if (minutes == clearLoggedTime) return 0;
      if (minutes > (0x7fffffff - fresh.countToday) ~/ 60) return -1;
      return fresh.countToday + minutes * 60;
    }, expectedAmount: minutes == clearLoggedTime ? view.countToday : null);
  }

  @override
  Widget build(BuildContext context) {
    // Sync background changes while idle, without replacing the freshly saved
    // snapshot during an in-flight action or following Home to another date.
    ref.listen(habitViewsProvider, (_, next) {
      final views = next.valueOrNull;
      if (!mounted || _busy || views == null ||
          dayKey(ref.read(todayProvider)) != dayKey(widget.day)) {
        return;
      }
      setState(() => _views = views);
    });
    final pins = ref.watch(dashboardPreferencesProvider).pinnedIds;
    final timers = ref.watch(timersProvider).valueOrNull ?? const <ActiveTimer>[];
    final due = _views.where((v) => v.isDueOn(widget.day)).toList();
    final done = due.where((v) => v.isDone).length;
    // Limit goals are usage logs, not ordinary completion toggles. Keep them
    // available even when currently under their limit.
    final available = due.where((v) => !v.isDone || v.habit.limitMode || _showCompleted).toList();
    final ordered = [
      ...available.where((v) => pins.contains(v.habit.id)),
      ...available.where((v) => !pins.contains(v.habit.id)),
    ];
    final hidden = due.where((v) => v.isDone && !v.habit.limitMode).length;
    final text = Theme.of(context).textTheme;
    return PopScope(
      canPop: !_busy,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, EmberSpace.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(strings.quickCheckIn, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(DateFormat.yMMMd().format(widget.day),
                          style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
                    ],
                  )),
                  IconButton(
                    key: const Key('quick-check-close'),
                    tooltip: strings.done,
                    onPressed: _busy ? null : () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: EmberSpace.sm),
              if (due.isNotEmpty) ...[
                Semantics(
                  label: strings.dueHabitsCompleted,
                  value: strings.dueSummary(done, due.length),
                  child: ExcludeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(strings.dueSummary(done, due.length), style: text.titleSmall),
                        const SizedBox(height: EmberSpace.sm),
                        TweenAnimationBuilder<double>(
                          key: ValueKey(EmberMotion.reduced(context)),
                          tween: Tween(end: done / due.length),
                          duration: EmberMotion.duration(context, EmberMotion.progress),
                          curve: EmberMotion.curve,
                          builder: (_, progress, __) => LinearProgressIndicator(
                            key: const Key('quick-check-progress'),
                            value: progress,
                            minHeight: 7,
                            borderRadius: EmberRadius.controlBorder,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (hidden > 0)
                  SwitchListTile(
                    key: const Key('quick-check-show-completed'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.quickCheckShowCompleted),
                    value: _showCompleted,
                    onChanged: _busy ? null : (value) => setState(() => _showCompleted = value),
                  ),
              ],
              const SizedBox(height: EmberSpace.sm),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: ordered.isEmpty ? 1 : ordered.length,
                  itemBuilder: (context, index) {
                    if (ordered.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: EmberSpace.xxl),
                        child: Column(
                          children: [
                            Icon(due.isEmpty ? Icons.event_available_outlined : Icons.check_circle_outline_rounded,
                                size: 40, color: EmberColors.accentText),
                            const SizedBox(height: EmberSpace.sm),
                            Text(due.isEmpty ? strings.noHabitsDueOnThisDay : strings.allDueComplete,
                                textAlign: TextAlign.center, style: text.titleMedium),
                          ],
                        ),
                      );
                    }
                    final view = ordered[index];
                    final timerActive = timers.any((t) => t.habitId == view.habit.id && t.day == dayKey(widget.day));
                    return Padding(
                      key: ValueKey(view.habit.id),
                      padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                      child: _QuickHabitCard(
                        view: view, busy: _busy, isToday: _isToday, timerActive: timerActive,
                        onComplete: () => _log(view.habit.id,
                          (fresh) => view.isDone ? 0 : fresh.isDone ? fresh.countToday : fresh.target,
                          expectedAmount: view.isDone ? view.countToday : null),
                        onAdd: (amount) => _log(view.habit.id, (fresh) => fresh.countToday + amount),
                        onFinish: () => _log(view.habit.id, (fresh) => fresh.isDone ? fresh.countToday : fresh.target),
                        onCustom: () => view.habit.taskType == HabitTaskType.timed.index
                            ? _customTime(view) : _customCount(view),
                        onReset: () => _log(view.habit.id, (_) => 0, expectedAmount: view.countToday),
                        onRefresh: _refreshHealth,
                        onTimer: () => Navigator.pop(context, view.habit),
                      ),
                    );
                  },
                ),
              ),
              if (_message != null || _busy)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: EmberSpace.sm),
                    child: Row(
                      children: [
                        if (_busy) ...[
                          const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: EmberSpace.sm),
                        ],
                        Expanded(child: Text(_message ?? strings.savingHabit)),
                        if (_undo != null)
                          TextButton(
                            key: const Key('quick-check-undo'),
                            onPressed: _busy ? null : _undoLatest,
                            child: Text(strings.undo),
                          ),
                      ],
                    ),
                  ),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('quick-check-done'),
                  onPressed: _busy ? null : () => Navigator.pop(context),
                  child: Text(strings.done),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickHabitCard extends StatelessWidget {
  const _QuickHabitCard({
    required this.view, required this.busy, required this.isToday,
    required this.timerActive, required this.onComplete, required this.onAdd,
    required this.onFinish, required this.onCustom, required this.onReset,
    required this.onRefresh, required this.onTimer,
  });
  final HabitView view;
  final bool busy, isToday, timerActive;
  final VoidCallback onComplete, onFinish, onCustom, onReset, onRefresh, onTimer;
  final ValueChanged<int> onAdd;

  @override
  Widget build(BuildContext context) {
    final habit = view.habit;
    final timed = habit.taskType == HabitTaskType.timed.index;
    final unit = habit.unitLabel.trim();
    final simple = !timed && view.target <= 1 && habit.stepSize <= 1 && unit.isEmpty;
    final amountLabel = timed
        ? habit.limitMode
            ? strings.usedOf(formatClock(view.countToday), formatClock(view.target))
            : '${formatClock(view.countToday)} / ${formatClock(view.target)}'
        : simple
            ? (view.isDone ? strings.completed : strings.toDo)
            : '${view.countToday} / ${view.target}${unit.isEmpty ? '' : ' $unit'}';
    final color = Color(habit.colorValue);
    final foreground = emberReadableForeground(color, [EmberColors.surface], minimum: 3);
    final text = Theme.of(context).textTheme;

    Widget action(String key, String label, VoidCallback callback, {bool primary = false}) {
      return primary
          ? FilledButton.tonal(key: Key('quick-$key-${habit.id}'), onPressed: busy ? null : callback, child: Text(label))
          : OutlinedButton(key: Key('quick-$key-${habit.id}'), onPressed: busy ? null : callback, child: Text(label));
    }

    return EmberSurface(
      padding: const EdgeInsets.all(EmberSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: .12),
                child: Icon(habitIconFor(habit.iconKey), color: foreground),
              ),
              const SizedBox(width: EmberSpace.md),
              Expanded(child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(habit.name, style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(amountLabel, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
                ],
              )),
              if (view.isDone && !habit.limitMode)
                Icon(Icons.check_circle_rounded, color: foreground),
            ],
          ),
          if (!simple && !habit.limitMode) ...[
            const SizedBox(height: EmberSpace.sm),
            LinearProgressIndicator(value: view.progress, color: foreground,
                backgroundColor: EmberColors.track, minHeight: 5, borderRadius: EmberRadius.controlBorder),
          ],
          const SizedBox(height: EmberSpace.sm),
          Wrap(
            spacing: EmberSpace.sm,
            runSpacing: EmberSpace.xs,
            children: [
              if (habit.healthMetric != 0) ...[
                if (isToday)
                  action('refresh', strings.refreshHabitHealth, onRefresh, primary: true)
                else Text(strings.quickCheckHealthReadOnly, style: text.bodySmall),
              ] else if (timed && timerActive) ...[
                Text(strings.quickCheckTimerActive, style: text.bodySmall),
                action('timer', strings.timer, onTimer, primary: true),
              ] else if (simple)
                action('complete', view.isDone ? strings.undoCompletion : strings.markComplete,
                    onComplete, primary: true)
              else ...[
                if (timed) ...[
                  for (final minutes in [5, 15, 30])
                    action('add-$minutes', '+${strings.minutesValue(minutes)}', () => onAdd(minutes * 60), primary: minutes == 5),
                  action('custom', strings.quickCheckCustom, onCustom),
                  if (isToday) action('timer', strings.timer, onTimer),
                ] else ...[
                  action('add', '+${habit.stepSize}${unit.isEmpty ? '' : ' $unit'}',
                      () => onAdd(habit.stepSize), primary: true),
                  if (!view.isDone && view.target - view.countToday != habit.stepSize)
                    action('finish', strings.quickCheckFinishGoal, onFinish),
                  action('custom', strings.quickCheckCustom, onCustom),
                  if (view.countToday > 0) action('reset', strings.quickCheckReset, onReset),
                ],
              ],
            ],
          ),
        ],
      ),
    );
  }
}

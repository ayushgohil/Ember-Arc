import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../core/habit_icons.dart';
import '../../core/streak.dart';
import '../../core/timer.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_navigation.dart';
import '../common/ember_pressable.dart';

/// A full-width alternative to the ring. Both card styles use Home's existing
/// log/undo and details actions, rather than a second logging implementation.
class HabitRowCard extends StatelessWidget {
  const HabitRowCard({
    super.key,
    required this.view,
    required this.day,
    required this.statusLabel,
    required this.actionLabel,
    required this.detailed,
    required this.dense,
    required this.heroTag,
    required this.onTap,
    required this.onLongPress,
    this.showMenuButton = false,
  });

  final HabitView view;
  final DateTime day;
  final String statusLabel;
  final String actionLabel;
  final bool detailed;
  final bool dense;
  final HabitHeroTag heroTag;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final bool showMenuButton;

  String? get _amount {
    if (view.habit.limitMode || view.target <= 1) return null;
    if (view.habit.taskType == HabitTaskType.timed.index) {
      return '${formatClock(view.countToday)} / ${formatClock(view.target)}';
    }
    final unit = view.habit.unitLabel.trim();
    return '${view.countToday} / ${view.target}${unit.isEmpty ? '' : ' $unit'}';
  }

  @override
  Widget build(BuildContext context) {
    final habit = view.habit;
    final color = Color(habit.colorValue);
    final done = view.isDone && view.isDueOn(day);
    final risk = view.atRisk && !view.isDone;
    final surface = done
        ? Color.alphaBlend(color.withValues(alpha: .08), EmberColors.surface)
        : EmberColors.surface;
    final marker = emberReadableForeground(color, [surface], minimum: 3);
    final muted = emberReadableForeground(EmberColors.textMuted, [surface]);
    final text = Theme.of(context).textTheme;
    final amount = _amount;
    final status = detailed && amount != null && amount != statusLabel
        ? '$statusLabel · $amount'
        : statusLabel;
    final actionIcon = habit.healthMetric != 0
        ? Icons.refresh_rounded
        : habit.taskType == HabitTaskType.timed.index
            ? Icons.timer_outlined
            : done
                ? Icons.check_circle_rounded
                : view.target > 1
                    ? Icons.add_circle_outline_rounded
                    : Icons.radio_button_unchecked_rounded;
    final iconBackground = Color.alphaBlend(color.withValues(alpha: .13), surface);
    final card = Semantics(
      button: true,
      label: habit.name,
      value: [
        habit.limitMode || !view.isDueOn(day)
            ? strings.habitStreakOnly(view.streak.shortLabel)
            : strings.habitProgress((view.progress * 100).round(), view.streak.shortLabel),
        status,
        if (risk) strings.streakRiskLabel,
      ].join(' · '),
      hint: actionLabel,
      onTap: onTap,
      onLongPress: onLongPress,
      customSemanticsActions: {
        CustomSemanticsAction(label: strings.habitDetailsAction): onLongPress,
      },
      excludeSemantics: true,
      child: EmberPressable(
        onTap: onTap,
        onLongPress: onLongPress,
        excludeFromSemantics: true,
        child: AnimatedContainer(
          duration: EmberMotion.duration(context, EmberMotion.emphasis),
          curve: EmberMotion.curve,
          constraints: const BoxConstraints(minHeight: 48),
          padding: EdgeInsets.all(dense ? EmberSpace.sm : detailed ? EmberSpace.lg : EmberSpace.md),
          decoration: BoxDecoration(
            borderRadius: EmberRadius.cardBorder,
            color: surface,
            border: Border.all(color: done
                ? Color.alphaBlend(marker.withValues(alpha: .30), EmberColors.track)
                : EmberColors.roles.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: dense ? 17 : 21,
                    backgroundColor: iconBackground,
                    child: HabitSharedIcon(
                      tag: heroTag,
                      icon: habitIconFor(habit.iconKey),
                      color: emberReadableForeground(color, [iconBackground], minimum: 3),
                      size: dense ? 20 : 24,
                    ),
                  ),
                  const SizedBox(width: EmberSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(habit.name, style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700)),
                        Text(status, style: text.bodySmall?.copyWith(color: muted)),
                        Row(
                          children: [
                            Icon(risk ? Icons.warning_amber_rounded : Icons.local_fire_department_rounded,
                                size: 14, color: risk
                                    ? emberReadableForeground(const Color(0xFFFF5A5F), [surface], minimum: 3)
                                    : muted),
                            const SizedBox(width: 3),
                            Flexible(child: Text(view.streak.shortLabel, style: text.labelSmall?.copyWith(color: muted))),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: EmberSpace.sm),
                  Icon(actionIcon, color: done ? marker : muted),
                ],
              ),
              if (detailed && !habit.limitMode && view.isDueOn(day)) ...[
                SizedBox(height: dense ? EmberSpace.sm : EmberSpace.md),
                TweenAnimationBuilder<double>(
                  key: ValueKey(EmberMotion.reduced(context)),
                  tween: Tween(end: view.progress),
                  duration: EmberMotion.duration(context, EmberMotion.progress),
                  curve: EmberMotion.curve,
                  builder: (_, progress, __) => LinearProgressIndicator(
                    key: const Key('dashboard-habit-progress'),
                    value: progress,
                    color: marker,
                    backgroundColor: EmberColors.track,
                    minHeight: dense ? 5 : 8,
                    borderRadius: EmberRadius.controlBorder,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (!showMenuButton) return card;
    return Row(
      children: [
        Expanded(child: card),
        IconButton(
          key: const Key('habit-visible-menu'),
          tooltip: strings.habitDetailsFor(habit.name),
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.more_vert_rounded),
          onPressed: onLongPress,
        ),
      ],
    );
  }
}

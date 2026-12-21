import 'package:material_ui/material_ui.dart';

import '../../core/timer.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';

/// Compact visualization of the existing session plan. Pausing is a manual
/// break; no new countdown or automatic start/stop behavior is introduced.
class FocusSessions extends StatelessWidget {
  const FocusSessions({
    super.key,
    required this.plan,
    required this.total,
    required this.color,
  });

  final SessionPlan plan;
  final int total;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final count = plan.count;
    final completed = total >= plan.goalSeconds
        ? count
        : plan.sessionAt(total) - 1;
    final accent = emberReadableForeground(color, [EmberColors.surface], minimum: 3);
    final text = Theme.of(context).textTheme;
    final summary = strings.timerSessionsCompleted(completed, count);
    // Old imports may contain unnormalized session lengths. Never allocate
    // an unbounded row of segments; keep the exact textual count instead.
    final segmented = count <= maxTimerSessions;

    return EmberSurface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.focusSessions, style: text.titleMedium),
          const SizedBox(height: EmberSpace.xs),
          Text(summary, key: const Key('timer-sessions-completed'), style: text.bodySmall),
          const SizedBox(height: EmberSpace.md),
          Semantics(
            label: summary,
            child: ExcludeSemantics(
              child: Row(
                children: [
                  for (var index = 0; index < (segmented ? count : 1); index++) ...[
                    if (index > 0) const SizedBox(width: EmberSpace.xs),
                    Expanded(
                      child: _SessionSegment(
                        key: ValueKey('timer-session-segment-$index'),
                        fraction: !segmented
                            ? (total / plan.goalSeconds).clamp(0.0, 1.0).toDouble()
                            : index < completed
                                ? 1
                                : index == completed
                                    ? plan.sessionProgress(total)
                                    : 0,
                        color: accent,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SessionSegment extends StatelessWidget {
  const _SessionSegment({super.key, required this.fraction, required this.color});
  final double fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    Widget bar(double value) => FractionallySizedBox(
      alignment: Alignment.centerLeft,
      widthFactor: value,
      heightFactor: 1,
      child: ColoredBox(color: color),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        height: 8,
        child: ColoredBox(
          color: EmberColors.track,
          child: EmberMotion.reduced(context)
              ? bar(fraction)
              : TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: fraction),
                  duration: EmberMotion.progress,
                  curve: EmberMotion.curve,
                  builder: (_, value, __) => bar(value),
                ),
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

import '../../theme/ember_theme.dart';
import '../../l10n/strings.dart';
import '../common/ember_motion.dart';
import '../common/ember_pressable.dart';
import 'ring_painter.dart';

/// One habit on the home grid: a progress ring around its icon, the name
/// beneath, and the current streak.
class HabitTile extends StatelessWidget {
  const HabitTile({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    required this.progress,
    required this.streakLabel,
    required this.streakActive,
    this.atRisk = false,
    required this.onTap,
    required this.onLongPress,
  });

  final String name;
  final IconData icon;
  final Color color;
  final double progress;
  final String streakLabel;
  final bool streakActive;

  /// Skipping today would end the streak: the flame turns into a warning.
  final bool atRisk;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  bool get _done => progress >= 1;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      label: name,
      value: strings.habitProgress((progress * 100).round(), streakLabel),
      hint: strings.habitRingHint,
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: EmberPressable(
        excludeFromSemantics: true,
        onTap: onTap,
        onLongPress: onLongPress,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AspectRatio(
              aspectRatio: 1,
              child: TweenAnimationBuilder<double>(
                // Start at the real saved value, then animate only changes.
                tween: Tween<double>(end: progress),
                duration: EmberMotion.duration(context, EmberMotion.progress),
                curve: EmberMotion.curve,
                builder: (context, value, child) => CustomPaint(
                  painter: RingPainter(
                    progress: value,
                    color: color,
                    trackColor: EmberColors.track,
                  ),
                  child: child,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(11),
                  child: AnimatedContainer(
                    duration: EmberMotion.duration(context, EmberMotion.emphasis),
                    curve: EmberMotion.curve,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _done ? color : EmberColors.surface,
                    ),
                    child: Center(
                      child: Icon(
                        _done ? Icons.check_rounded : icon,
                        size: 30,
                        color: _done ? EmberColors.background : color,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  atRisk ? Icons.warning_amber_rounded : Icons.local_fire_department_rounded,
                  key: atRisk ? const Key('streak-at-risk') : null,
                  size: 14,
                  color: atRisk ? const Color(0xFFFF5A5F) : (streakActive ? EmberColors.glow : EmberColors.textMuted),
                ),
                const SizedBox(width: 2),
                Flexible(
                  child: Text(
                    streakLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: streakActive ? EmberColors.glow : EmberColors.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

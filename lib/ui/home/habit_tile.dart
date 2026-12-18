import 'package:material_ui/material_ui.dart';

import '../../theme/ember_theme.dart';
import '../../l10n/strings.dart';
import '../common/ember_motion.dart';
import '../common/ember_pressable.dart';
import 'habit_completion_painter.dart';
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
    this.celebrateCompletion = true,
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

  /// Limit-based goals show their state without a positive-goal celebration.
  final bool celebrateCompletion;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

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
            _HabitRing(
              progress: progress,
              color: color,
              icon: icon,
              celebrateCompletion: celebrateCompletion,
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

/// The saved progress and the short-lived completion effect have independent
/// timelines. Rebuilding, navigating or opening a finished ring never starts
/// the effect; only an update crossing the goal does.
class _HabitRing extends StatefulWidget {
  const _HabitRing({
    required this.progress,
    required this.color,
    required this.icon,
    required this.celebrateCompletion,
  });

  final double progress;
  final Color color;
  final IconData icon;
  final bool celebrateCompletion;

  bool get done => progress >= 1;

  @override
  State<_HabitRing> createState() => _HabitRingState();
}

class _HabitRingState extends State<_HabitRing> with SingleTickerProviderStateMixin {
  late final AnimationController _completion = AnimationController(
    vsync: this,
    duration: EmberMotion.habitCompletion,
    value: 1,
  );
  bool _reduced = false;
  bool _tickerEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = EmberMotion.reduced(context);
    // valuesOf is newer than the app’s minimum Flutter SDK (3.27).
    // Keep using the compatible API until that minimum is raised.
    // ignore: deprecated_member_use
    _tickerEnabled = TickerMode.of(context);
    // A motion preference change or a hidden route must not leave a partial
    // mark or queue a burst to be replayed when the route becomes visible.
    if ((_reduced || !_tickerEnabled) && _completion.value != 1) {
      _completion.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant _HabitRing oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.done) {
      // Undo cancels the halo and freezes the check while it fades out.
      // A subsequent real completion can start the effect again from zero.
      if (_completion.isAnimating) _completion.stop();
      return;
    }
    if (!oldWidget.done) {
      if (widget.celebrateCompletion && !_reduced && _tickerEnabled) {
        _completion.forward(from: 0);
      } else {
        _completion.value = 1;
      }
    } else if (!widget.celebrateCompletion && _completion.value != 1) {
      _completion.value = 1;
    }
  }

  @override
  void dispose() {
    _completion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final done = widget.done;
    final color = widget.color;
    final checkColor = color.computeLuminance() > .179 ? Colors.black : Colors.white;
    final opacityDuration = EmberMotion.duration(context, EmberMotion.quick);
    return AspectRatio(
      aspectRatio: 1,
      child: RepaintBoundary(
        child: TweenAnimationBuilder<double>(
          // Recreate the decorative subtree when motion changes so an
          // in-flight fade or progress tween settles immediately as well.
          key: ValueKey(_reduced),
          // Start at the real saved value; implicit animations retarget from
          // the displayed value if progress changes again mid-flight.
          tween: Tween<double>(end: widget.progress),
          duration: EmberMotion.duration(context, EmberMotion.progress),
          curve: EmberMotion.curve,
          builder: (context, value, child) => CustomPaint(
            painter: RingPainter(
              progress: value,
              color: color,
              trackColor: EmberColors.track,
            ),
            foregroundPainter: HabitCompletionHaloPainter(
              animation: _completion,
              color: color,
              active: done && widget.celebrateCompletion,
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
                color: done ? color : EmberColors.surface,
              ),
              child: Center(
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    AnimatedOpacity(
                      key: const Key('habit-symbol-opacity'),
                      opacity: done ? 0 : 1,
                      duration: opacityDuration,
                      curve: EmberMotion.curve,
                      child: Icon(widget.icon, size: 30, color: color),
                    ),
                    AnimatedOpacity(
                      key: const Key('habit-completion-check-opacity'),
                      opacity: done ? 1 : 0,
                      duration: opacityDuration,
                      curve: EmberMotion.curve,
                      child: SizedBox.square(
                        dimension: 30,
                        child: CustomPaint(
                          painter: HabitCheckPainter(
                            animation: _completion,
                            color: checkColor,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

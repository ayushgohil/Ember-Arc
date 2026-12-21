import 'dart:math' as math;
import 'dart:ui' as ui show FontFeature;

import 'package:material_ui/material_ui.dart';

import '../../core/timer.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';

/// Presentation only: elapsed seconds and progress come from the persisted
/// wall-clock timer. The animation never drives timing or goal calculations.
class FocusTimerDial extends StatefulWidget {
  const FocusTimerDial({
    super.key,
    required this.elapsed,
    required this.progress,
    required this.color,
    required this.running,
    required this.completedSessions,
    required this.reached,
    required this.limit,
    required this.window,
    required this.session,
  });

  final int elapsed;
  final double progress;
  final Color color;
  final bool running;
  final int completedSessions;
  final bool reached;
  final bool limit;
  final Object window;
  final int session;

  @override
  State<FocusTimerDial> createState() => _FocusTimerDialState();
}

class _FocusTimerDialState extends State<FocusTimerDial>
    with SingleTickerProviderStateMixin {
  late final AnimationController _reward = AnimationController(
    vsync: this,
    duration: EmberMotion.habitCompletion,
    value: 1,
  );

  bool _tickerEnabled = true;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // valuesOf is newer than the declared minimum Flutter SDK (3.27).
    // ignore: deprecated_member_use
    _tickerEnabled = TickerMode.of(context);
    if ((EmberMotion.reduced(context) || !_tickerEnabled) && _reward.value != 1) {
      _reward.value = 1;
    }
  }

  @override
  void didUpdateWidget(FocusTimerDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Only acknowledge a boundary crossed in a live, visible running session.
    // Reopening an already-complete timer, restoring history or jumping ahead
    // after backgrounding must not replay a reward.
    final delta = widget.elapsed - oldWidget.elapsed;
    final boundary = (!oldWidget.reached && widget.reached) ||
        widget.completedSessions > oldWidget.completedSessions;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (!widget.limit &&
        oldWidget.window == widget.window &&
        oldWidget.running &&
        widget.running &&
        delta > 0 && delta <= 2 &&
        boundary &&
        (lifecycle == null || lifecycle == AppLifecycleState.resumed) &&
        (ModalRoute.of(context)?.isCurrent ?? true) &&
        _tickerEnabled) {
      if (!EmberMotion.reduced(context)) _reward.forward(from: 0);
      EmberHaptics.confirmation(context);
    }
  }

  @override
  void dispose() {
    _reward.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final reduced = EmberMotion.reduced(context);
    final accent = emberReadableForeground(widget.color, [EmberColors.background], minimum: 3);
    final progress = widget.progress.clamp(0.0, 1.0).toDouble();

    Widget artwork(double fraction) => RepaintBoundary(
      child: CustomPaint(
        painter: _FocusRing(
          progress: fraction,
          track: EmberColors.track,
          accent: accent,
          surface: EmberColors.background,
          reward: _reward,
        ),
        child: const SizedBox.expand(),
      ),
    );

    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        alignment: Alignment.center,
        fit: StackFit.expand,
        children: [
          ExcludeSemantics(
            child: reduced
                ? artwork(progress)
                : TweenAnimationBuilder<double>(
                    // A new focus session starts a fresh arc, rather than
                    // sweeping backwards through the previous session.
                    key: ValueKey((widget.window, widget.session)),
                    tween: Tween(begin: 0, end: progress),
                    duration: EmberMotion.progress,
                    curve: EmberMotion.curve,
                    builder: (_, fraction, __) => artwork(fraction),
                  ),
          ),
          Padding(
            padding: const EdgeInsets.all(36),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    formatClock(widget.elapsed),
                    key: const Key('timer-clock'),
                    style: text.displayLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontFeatures: const [ui.FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                const SizedBox(height: EmberSpace.xs),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(strings.timerElapsed, style: text.bodyMedium?.copyWith(color: EmberColors.textMuted)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FocusRing extends CustomPainter {
  _FocusRing({
    required this.progress,
    required this.track,
    required this.accent,
    required this.surface,
    required this.reward,
  }) : super(repaint: reward);

  final double progress;
  final Color track;
  final Color accent;
  final Color surface;
  final Animation<double> reward;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final diameter = math.min(size.width, size.height);
    final stroke = (diameter * .046).clamp(6.0, 13.0).toDouble();
    final radius = diameter / 2 - stroke - 6;
    if (radius <= stroke) return;
    final bounds = Rect.fromCircle(center: center, radius: radius);

    // A quiet inner halo and full track keep the arc readable at zero.
    canvas.drawCircle(
      center,
      radius - stroke * .95,
      Paint()
        ..shader = RadialGradient(
          colors: [surface, Color.alphaBlend(accent.withValues(alpha: .07), surface)],
          stops: const [.55, 1],
        ).createShader(bounds),
    );
    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    if (progress > 0) {
      final arc = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round
        ..shader = SweepGradient(
          transform: const GradientRotation(-math.pi / 2),
          colors: [Color.lerp(accent, surface, .24)!, accent, accent],
          stops: const [0, .45, 1],
        ).createShader(bounds);
      if (progress >= 1) {
        canvas.drawCircle(center, radius, arc);
      } else {
        canvas.drawArc(bounds, -math.pi / 2, 2 * math.pi * progress, false, arc);
      }
    }

    // A single expanding, fading pulse on an actual session/goal crossing.
    // No perpetual glow animation, and no extra ticking of the timer.
    final p = reward.value;
    if (p < 1) {
      canvas.drawCircle(
        center,
        radius + stroke / 2 + 3 + p * 8,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = accent.withValues(alpha: (1 - p) * .7),
      );
    }
  }

  @override
  bool shouldRepaint(_FocusRing old) =>
      old.progress != progress ||
      old.track != track ||
      old.accent != accent ||
      old.surface != surface ||
      old.reward != reward;
}

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../common/ember_motion.dart';

/// The check draws itself during the one-shot completion timeline, then stays
/// fully drawn. Repaint directly from the ticker, without rebuilding the tile.
class HabitCheckPainter extends CustomPainter {
  HabitCheckPainter({required this.animation, required this.color})
      : super(repaint: animation);

  final Animation<double> animation;
  final Color color;

  double get drawProgress => const Interval(
        .20, .74, curve: EmberMotion.curve,
      ).transform(animation.value);

  @override
  void paint(Canvas canvas, Size size) {
    final progress = drawProgress;
    if (progress <= 0) return;
    final path = Path()
      ..moveTo(size.width * .20, size.height * .51)
      ..lineTo(size.width * .42, size.height * .72)
      ..lineTo(size.width * .82, size.height * .29);
    final metric = path.computeMetrics().first;
    canvas.drawPath(
      metric.extractPath(0, metric.length * progress),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.shortestSide * .115
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(HabitCheckPainter oldDelegate) =>
      oldDelegate.animation != animation || oldDelegate.color != color;
}

/// A single expanding, fading highlight, fully contained in the habit ring.
/// Two translucent strokes suggest a glow without blur filters or particles.
class HabitCompletionHaloPainter extends CustomPainter {
  HabitCompletionHaloPainter({
    required this.animation,
    required this.color,
    required this.active,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Color color;
  final bool active;

  static const _start = .36;

  double get travel => EmberMotion.curve.transform(
        ((animation.value - _start) / (1 - _start)).clamp(0.0, 1.0),
      );

  double get strength {
    if (!active || animation.value <= _start || animation.value >= 1) return 0;
    final t = (animation.value - _start) / (1 - _start);
    return math.sin(math.pi * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fade = strength;
    if (fade <= 0) return;
    final radius = size.shortestSide / 2 - (12 - 7 * travel);
    if (radius <= 0) return;
    final center = size.center(Offset.zero);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = color.withValues(alpha: .16 * fade),
    );
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = color.withValues(alpha: .70 * fade),
    );
  }

  @override
  bool shouldRepaint(HabitCompletionHaloPainter oldDelegate) =>
      oldDelegate.animation != animation ||
      oldDelegate.color != color ||
      oldDelegate.active != active;
}

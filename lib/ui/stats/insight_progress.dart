import 'package:material_ui/material_ui.dart';

import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';

/// A determinate, animated progress track. Partial credit is visually separate
/// from completed progress: it must never inflate the displayed score.
class InsightProgress extends StatelessWidget {
  const InsightProgress({
    super.key,
    required this.value,
    this.partial = 0,
    this.color,
    this.height = 8,
    this.semanticLabel,
  });

  final double value;
  final double partial;
  final Color? color;
  final double height;
  final String? semanticLabel;

  static Color partialColor(Color accent) =>
      Color.lerp(EmberColors.track, accent, .48)!;

  @override
  Widget build(BuildContext context) {
    final complete = value.clamp(0.0, 1.0).toDouble();
    final covered = (complete + partial).clamp(complete, 1.0).toDouble();
    final accent = emberReadableForeground(
      color ?? EmberColors.accentText, [EmberColors.surface], minimum: 3,
    );
    final reduced = EmberMotion.reduced(context);

    Widget segment(double amount, Color fill) {
      Widget bar(double fraction) => Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: fraction,
          heightFactor: 1,
          child: ColoredBox(color: fill),
        ),
      );
      return reduced ? bar(amount) : TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: amount),
        duration: EmberMotion.progress,
        curve: EmberMotion.curve,
        builder: (_, fraction, __) => bar(fraction),
      );
    }

    final track = ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: SizedBox(
        height: height,
        child: ColoredBox(
          color: EmberColors.track,
          child: Stack(
            fit: StackFit.expand,
            children: [
              segment(covered, partialColor(accent)),
              segment(complete, accent),
            ],
          ),
        ),
      ),
    );
    return semanticLabel == null ? ExcludeSemantics(child: track) : Semantics(
      label: semanticLabel,
      value: '${(complete * 100).round()}%',
      child: track,
    );
  }
}

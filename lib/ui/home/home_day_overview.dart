import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';

/// The selected day's whole-day progress, independent of dashboard filters.
/// Keep a fresh key for each day so historical progress never animates from
/// the previous day's value.
class HomeDayOverview extends StatelessWidget {
  const HomeDayOverview({
    super.key,
    required this.done,
    required this.total,
  }) : assert(done >= 0 && total >= done);

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final reduced = EmberMotion.reduced(context);
    final hasGoals = total > 0;
    final progress = hasGoals ? done / total : 0.0;
    final percent = '${(progress * 100).round()}%';
    final accent = EmberColors.ember;
    final surface = EmberColors.surface;
    return Container(
      key: const Key('home-day-overview'),
      padding: const EdgeInsets.fromLTRB(EmberSpace.md, EmberSpace.md, EmberSpace.md, EmberSpace.md),
      decoration: BoxDecoration(
        borderRadius: EmberRadius.cardBorder,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: .08), surface),
            surface,
          ],
        ),
        border: Border.all(
          color: Color.alphaBlend(accent.withValues(alpha: .20), EmberColors.track),
        ),
      ),
      child: hasGoals
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                    final summary = Text(
                      strings.dueSummary(done, total),
                      style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
                    );
                    final percentage = ExcludeSemantics(
                      child: Text(
                        percent,
                        style: textTheme.headlineSmall?.copyWith(
                          color: EmberColors.glow,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    );
                    if (constraints.maxWidth < 180 * scale) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [percentage, summary],
                      );
                    }
                    return Row(
                      children: [
                        Expanded(child: summary),
                        const SizedBox(width: EmberSpace.md),
                        percentage,
                      ],
                    );
                  },
                ),
                const SizedBox(height: EmberSpace.sm),
                TweenAnimationBuilder<double>(
                  key: ValueKey(reduced),
                  tween: Tween<double>(end: progress),
                  duration: EmberMotion.duration(context, EmberMotion.progress),
                  curve: EmberMotion.curve,
                  builder: (_, value, __) => LinearProgressIndicator(
                    key: const Key('day-progress'),
                    value: value,
                    minHeight: 9,
                    borderRadius: BorderRadius.circular(6),
                    color: accent,
                    backgroundColor: EmberColors.track,
                    semanticsLabel: strings.dueHabitsCompleted,
                    // Announce the actual saved count, not in-flight frames.
                    semanticsValue: percent,
                  ),
                ),
              ],
            )
          : Row(
              children: [
                Icon(Icons.event_available_outlined, color: EmberColors.glow),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    strings.noHabitsDueOnThisDay,
                    style: textTheme.bodyMedium?.copyWith(color: EmberColors.textMuted),
                  ),
                ),
              ],
            ),
    );
  }
}

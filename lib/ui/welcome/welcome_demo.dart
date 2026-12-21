import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../home/ring_painter.dart';

/// A practice check-in, deliberately kept outside providers and persistence.
/// The parent remembers the toggle only while this welcome screen is open.
class WelcomeDemo extends StatelessWidget {
  const WelcomeDemo({super.key, required this.done, required this.onTap});

  final bool done;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final reduced = EmberMotion.reduced(context);
    final action = done ? strings.welcomeDemoUndo : strings.welcomeDemoTap;
    return EmberSurface(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Semantics(
        key: const Key('welcome-demo'),
        button: true,
        toggled: done,
        label: strings.read,
        value: action,
        onTap: onTap,
        excludeSemantics: true,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(EmberSpace.lg),
            child: Column(
              children: [
                TweenAnimationBuilder<double>(
                  key: ValueKey(reduced),
                  tween: Tween<double>(end: done ? 1 : 0),
                  duration: EmberMotion.duration(context, EmberMotion.progress),
                  curve: EmberMotion.curve,
                  builder: (_, progress, __) => SizedBox.square(
                    dimension: 112,
                    child: CustomPaint(
                      key: const Key('welcome-demo-ring'),
                      painter: RingPainter(
                        progress: progress,
                        color: colors.primary,
                        trackColor: colors.outlineVariant,
                        strokeWidth: 8,
                      ),
                      child: Center(
                        child: Icon(
                          done ? Icons.check_rounded : Icons.menu_book_rounded,
                          color: colors.primary,
                          size: 38,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: EmberSpace.md),
                Text(strings.read, style: theme.textTheme.titleLarge, textAlign: TextAlign.center),
                const SizedBox(height: EmberSpace.xs),
                Text(action,
                  key: const Key('welcome-demo-status'),
                  style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

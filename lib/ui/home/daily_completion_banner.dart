import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';

/// A persistent completed-day summary with a separate, short-lived reward.
/// The parent keys this by the viewed day. The request is an edge, not a
/// saved completion flag: mounting an already completed day stays quiet.
class DailyCompletionBanner extends StatefulWidget {
  const DailyCompletionBanner({
    super.key,
    required this.visible,
    required this.requested,
  });

  final bool visible;
  final bool requested;

  @override
  State<DailyCompletionBanner> createState() => _DailyCompletionBannerState();
}

class _DailyCompletionBannerState extends State<DailyCompletionBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _effect;
  bool _reduced = false;
  bool _tickerEnabled = true;
  bool _announce = false;

  @override
  void initState() {
    super.initState();
    _effect = AnimationController(
      vsync: this,
      duration: EmberMotion.dailyCompletion,
      value: 1,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduced = EmberMotion.reduced(context);
    // Keep compatibility with the minimum Flutter SDK (3.27).
    // ignore: deprecated_member_use
    _tickerEnabled = TickerMode.of(context);
    if ((_reduced || !_tickerEnabled) && _effect.value != 1) {
      _effect.value = 1;
    }
  }

  @override
  void didUpdateWidget(covariant DailyCompletionBanner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.visible && !widget.visible) ||
        (oldWidget.requested && !widget.requested)) {
      // Undo (or a newly due goal) returns the banner to its resting state.
      _announce = false;
      _effect.value = 1;
    } else if (!oldWidget.requested && widget.requested) {
      _announce = true;
      // The successful save and its Drift stream can arrive in either order.
      // Start the bounded timeline now rather than queue a future replay.
      if (!_reduced && _tickerEnabled) _effect.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _effect.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final gold = dark ? const Color(0xFFFFD38A) : const Color(0xFF92500C);
    final surface = EmberColors.surface;
    final theme = Theme.of(context).textTheme;

    final content = widget.visible
      ? Padding(
          padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, EmberSpace.md),
          child: Semantics(
            container: true,
            liveRegion: _announce,
            child: Container(
              key: const Key('daily-completion-banner'),
              padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
              decoration: BoxDecoration(
                borderRadius: EmberRadius.cardBorder,
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color.alphaBlend(gold.withValues(alpha: dark ? .16 : .09), surface),
                    surface,
                  ],
                ),
                border: Border.all(
                  color: Color.alphaBlend(gold.withValues(alpha: .48), EmberColors.track),
                ),
              ),
              child: Row(
                children: [
                  ExcludeSemantics(
                    child: SizedBox.square(
                      dimension: 70,
                      child: RepaintBoundary(
                        child: CustomPaint(
                          foregroundPainter: DailySparkPainter(
                            animation: _effect,
                            color: gold,
                          ),
                          child: Center(
                            child: AnimatedBuilder(
                              animation: _effect,
                              child: Image.asset(
                                'assets/branding/ember_arc_basic_dark.png',
                                width: 46,
                                height: 46,
                                excludeFromSemantics: true,
                              ),
                              builder: (context, child) => Transform.scale(
                                scale: 1 + .10 * math.sin(math.pi * _effect.value),
                                child: child,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          strings.allSparksLit,
                          style: theme.titleMedium?.copyWith(
                            color: gold,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          strings.allDueComplete,
                          style: theme.bodyMedium?.copyWith(color: EmberColors.text),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        )
      : const SizedBox.shrink();

    // A zero-duration RenderAnimatedSize can notify during layout when its
    // child changes size. Bypass that render object entirely when motion is
    // disabled or the route is hidden; the card settles immediately.
    if (_reduced || !_tickerEnabled) return content;
    return AnimatedSize(
      duration: EmberMotion.emphasis,
      curve: EmberMotion.curve,
      alignment: Alignment.topCenter,
      child: content,
    );
  }
}

/// A small orbital burst around the brand mark, entirely within its bounds.
/// No particle objects, blur filters, timers, or overlay are needed.
class DailySparkPainter extends CustomPainter {
  DailySparkPainter({required this.animation, required this.color})
      : super(repaint: animation);

  final Animation<double> animation;
  final Color color;

  double get strength {
    final t = animation.value;
    return t <= 0 || t >= 1 ? 0 : math.sin(math.pi * t);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final fade = strength;
    if (fade <= 0) return;
    final center = size.center(Offset.zero);
    final travel = EmberMotion.curve.transform(animation.value);
    final scale = size.shortestSide / 70;
    canvas.drawCircle(
      center,
      (24 + 8 * travel) * scale,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4 * scale
        ..color = color.withValues(alpha: .40 * fade),
    );
    final paint = Paint()..color = color.withValues(alpha: .9 * fade);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4 - math.pi / 2 + .18;
      final radius = (24 + (i.isEven ? 9 : 6) * travel) * scale;
      final point = center + Offset(math.cos(angle), math.sin(angle)) * radius;
      canvas.drawCircle(point, (i.isEven ? 1.8 : 1.2) * scale, paint);
    }
  }

  @override
  bool shouldRepaint(DailySparkPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.animation != animation;
}

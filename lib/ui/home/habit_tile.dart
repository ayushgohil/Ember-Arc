import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../../theme/ember_theme.dart';
import '../../theme/ember_design.dart';
import '../../l10n/strings.dart';
import '../common/ember_motion.dart';
import '../common/ember_navigation.dart';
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
    this.dense = false,
    this.atRisk = false,
    this.statusLabel,
    this.actionLabel,
    this.heroTag,
    this.celebrateCompletion = true,
    this.showMenuButton = false,
    this.announceProgress = true,
    required this.onTap,
    required this.onLongPress,
  });

  final bool dense;
  final String name;
  final IconData icon;
  final Color color;
  final double progress;
  final String streakLabel;
  final bool streakActive;

  /// Skipping today would end the streak: the flame turns into a warning.
  final bool atRisk;

  /// A concise saved-state label, such as a count, off day or protection.
  final String? statusLabel;
  final String? actionLabel;

  final HabitHeroTag? heroTag;

  /// Limit-based goals show their state without a positive-goal celebration.
  final bool celebrateCompletion;
  final bool showMenuButton;
  final bool announceProgress;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final done = progress >= 1;
    final surface = done
        ? Color.alphaBlend(color.withValues(alpha: .08), EmberColors.surface)
        : EmberColors.surface;
    final ringColor = emberReadableForeground(color, [surface], minimum: 3);
    final semanticProgress = announceProgress
        ? strings.habitProgress((progress * 100).round(), streakLabel)
        : strings.habitStreakOnly(streakLabel);
    final expandedText = MediaQuery.textScalerOf(context).scale(14) >= 21;
    final muted = emberReadableForeground(EmberColors.textMuted, [surface]);
    final streakColor = emberReadableForeground(EmberColors.glow, [surface]);
    final riskColor = emberReadableForeground(const Color(0xFFFF5A5F), [surface], minimum: 3);

    final card = Semantics(
      button: true,
      label: name,
      value: [
        semanticProgress,
        if (statusLabel != null) statusLabel!,
        if (atRisk) strings.streakRiskLabel,
      ].join(' · '),
      hint: actionLabel ?? strings.habitRingHint,
      customSemanticsActions: {
        CustomSemanticsAction(label: strings.habitDetailsAction): onLongPress,
      },
      onTap: onTap,
      onLongPress: onLongPress,
      excludeSemantics: true,
      child: EmberPressable(
        excludeFromSemantics: true,
        onTap: onTap,
        onLongPress: onLongPress,
        child: AnimatedContainer(
          duration: EmberMotion.duration(context, EmberMotion.emphasis),
          curve: EmberMotion.curve,
          padding: EdgeInsets.all(dense ? EmberSpace.xs : EmberSpace.sm),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: EmberRadius.cardBorder,
            border: Border.all(
              color: done
                  ? Color.alphaBlend(ringColor.withValues(alpha: .30), EmberColors.track)
                  : EmberColors.roles.divider,
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: dense ? 72 : 86),
                child: _HabitRing(
                  progress: progress,
                  color: ringColor,
                  icon: icon,
                  heroTag: heroTag,
                  celebrateCompletion: celebrateCompletion,
                ),
              ),
              const SizedBox(height: EmberSpace.sm),
              Text(
                name,
                maxLines: expandedText ? null : 2,
                overflow: expandedText ? TextOverflow.visible : TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
              ),
              if (statusLabel != null) ...[
                const SizedBox(height: EmberSpace.xs),
                Text(
                  statusLabel!,
                  maxLines: expandedText ? null : 2,
                  overflow: expandedText ? TextOverflow.visible : TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: textTheme.labelSmall?.copyWith(color: muted),
                ),
              ],
              const SizedBox(height: EmberSpace.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    atRisk ? Icons.warning_amber_rounded : Icons.local_fire_department_rounded,
                    key: atRisk ? const Key('streak-at-risk') : null,
                    size: 14,
                    color: atRisk ? riskColor : (streakActive ? streakColor : muted),
                  ),
                  const SizedBox(width: 3),
                  Flexible(
                    child: Text(
                      streakLabel,
                      maxLines: expandedText ? null : 1,
                      overflow: expandedText ? TextOverflow.visible : TextOverflow.ellipsis,
                      style: textTheme.labelSmall?.copyWith(
                        color: streakActive ? streakColor : muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    // A separate semantic and pointer target: never nest it inside the
    // check-in gesture, where opening details could accidentally log a habit.
    if (!showMenuButton) return card;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        card,
        Center(
          child: IconButton(
            key: const Key('habit-visible-menu'),
            tooltip: strings.habitDetailsFor(name),
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            icon: const Icon(Icons.more_horiz_rounded),
            onPressed: onLongPress,
          ),
        ),
      ],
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
    required this.heroTag,
    required this.celebrateCompletion,
  });

  final HabitHeroTag? heroTag;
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
                      child: HabitSharedIcon(
                        // A completed ring shows a check instead of the icon.
                        // Never fly an invisible source during its crossfade.
                        tag: done ? null : widget.heroTag,
                        icon: widget.icon,
                        size: 30,
                        color: color,
                      ),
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

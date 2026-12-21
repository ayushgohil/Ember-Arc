import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../theme/interaction_controller.dart';

/// Shared motion vocabulary. Use [duration] instead of hard-coded animation
/// times so decorative transitions also honor Android's accessibility setting.
abstract final class EmberMotion {
  static const press = Duration(milliseconds: 110);
  static const quick = Duration(milliseconds: 160);
  static const standard = Duration(milliseconds: 220);
  static const emphasis = Duration(milliseconds: 320);
  static const pageEnter = emphasis;
  static const pageExit = standard;
  static const progress = Duration(milliseconds: 420);
  static const habitCompletion = Duration(milliseconds: 640);
  static const dailyCompletion = Duration(milliseconds: 960);

  // Keep the existing one-shot habit-created artwork on its own timeline.
  static const creationCelebration = Duration(milliseconds: 2200);

  static const curve = Curves.easeOutCubic;
  static const balancedCurve = Curves.easeInOut;
  static const celebrationCurve = Curves.elasticOut;

  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ??
      WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.disableAnimations;

  static Duration duration(BuildContext context, Duration normal) =>
      reduced(context) ? Duration.zero : normal;

  /// Keep native sheet dragging, dismissal and easing, but coordinate the
  /// entrance and exit durations with full-screen navigation.
  static AnimationStyle sheetStyle(BuildContext context) =>
      reduced(context)
          ? AnimationStyle.noAnimation
          : const AnimationStyle(duration: pageEnter, reverseDuration: pageExit);
}

/// Installed above the navigator, including modal routes. The local preference
/// can only reduce motion further; it never overrides Android's request for it.
class EmberInteractionScope extends StatelessWidget {
  const EmberInteractionScope({
    super.key,
    required this.preferences,
    required this.child,
  });

  final InteractionPreferences preferences;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return _HapticScope(
      enabled: preferences.hapticsEnabled,
      // Keep the wrapper in place on every rebuild so changing the setting
      // cannot dispose the navigator or reset any state below it.
      child: MediaQuery(
        data: media.copyWith(
          disableAnimations: media.disableAnimations || preferences.reduceMotion,
          highContrast: media.highContrast || preferences.highContrast,
        ),
        child: child,
      ),
    );
  }
}

class _HapticScope extends InheritedWidget {
  const _HapticScope({required this.enabled, required super.child});
  final bool enabled;

  @override
  bool updateShouldNotify(_HapticScope oldWidget) => enabled != oldWidget.enabled;
}

/// App-owned haptics, kept separate from the motion preference. System
/// feedback (such as Android's own touch settings) is left to the platform.
abstract final class EmberHaptics {
  static bool enabled(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_HapticScope>()?.enabled ?? true;

  static Future<void> selection(BuildContext context) =>
      enabled(context) ? HapticFeedback.selectionClick() : Future<void>.value();

  static Future<void> confirmation(BuildContext context) =>
      enabled(context) ? HapticFeedback.mediumImpact() : Future<void>.value();

  static Future<void> celebration(BuildContext context) =>
      enabled(context) ? HapticFeedback.heavyImpact() : Future<void>.value();
}

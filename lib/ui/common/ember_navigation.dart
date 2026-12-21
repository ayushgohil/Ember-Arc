import 'package:material_ui/material_ui.dart';

import 'ember_motion.dart';

/// Keep Material routes and their native predictive-back gesture handling.
/// Only the timing and the reduced-motion policy belong to the app.
class EmberAndroidTransitions extends PredictiveBackPageTransitionsBuilder {
  const EmberAndroidTransitions({this.reduceMotion = false});

  final bool reduceMotion;

  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : EmberMotion.pageEnter;

  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : EmberMotion.pageExit;

  bool _reduced(BuildContext context) =>
      reduceMotion || EmberMotion.reduced(context);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (_reduced(context)) return child;
    return super.buildTransitions(
      route, context, animation, secondaryAnimation, child,
    );
  }

  @override
  DelegatedTransitionBuilder? get delegatedTransition {
    final nativeTransition = super.delegatedTransition;
    if (nativeTransition == null) return null;
    return (context, animation, secondaryAnimation, allowSnapshotting, child) {
      if (_reduced(context)) return child;
      return nativeTransition(
        context, animation, secondaryAnimation, allowSnapshotting, child,
      );
    };
  }
}

/// The app targets Android; retain the framework's defaults on other
/// platforms rather than applying an Android gesture animation elsewhere.
PageTransitionsTheme emberPageTransitionsTheme({bool reduceMotion = false}) =>
    PageTransitionsTheme(builders: {
      ...const PageTransitionsTheme().builders,
      TargetPlatform.android: reduceMotion
          ? const EmberAndroidTransitions(reduceMotion: true)
          : const EmberAndroidTransitions(),
    });

enum HabitHeroOrigin { grid, upNext, library, timerBanner }

/// Include the actual source and viewed day. A Home habit can appear in
/// multiple sections at once; matching only its database id causes collisions.
typedef HabitHeroTag = ({int habitId, String day, HabitHeroOrigin origin});

/// Share only a small, stable icon, not a live progress painter or a tile
/// containing ongoing state. A missing source or reduced motion is a normal
/// route transition with no Hero flight.
class HabitSharedIcon extends StatelessWidget {
  const HabitSharedIcon({
    super.key,
    this.tag,
    required this.icon,
    required this.color,
    required this.size,
  });

  final HabitHeroTag? tag;
  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(icon, color: color, size: size);
    final sharedTag = tag;
    if (sharedTag == null) return glyph;
    return HeroMode(
      enabled: !EmberMotion.reduced(context),
      child: Hero(
        tag: sharedTag,
        transitionOnUserGestures: true,
        // The shuttle contains only an icon; it never moves an active timer,
        // progress painter or completion controller into the overlay.
        flightShuttleBuilder: (_, __, ___, ____, _____) => Material(
          type: MaterialType.transparency,
          child: FittedBox(
            key: const Key('habit-shared-flight'),
            fit: BoxFit.contain,
            child: Icon(icon, color: color, size: size),
          ),
        ),
        child: glyph,
      ),
    );
  }
}

/// Use the same header on the destination's loading and loaded frames so a
/// shared icon is available at the beginning of the page transition.
class HabitNavigationTitle extends StatelessWidget {
  const HabitNavigationTitle({
    super.key,
    required this.name,
    required this.icon,
    required this.color,
    this.tag,
  });

  final String name;
  final IconData icon;
  final Color color;
  final HabitHeroTag? tag;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      HabitSharedIcon(tag: tag, icon: icon, color: color, size: 22),
      const SizedBox(width: 10),
      Flexible(child: Text(name, overflow: TextOverflow.ellipsis)),
    ],
  );
}

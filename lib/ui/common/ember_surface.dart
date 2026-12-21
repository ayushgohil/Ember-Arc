import 'package:material_ui/material_ui.dart';

import '../../theme/ember_design.dart';

/// A lightweight card surface with a consistent outline and no heavy shadow.
/// Material keeps ink effects working for interactive content.
class EmberSurface extends StatelessWidget {
  const EmberSurface({
    super.key,
    required this.child,
    this.padding = EmberSpace.cardPadding,
    this.raised = false,
    this.clipBehavior = Clip.none,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool raised;
  final Clip clipBehavior;

  static ShapeBorder shape(ColorScheme colors) => RoundedRectangleBorder(
    borderRadius: EmberRadius.cardBorder,
    side: BorderSide(color: colors.outlineVariant),
  );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: raised ? colors.surfaceContainerHigh : colors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: shape(colors),
      clipBehavior: clipBehavior,
      child: Padding(padding: padding, child: child),
    );
  }
}

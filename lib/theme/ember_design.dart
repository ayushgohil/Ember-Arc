import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Shared logical-pixel tokens. Keep custom illustrations, chart geometry and
/// motion timelines independent of the layout scale.
abstract final class EmberSpace {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const page = 20.0;
  static const xl = 24.0;
  static const xxl = 32.0;

  static const pagePadding = EdgeInsets.fromLTRB(page, sm, page, xxl);
  static const cardPadding = EdgeInsets.all(lg);
}

abstract final class EmberRadius {
  static const small = 8.0;
  static const control = 12.0;
  static const field = 16.0;
  static const card = 20.0;
  static const sheet = 28.0;
  static const illustration = 32.0;

  static const cardBorder = BorderRadius.all(Radius.circular(card));
  static const fieldBorder = BorderRadius.all(Radius.circular(field));
  static const controlBorder = BorderRadius.all(Radius.circular(control));
  static const sheetBorder = BorderRadius.vertical(top: Radius.circular(sheet));
}

double emberContrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + .05) / (math.min(x, y) + .05);
}

/// Change a foreground only as much as necessary to read on all of the
/// specified surfaces. Saved palette and habit colors are never overwritten.
Color emberReadableForeground(
  Color foreground,
  Iterable<Color> backgrounds, {
  double minimum = 4.5,
}) {
  final surfaces = backgrounds.toList(growable: false);
  assert(surfaces.isNotEmpty);
  double contrast(Color color) =>
      surfaces.map((surface) => emberContrast(color, surface)).reduce(math.min);
  if (contrast(foreground) >= minimum) return foreground;
  final endpoint = contrast(Colors.black) >= contrast(Colors.white)
      ? Colors.black
      : Colors.white;
  // Small discrete steps also handle 8-bit channel rounding.
  for (var step = 1; step <= 64; step++) {
    final candidate = Color.lerp(foreground, endpoint, step / 64)!;
    if (contrast(candidate) >= minimum) return candidate;
  }
  return endpoint;
}

/// Semantic foregrounds and container tones for one selected palette. The raw
/// accent still belongs to the brand, progress artwork and saved habit colors.
class EmberColorRoles {
  EmberColorRoles({
    required Color background,
    required Color surface,
    required Color surfaceHigh,
    required Color accent,
    required Color glow,
    required Color text,
    required Color muted,
    required Color onAccent,
    bool highContrast = false,
  }) {
    final surfaces = [background, surface, surfaceHigh];
    final minimumText = highContrast ? 7.0 : 4.5;
    primary = emberReadableForeground(accent, surfaces, minimum: minimumText);
    highlight = emberReadableForeground(glow, surfaces, minimum: minimumText);
    secondaryText = emberReadableForeground(muted, surfaces, minimum: minimumText);
    foreground = emberReadableForeground(text, surfaces, minimum: minimumText);
    onBrand = emberReadableForeground(onAccent, [accent]);
    onPrimary = emberReadableForeground(onAccent, [primary]);
    primaryContainer = Color.alphaBlend(accent.withValues(alpha: .12), surface);
    onPrimaryContainer = emberReadableForeground(primary, [primaryContainer]);
    secondaryContainer = Color.alphaBlend(glow.withValues(alpha: .13), surface);
    onSecondaryContainer = emberReadableForeground(highlight, [secondaryContainer]);
    outline = emberReadableForeground(muted, surfaces, minimum: highContrast ? 4.5 : 3);
    // Decorative card edges, not the sole indicator of an interactive state.
    divider = highContrast ? outline : Color.alphaBlend(foreground.withValues(alpha: .15), surface);
  }

  late final Color primary;
  late final Color highlight;
  late final Color foreground;
  late final Color secondaryText;
  late final Color onBrand;
  late final Color onPrimary;
  late final Color primaryContainer;
  late final Color onPrimaryContainer;
  late final Color secondaryContainer;
  late final Color onSecondaryContainer;
  late final Color outline;
  late final Color divider;
}

/// A readable hierarchy without requiring a new font or imposing fixed
/// heights on text. Keep the platform's script-specific font fallback.
TextTheme emberTypography(TextTheme base, EmberColorRoles roles) {
  final text = base.apply(bodyColor: roles.foreground, displayColor: roles.foreground);
  return text.copyWith(
    headlineLarge: text.headlineLarge?.copyWith(fontWeight: FontWeight.w800),
    headlineMedium: text.headlineMedium?.copyWith(fontWeight: FontWeight.w700),
    headlineSmall: text.headlineSmall?.copyWith(fontWeight: FontWeight.w700),
    titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
    titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
    titleSmall: text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
    bodySmall: text.bodySmall?.copyWith(color: roles.secondaryText),
    labelLarge: text.labelLarge?.copyWith(fontWeight: FontWeight.w600),
    labelMedium: text.labelMedium?.copyWith(fontWeight: FontWeight.w500),
  );
}

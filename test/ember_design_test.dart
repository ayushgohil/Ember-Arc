import 'package:ember/theme/ember_design.dart';
import 'package:ember/theme/ember_theme.dart';
import 'package:ember/ui/common/ember_empty_state.dart';
import 'package:ember/ui/common/ember_surface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('every saved look has readable semantic foregrounds and filled controls', () {
    for (final palette in emberPalettes) {
      final colors = emberTheme(palette).colorScheme;
      final roles = palette.roles;
      for (final background in [palette.background, palette.surface, palette.surfaceHigh]) {
        for (final foreground in [
          colors.onSurface, colors.onSurfaceVariant, colors.primary, colors.secondary,
        ]) {
          expect(emberContrast(foreground, background), greaterThanOrEqualTo(4.5),
              reason: '${palette.id}: text or accent foreground');
        }
        expect(emberContrast(colors.outline, background), greaterThanOrEqualTo(3),
            reason: '${palette.id}: field outline');
      }
      for (final pair in [
        (colors.onPrimary, colors.primary),
        (roles.onBrand, palette.accent),
        (colors.onSecondary, colors.secondary),
        (colors.onPrimaryContainer, colors.primaryContainer),
        (colors.onSecondaryContainer, colors.secondaryContainer),
      ]) {
        expect(emberContrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5),
            reason: '${palette.id}: text on a filled control');
      }
      expect(colors.surface, palette.surface);
      expect(colors.surfaceContainerHigh, palette.surfaceHigh);
    }
  });

  test('a readable color is preserved, and palette changes do not replace habit colors', () {
    expect(emberReadableForeground(Colors.white, [Colors.black]), Colors.white);
    final previous = EmberColors.palette;
    addTearDown(() => EmberColors.use(previous));
    final paper = paletteById('paper');
    EmberColors.use(paper);
    expect(EmberColors.ember, paper.accent);
    expect(emberContrast(EmberColors.accentText, paper.surface), greaterThanOrEqualTo(4.5));
    expect(emberContrast(EmberColors.onEmber, paper.accent), greaterThanOrEqualTo(4.5));
    expect(paper.accent, const Color(0xFFE8571A));
    expect(habitPalette.first, const Color(0xFFFF6B2C));
    EmberColors.use(paletteById('forest'));
    expect(EmberColors.roles.primary, paletteById('forest').roles.primary);
  });

  test('theme applies shared geometry and hierarchy without fixed font sizes', () {
    for (final id in ['ember', 'paper', 'amoled']) {
      final theme = emberTheme(paletteById(id));
      final shape = theme.cardTheme.shape! as RoundedRectangleBorder;
      expect(shape.borderRadius, EmberRadius.cardBorder);
      expect(theme.cardTheme.elevation, 0);
      final field = theme.inputDecorationTheme.focusedBorder! as OutlineInputBorder;
      expect(field.borderRadius, EmberRadius.fieldBorder);
      expect(field.borderSide.width, 2);
      expect(theme.textTheme.titleLarge!.fontWeight, FontWeight.w700);
      expect(theme.textTheme.bodySmall!.color, theme.colorScheme.onSurfaceVariant);
      expect(theme.filledButtonTheme.style!.shape!.resolve({}),
          isA<RoundedRectangleBorder>());
    }
  });

  testWidgets('shared surface and empty state adapt to narrow and enlarged text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    var actions = 0;
    for (final id in ['ember', 'paper', 'forest']) {
      final theme = emberTheme(paletteById(id));
      await tester.pumpWidget(MaterialApp(
        theme: theme,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: EmberSpace.pagePadding,
            children: [
              EmberSurface(
                key: const Key('test-panel'),
                child: EmberEmptyState(
                  icon: Icons.search_off_rounded,
                  title: 'कोई आदत नहीं मिली',
                  message: 'અલગ શબ્દો વાપરી ફરી પ્રયાસ કરો.',
                  action: FilledButton(
                    key: const Key('retry'),
                    onPressed: () => actions++,
                    child: const Text('Try again'),
                  ),
                ),
              ),
              const EmberSurface(raised: true, child: Text('Raised')),
            ],
          ),
        ),
      ));
      await tester.pumpAndSettle();
      final surface = tester.widget<Material>(find.descendant(
        of: find.byKey(const Key('test-panel')), matching: find.byType(Material),
      ).first);
      expect(surface.color, theme.colorScheme.surface);
      expect(surface.shape, EmberSurface.shape(theme.colorScheme));
      await tester.ensureVisible(find.byKey(const Key('retry')));
      await tester.tap(find.byKey(const Key('retry')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(actions, 3);
  });
}

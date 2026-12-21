import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/interaction_controller.dart';
import '../common/ember_surface.dart';

/// These choices are device-local and never change habit or backup data.
class AccessibilityScreen extends ConsumerWidget {
  const AccessibilityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(interactionPreferencesProvider);
    final controller = ref.read(interactionPreferencesProvider.notifier);
    final text = Theme.of(context).textTheme;
    String label(ReachableActions mode) => switch (mode) {
      ReachableActions.standard => strings.reachStandard,
      ReachableActions.left => strings.reachLeft,
      ReachableActions.right => strings.reachRight,
    };

    return Scaffold(
      appBar: AppBar(title: Text(strings.accessibilityControls)),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: EmberSpace.pagePadding,
          children: [
            EmberSurface(
              padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md),
              child: Column(
                children: [
                  SwitchListTile(
                    key: const Key('accessibility-contrast'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.higherContrast),
                    subtitle: Text(strings.higherContrastHint),
                    value: prefs.highContrast,
                    onChanged: controller.setHighContrast,
                  ),
                  const Divider(),
                  SwitchListTile(
                    key: const Key('accessibility-menus'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.visibleHabitMenus),
                    subtitle: Text(strings.visibleHabitMenusHint),
                    value: prefs.visibleHabitMenus,
                    onChanged: controller.setVisibleHabitMenus,
                  ),
                ],
              ),
            ),
            const SizedBox(height: EmberSpace.lg),
            EmberSurface(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Semantics(header: true, child: Text(strings.reachableActions, style: text.titleMedium)),
                  const SizedBox(height: EmberSpace.xs),
                  Text(strings.reachableActionsHint, style: text.bodyMedium),
                  const SizedBox(height: EmberSpace.md),
                  Wrap(
                    spacing: EmberSpace.sm,
                    runSpacing: EmberSpace.xs,
                    children: [
                      for (final mode in ReachableActions.values)
                        ChoiceChip(
                          key: Key('reach-${mode.name}'),
                          label: Text(label(mode)),
                          selected: prefs.reachableActions == mode,
                          onSelected: (_) => controller.setReachableActions(mode),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: EmberSpace.lg),
            EmberSurface(
              padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md),
              child: Column(
                children: [
                  SwitchListTile(
                    key: const Key('accessibility-motion'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.reduceMotion),
                    subtitle: Text(strings.reduceMotionHint),
                    value: prefs.reduceMotion,
                    onChanged: controller.setReduceMotion,
                  ),
                  const Divider(),
                  SwitchListTile(
                    key: const Key('accessibility-haptics'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.hapticFeedback),
                    subtitle: Text(strings.hapticFeedbackHint),
                    value: prefs.hapticsEnabled,
                    onChanged: controller.setHapticsEnabled,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

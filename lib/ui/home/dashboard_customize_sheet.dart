import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import 'dashboard_preferences.dart';

Future<void> showDashboardCustomizeSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: EmberMotion.sheetStyle(context),
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => const _DashboardCustomizeSheet(),
    );

class _DashboardCustomizeSheet extends ConsumerWidget {
  const _DashboardCustomizeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(dashboardPreferencesProvider);
    final controller = ref.read(dashboardPreferencesProvider.notifier);
    final text = Theme.of(context).textTheme;

    Widget layoutOption(DashboardLayout layout, IconData icon, String label, String hint) {
      final selected = prefs.layout == layout;
      return Padding(
        padding: const EdgeInsets.only(bottom: EmberSpace.sm),
        child: EmberSurface(
          padding: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            key: Key('dashboard-layout-${layout.name}'),
            leading: Icon(icon, color: EmberColors.accentText),
            title: Text(label),
            subtitle: Text(hint),
            selected: selected,
            selectedTileColor: EmberColors.roles.primaryContainer,
            trailing: Icon(selected ? Icons.check_circle_rounded : Icons.circle_outlined,
                color: selected ? EmberColors.accentText : EmberColors.textMuted),
            onTap: () {
              controller.selectLayout(layout);
              EmberHaptics.selection(context);
            },
          ),
        ),
      );
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, EmberSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.dashboardCustomize, style: text.titleLarge),
            const SizedBox(height: EmberSpace.md),
            layoutOption(DashboardLayout.grid, Icons.grid_view_rounded, strings.dashboardRingGrid, strings.dashboardRingGridHint),
            layoutOption(DashboardLayout.compact, Icons.checklist_rounded, strings.dashboardCompactList, strings.dashboardCompactListHint),
            layoutOption(DashboardLayout.detailed, Icons.view_agenda_outlined, strings.dashboardDetailedCards, strings.dashboardDetailedCardsHint),
            const SizedBox(height: EmberSpace.md),
            Text(strings.dashboardDensity, style: text.titleMedium),
            const SizedBox(height: EmberSpace.sm),
            Wrap(
              spacing: EmberSpace.sm,
              runSpacing: EmberSpace.xs,
              children: [
                for (final density in DashboardDensity.values)
                  ChoiceChip(
                    key: Key('dashboard-density-${density.name}'),
                    label: Text(density == DashboardDensity.comfortable
                        ? strings.dashboardComfortable : strings.dashboardCompactDensity),
                    selected: prefs.density == density,
                    onSelected: (_) => controller.selectDensity(density),
                  ),
              ],
            ),
            const SizedBox(height: EmberSpace.lg),
            Text(strings.dashboardSections, style: text.titleMedium),
            SwitchListTile(
              key: const Key('dashboard-summary-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.dashboardShowSummary),
              value: prefs.showSummary,
              onChanged: controller.setSummary,
            ),
            SwitchListTile(
              key: const Key('dashboard-up-next-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.dashboardShowUpNext),
              subtitle: Text(strings.dashboardShowUpNextHint),
              value: prefs.showUpNext,
              onChanged: controller.setUpNext,
            ),
            SwitchListTile(
              key: const Key('dashboard-completed-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.dashboardCollapseCompleted),
              subtitle: Text(strings.dashboardCollapseCompletedHint),
              value: prefs.collapseCompleted,
              onChanged: controller.setCollapseCompleted,
            ),
            const SizedBox(height: EmberSpace.sm),
            Text(strings.dashboardPinHint, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
            const SizedBox(height: EmberSpace.md),
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    key: const Key('dashboard-reset'),
                    onPressed: controller.resetDisplay,
                    child: Text(strings.dashboardResetDisplay, textAlign: TextAlign.center),
                  ),
                ),
                const SizedBox(width: EmberSpace.sm),
                FilledButton(
                  key: const Key('dashboard-customize-close'),
                  onPressed: () => Navigator.pop(context),
                  child: Text(strings.done),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

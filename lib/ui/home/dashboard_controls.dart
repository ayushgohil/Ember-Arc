import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_empty_state.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';
import 'dashboard.dart';
import 'dashboard_preferences.dart';
import 'up_next_fold.dart';

class DashboardControls extends ConsumerWidget {
  const DashboardControls({super.key, required this.dashboard});
  final Dashboard dashboard;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final filter = dashboard.filter;
    final grouped = ref.watch(groupRingsProvider) ?? true;
    final layout = ref.watch(dashboardPreferencesProvider.select((p) => p.layout));
    final category = filter.category;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: EmberSpace.page),
            child: Row(
              children: [
                for (final status in DashboardStatus.values)
                  if (status != DashboardStatus.off || dashboard.counts[status]! > 0 || filter.status == status)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        key: Key('filter-${status.name}'),
                        selected: filter.status == status,
                        showCheckmark: false,
                        selectedColor: EmberColors.ember,
                        backgroundColor: EmberColors.surface,
                        side: BorderSide.none,
                        shape: const StadiumBorder(),
                        labelStyle: TextStyle(
                          color: filter.status == status ? EmberColors.onEmber : EmberColors.text,
                          fontWeight: FontWeight.w600,
                        ),
                        label: Text('${status.label}  ${dashboard.counts[status]}'),
                        onSelected: (selected) {
                          ref.read(dashboardFilterProvider.notifier).state = DashboardFilter(
                            status: selected ? status : DashboardStatus.all,
                            category: category,
                          );
                        },
                      ),
                    ),
              ],
            ),
          ),
          if (dashboard.hasCategories || category != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: EmberSpace.page),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
                  final stackControls = constraints.maxWidth < 320 || scale > 1.25;
                  final categoryButton = TextButton(
                    key: const Key('category-filter'),
                    onPressed: () => _chooseCategory(context, ref),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.folder_outlined, size: 18),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            category == null ? strings.allCategories : category.isEmpty ? strings.uncategorized : category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(Icons.expand_more_rounded, size: 18),
                      ],
                    ),
                  );
                  final groupButton = FilterChip(
                    key: const Key('group-rings'),
                    label: Text(layout == DashboardLayout.grid ? strings.groupRings : strings.dashboardGroupHabits, maxLines: 1, overflow: TextOverflow.ellipsis),
                    selected: grouped,
                    onSelected: (value) => ref.read(groupRingsProvider.notifier).set(value),
                  );
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: categoryButton),
                          if (category != null)
                            IconButton(
                              tooltip: strings.clearCategoryFilter,
                              icon: const Icon(Icons.close_rounded, size: 18),
                              onPressed: () => ref.read(dashboardFilterProvider.notifier).state =
                                  DashboardFilter(status: filter.status),
                            ),
                          if (dashboard.canGroup && !stackControls)
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerRight,
                                child: groupButton,
                              ),
                            ),
                        ],
                      ),
                      if (dashboard.canGroup && stackControls) groupButton,
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    );
  }

  void _chooseCategory(BuildContext context, WidgetRef ref) {
    final options = <String?>[null, ...dashboard.categories.values];
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: EmberMotion.sheetStyle(context),
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: EmberColors.surfaceHigh,
      builder: (sheet) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 12),
          itemCount: options.length,
          itemBuilder: (context, index) {
            final label = options[index];
            final selected = dashboard.filter.category?.toLowerCase() == label?.toLowerCase();
            return ListTile(
              key: Key('category-option-$index'),
              leading: Icon(label == null ? Icons.grid_view_rounded : Icons.folder_outlined),
              title: Text(label == null ? strings.allCategories : label.isEmpty ? strings.uncategorized : label),
              selected: selected,
              trailing: selected ? const Icon(Icons.check_rounded) : null,
              onTap: () {
                ref.read(dashboardFilterProvider.notifier).state =
                    DashboardFilter(status: dashboard.filter.status, category: label);
                Navigator.pop(sheet);
              },
            );
          },
        ),
      ),
    );
  }
}

class NoMatchingHabits extends ConsumerWidget {
  const NoMatchingHabits({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.xl, EmberSpace.page, EmberSpace.lg),
      child: EmberEmptyState(
        compact: true,
        icon: Icons.filter_alt_off_outlined,
        title: strings.noHabitsMatchTheseFilters,
        action: TextButton(
          onPressed: () => ref.read(dashboardFilterProvider.notifier).state = const DashboardFilter(),
          child: Text(strings.clearFilters),
        ),
      ),
    );
  }
}

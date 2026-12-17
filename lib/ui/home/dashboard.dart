import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/strings.dart';
import '../../core/habit_category.dart';
import '../../data/providers.dart';

enum DashboardStatus {
  all, pending, done, off;

  String get label => switch (this) {
    DashboardStatus.all => strings.all,
    DashboardStatus.pending => strings.toDo,
    DashboardStatus.done => strings.done,
    DashboardStatus.off => strings.offDay,
  };
}

/// Filters apply to the day on screen. Selecting another date starts fresh.
final dashboardFilterProvider = StateProvider.autoDispose<DashboardFilter>((ref) {
  ref.watch(todayProvider);
  return const DashboardFilter();
});

class DashboardFilter {
  const DashboardFilter({this.status = DashboardStatus.all, this.category});
  final DashboardStatus status;

  /// Null includes all categories. An empty label selects uncategorized habits.
  final String? category;
}

/// A projection of already loaded views. Nothing on Home writes filters into
/// the shared providers used for reminders, stats, widgets or shortcuts.
class Dashboard {
  Dashboard(List<HabitView> views, DateTime day, this.filter) {
    final selected = filter.category;
    final selectedKey = selected == null ? null : categoryKey(selected);
    for (final view in views) {
      final label = categoryLabel(view.habit.category);
      final key = label.toLowerCase();
      categories.putIfAbsent(key, () => label);
      if (selectedKey != null && selectedKey != key) continue;
      final status = !view.isDueOn(day)
          ? DashboardStatus.off
          : view.isDone
              ? DashboardStatus.done
              : DashboardStatus.pending;
      counts[DashboardStatus.all] = counts[DashboardStatus.all]! + 1;
      counts[status] = counts[status]! + 1;
      if (filter.status != DashboardStatus.all && filter.status != status) continue;
      visible.add(view);
      (groups[key] ??= []).add(view);
    }
    // Keep named groups in dashboard order, with unassigned habits last.
    if (categories.remove('') != null) categories[''] = '';
  }

  final DashboardFilter filter;
  final categories = <String, String>{};
  final counts = {for (final status in DashboardStatus.values) status: 0};
  final visible = <HabitView>[];
  final groups = <String, List<HabitView>>{};

  bool get hasCategories => categories.keys.any((key) => key.isNotEmpty);
  bool get canGroup => filter.category == null && categories.length > 1;

  String categoryTitle(String key) => key.isEmpty ? strings.uncategorized : categories[key]!;
}

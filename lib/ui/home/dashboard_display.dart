import '../../core/habit_category.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import 'dashboard.dart';
import 'dashboard_preferences.dart';

class DashboardSection {
  const DashboardSection(this.key, this.title, this.views);
  final String key;
  final String? title;
  final List<HabitView> views;
}

/// Display-only projection after the existing date, status and category
/// filters. Pins do not change sortOrder; completed folding never affects
/// counts or the explicit Done filter.
class DashboardDisplay {
  DashboardDisplay(
    Dashboard dashboard,
    DateTime day,
    DashboardPreferences preferences, {
    required bool grouped,
  }) {
    final fold = preferences.collapseCompleted &&
        dashboard.filter.status == DashboardStatus.all;
    final pinned = <HabitView>[];
    final others = <HabitView>[];
    final groups = <String, List<HabitView>>{};
    for (final view in dashboard.visible) {
      if (fold && view.isDueOn(day) && view.isDone) {
        completed.add(view);
        continue;
      }
      remaining.add(view);
      if (preferences.pinnedIds.contains(view.habit.id)) {
        pinned.add(view);
      } else {
        others.add(view);
        (groups[categoryKey(view.habit.category)] ??= []).add(view);
      }
    }
    if (pinned.isNotEmpty) {
      sections.add(DashboardSection('pinned', strings.dashboardPinned, pinned));
    }
    if (grouped && dashboard.canGroup) {
      for (final key in dashboard.categories.keys) {
        final views = groups[key];
        if (views != null) sections.add(DashboardSection('category:$key', dashboard.categoryTitle(key), views));
      }
    } else if (others.isNotEmpty) {
      sections.add(DashboardSection('all', null, others));
    }
  }

  final remaining = <HabitView>[];
  final completed = <HabitView>[];
  final sections = <DashboardSection>[];
}

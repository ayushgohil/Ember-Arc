import '../../core/day.dart';
import '../../core/habit_category.dart';
import '../../core/habit_order.dart';
import '../../core/streak.dart';
import '../../data/database.dart';
import '../../l10n/strings.dart';

enum LibraryStatus {
  active, paused, archived, ended;

  String get label => switch (this) {
    LibraryStatus.active => strings.navigationActive,
    LibraryStatus.paused => strings.paused,
    LibraryStatus.archived => strings.archived,
    LibraryStatus.ended => strings.ended,
  };
}

enum LibrarySort {
  saved, name, newest, streak, completion;

  String get label => switch (this) {
    LibrarySort.saved => strings.libraryDefaultOrder,
    LibrarySort.name => strings.libraryNameOrder,
    LibrarySort.newest => strings.libraryNewest,
    LibrarySort.streak => strings.currentStreak,
    LibrarySort.completion => strings.libraryCompletionRate,
  };

  bool get usesStats => this == streak || this == completion;
}

/// Match the existing library's status precedence: an explicitly paused or
/// archived habit remains in that section, even if its end date has passed.
LibraryStatus libraryStatus(Habit habit, DateTime today) {
  if (habit.archivedAt != null) return LibraryStatus.archived;
  if (habit.pausedAt != null) return LibraryStatus.paused;
  if (hasEndedBefore(habit.endDate, today)) return LibraryStatus.ended;
  return LibraryStatus.active;
}

int _savedCompare(Habit a, Habit b) {
  final order = a.sortOrder.compareTo(b.sortOrder);
  return order != 0 ? order : a.id.compareTo(b.id);
}

/// Shared search and category selection across all four status tabs. Filtering
/// is a projection only; it never changes the DB or Home's dashboard filters.
class LibraryProjection {
  LibraryProjection(Iterable<Habit> habits, DateTime today, {
    required String query,
    required String? category,
  }) {
    final words = categoryKey(query).split(' ').where((word) => word.isNotEmpty);
    for (final habit in habits.toList()..sort(_savedCompare)) {
      final label = categoryLabel(habit.category);
      final key = categoryKey(label);
      categories.putIfAbsent(key, () => label);
      final status = libraryStatus(habit, today);
      all[status]!.add(habit);
      final haystack = '${categoryKey(habit.name)} $key';
      if ((category == null || category == key) && words.every(haystack.contains)) {
        matches[status]!.add(habit);
      }
    }
    // Put uncategorized last; keep the user's chosen category capitalization.
    if (categories.remove('') != null) categories[''] = '';
  }

  final categories = <String, String>{};
  final all = {for (final status in LibraryStatus.values) status: <Habit>[]};
  final matches = {for (final status in LibraryStatus.values) status: <Habit>[]};
}

/// Streak periods use different units. Compare approximate calendar duration
/// rather than treating 3 weeks as shorter than 10 days; cards keep true units.
int _streakDays(Streak streak) => streak.length * (switch (streak.unit) {
  StreakUnit.days => 1,
  StreakUnit.weeks => 7,
  StreakUnit.fortnights => 14,
  StreakUnit.months => 30,
  StreakUnit.years => 365,
});

List<Habit> sortLibraryHabits(Iterable<Habit> habits, LibraryStatus status,
    LibrarySort sort, {Map<int, HabitStats?> stats = const {}}) {
  int compareStats(Habit a, Habit b, num Function(HabitStats) value) {
    final x = stats[a.id];
    final y = stats[b.id];
    // Pending/unavailable histories go after known values, never masquerade
    // as a genuine 0% or zero-length streak.
    if (x == null) return y == null ? 0 : 1;
    if (y == null) return -1;
    return value(y).compareTo(value(x));
  }

  return habits.toList()..sort((a, b) {
    final compared = switch (sort) {
      LibrarySort.saved => status == LibraryStatus.ended
          ? b.endDate!.compareTo(a.endDate!)
          : _savedCompare(a, b),
      LibrarySort.name => categoryKey(a.name).compareTo(categoryKey(b.name)),
      LibrarySort.newest => b.createdAt.compareTo(a.createdAt),
      LibrarySort.streak => compareStats(a, b, (s) => _streakDays(s.currentStreak)),
      LibrarySort.completion => compareStats(a, b, (s) => s.completionRate),
    };
    return compared == 0 ? _savedCompare(a, b) : compared;
  });
}

/// Validate a reorder against the latest saved collection. Only the active
/// (including future-starting) habits exchange the slots they already occupy.
/// Ended, archived and paused habits retain their relative positions.
List<int>? libraryReorder({
  required List<Habit> persisted,
  required List<int> visible,
  required int oldIndex,
  required int newIndex,
  required DateTime today,
}) {
  final ordered = persisted.toList()..sort(_savedCompare);
  final active = ordered.where((habit) =>
      libraryStatus(habit, today) == LibraryStatus.active).map((h) => h.id).toList();
  if (visible.length != active.length ||
      oldIndex < 0 || oldIndex >= active.length ||
      newIndex < 0 || newIndex >= active.length) {
    return null;
  }
  for (var i = 0; i < active.length; i++) {
    if (visible[i] != active[i]) return null;
  }
  final moved = [...active];
  moved.insert(newIndex, moved.removeAt(oldIndex));
  return reorderWithinGroup(
    persisted: ordered.map((h) => h.id).toList(),
    displayedAfterMove: moved,
    group: active.toSet(),
  );
}

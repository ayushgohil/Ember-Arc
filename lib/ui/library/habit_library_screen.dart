import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/habit_icons.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../common/ember_empty_state.dart';
import '../../theme/ember_design.dart';
import '../add_habit/add_habit_screen.dart';
import '../common/ember_navigation.dart';
import '../stats/habit_stats_screen.dart';

class HabitLibraryScreen extends ConsumerWidget {
  const HabitLibraryScreen({super.key, this.mainTab = false});
  final bool mainTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final paused = ref.watch(pausedHabitsProvider);
    final archived = ref.watch(archivedHabitsProvider);
    ref.watch(dayStartProvider);
    final today = currentDay();
    final available = ref.watch(habitsProvider);
    bool ended(Habit h) => hasEndedBefore(h.endDate, today);
    final active = available.whenData((rows) => rows.where((h) => !ended(h)).toList());
    final finished = available.whenData((rows) => rows.where(ended).toList()
      ..sort((a, b) => b.endDate!.compareTo(a.endDate!)));
    final actions = ref.read(habitActionsProvider);
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !mainTab,
          title: Text(mainTab ? strings.habits : strings.habitLibrary),
          bottom: TabBar(
            isScrollable: MediaQuery.sizeOf(context).width < 360 ||
                MediaQuery.textScalerOf(context).scale(14) > 18,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            tabs: [
              Tab(text: mainTab ? strings.navigationActive : strings.reorder),
              Tab(text: strings.paused),
              Tab(text: strings.archived),
              Tab(text: strings.ended),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            active.when(
              data: (items) => items.isEmpty
                  ? Padding(
                      padding: EmberSpace.cardPadding,
                      child: EmberEmptyState(
                        icon: Icons.checklist_rounded,
                        title: strings.navigationEmptyHabits,
                      ),
                    )
                  : ReorderableListView.builder(
                key: const PageStorageKey('active-habits'),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: items.length,
                onReorderItem: (oldIndex, newIndex) async {
                  final reordered = [...items];
                  final item = reordered.removeAt(oldIndex);
                  reordered.insert(newIndex, item);
                  await actions.reorder(reordered.map((h) => h.id).toList());
                },
                itemBuilder: (context, index) {
                  final habit = items[index];
                  return ListTile(
                    key: ValueKey(habit.id),
                    leading: const Icon(Icons.drag_handle),
                    title: Text(habit.name),
                    subtitle: Text(habit.category.isEmpty ? strings.dragToChangeDashboardOrder : habit.category),
                    onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => AddHabitScreen(habit: habit),
                    )),
                  );
                },
              ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(strings.habitsError(e))),
            ),
            _HabitList(
              state: paused,
              empty: strings.noPausedHabits,
              actionLabel: strings.resume,
              icon: Icons.play_arrow_rounded,
              onAction: actions.resume,
            ),
            _HabitList(
              state: archived,
              empty: strings.noArchivedHabits,
              actionLabel: strings.restore,
              icon: Icons.unarchive_outlined,
              onAction: actions.restore,
            ),
            finished.when(
              data: (items) => items.isEmpty
                  ? Padding(
                      padding: EmberSpace.cardPadding,
                      child: EmberEmptyState(icon: Icons.history_rounded, title: strings.noEndedHabits),
                    )
                  : ListView.builder(
                      itemCount: items.length,
                      itemBuilder: (context, index) {
                        final habit = items[index];
                        final tag = (
                          habitId: habit.id,
                          day: dayKey(habit.endDate!),
                          origin: HabitHeroOrigin.library,
                        );
                        return ListTile(
                          leading: HabitSharedIcon(
                            tag: tag,
                            icon: habitIconFor(habit.iconKey),
                            color: Color(habit.colorValue),
                            size: 24,
                          ),
                          title: Text(habit.name),
                          subtitle: Text(strings.endedOn(DateFormat.yMMMd().format(habit.endDate!))),
                          onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                            builder: (_) => HabitStatsScreen(habitId: habit.id, heroTag: tag, initialHabit: habit),
                          )),
                          trailing: IconButton(
                            tooltip: strings.editHabit,
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                              builder: (_) => AddHabitScreen(habit: habit),
                            )),
                          ),
                        );
                      },
                    ),
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => Center(child: Text(strings.habitsError(e))),
            ),
          ],
        ),
      ),
    );
  }
}

class _HabitList extends StatelessWidget {
  const _HabitList({
    required this.state,
    required this.empty,
    required this.actionLabel,
    required this.icon,
    required this.onAction,
  });
  final AsyncValue<List<Habit>> state;
  final String empty;
  final String actionLabel;
  final IconData icon;
  final Future<void> Function(int) onAction;

  @override
  Widget build(BuildContext context) => state.when(
        data: (items) => items.isEmpty
            ? Padding(
                padding: EmberSpace.cardPadding,
                child: EmberEmptyState(icon: icon, title: empty),
              )
            : ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                itemCount: items.length,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final habit = items[index];
                  return ListTile(
                    title: Text(habit.name),
                    trailing: TextButton.icon(
                      onPressed: () => onAction(habit.id),
                      icon: Icon(icon),
                      label: Text(actionLabel),
                    ),
                  );
                },
              ),
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text(strings.habitsError(e))),
      );
}

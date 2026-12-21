import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/habit_icons.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../add_habit/add_habit_screen.dart';
import '../common/ember_empty_state.dart';
import '../common/ember_motion.dart';
import '../common/ember_navigation.dart';
import '../common/ember_surface.dart';
import '../common/loading_state.dart';
import '../reminders/reminder_center_screen.dart';
import '../stats/habit_day_summary.dart';
import '../stats/habit_stats_screen.dart';
import '../stats/insight_progress.dart';
import 'habit_library_model.dart';

enum _LibraryAction { edit, history, pause, resume, archive, restore, moveUp, moveDown }

class HabitLibraryScreen extends ConsumerStatefulWidget {
  const HabitLibraryScreen({super.key, this.mainTab = false});
  final bool mainTab;

  @override
  ConsumerState<HabitLibraryScreen> createState() => _HabitLibraryScreenState();
}

class _HabitLibraryScreenState extends ConsumerState<HabitLibraryScreen> {
  final _search = TextEditingController();
  String _query = '';
  String? _category;
  LibrarySort _sort = LibrarySort.saved;
  final _busy = <int>{};
  bool _reordering = false;

  bool get _filtered => _query.trim().isNotEmpty || _category != null;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clearSearch() {
    _search.clear();
    setState(() => _query = '');
  }

  void _clearFilters() {
    _search.clear();
    setState(() {
      _query = '';
      _category = null;
    });
  }

  Future<T?> _choose<T>(String title, List<T> choices, String Function(T) label,
      bool Function(T) selected) {
    FocusScope.of(context).unfocus();
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      sheetAnimationStyle: EmberMotion.sheetStyle(context),
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, EmberSpace.lg),
          children: [
            Padding(
              padding: const EdgeInsets.all(EmberSpace.sm),
              child: Text(title, style: Theme.of(sheet).textTheme.titleLarge),
            ),
            for (final choice in choices)
              ListTile(
                title: Text(label(choice)),
                selected: selected(choice),
                trailing: selected(choice) ? const Icon(Icons.check_rounded) : null,
                onTap: () => Navigator.pop(sheet, choice),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _chooseCategory(LibraryProjection projection) async {
    final choices = <({String? key, String label})>[
      (key: null, label: strings.allCategories),
      for (final entry in projection.categories.entries)
        (key: entry.key, label: entry.key.isEmpty ? strings.uncategorized : entry.value),
    ];
    final chosen = await _choose(strings.libraryCategory, choices,
        (option) => option.label, (option) => option.key == _category);
    if (mounted && chosen != null) setState(() => _category = chosen.key);
  }

  Future<void> _chooseSort() async {
    final chosen = await _choose(strings.librarySort, LibrarySort.values,
        (sort) => sort.label, (sort) => _sort == sort);
    if (mounted && chosen != null) setState(() => _sort = chosen);
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Habit? _fresh(int id) =>
      ref.read(allHabitsProvider).valueOrNull?.where((h) => h.id == id).firstOrNull;

  Future<void> _perform(Habit habit, LibraryStatus status, _LibraryAction action) async {
    if (_busy.contains(habit.id)) return;
    final current = _fresh(habit.id);
    if (current == null || libraryStatus(current, currentDay()) != status) {
      _message(strings.quickCheckUnavailable);
      return;
    }
    if (action == _LibraryAction.edit) {
      FocusScope.of(context).unfocus();
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => AddHabitScreen(habit: current),
      ));
      return;
    }
    if (action == _LibraryAction.history) {
      FocusScope.of(context).unfocus();
      await Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => HabitStatsScreen(
          habitId: habit.id, heroTag: _tag(current, currentDay()), initialHabit: current,
        ),
      ));
      return;
    }

    setState(() => _busy.add(habit.id));
    try {
      if (action == _LibraryAction.archive) {
        final confirmed = await showDialog<bool>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(strings.libraryArchiveConfirm),
            content: Text('${habit.name}\n\n${strings.archiveHint}'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dialog, false), child: Text(strings.cancel)),
              FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(strings.archive)),
            ],
          ),
        );
        if (confirmed != true || !mounted) return;
      }

      // A second view or a sync can change the habit while a menu is open.
      // Recheck the status before calling the existing timer/reminder-aware
      // actions. Never apply a stale pause/archive to a different state.
      final fresh = _fresh(habit.id);
      if (fresh == null || libraryStatus(fresh, currentDay()) != status) {
        _message(strings.quickCheckUnavailable);
        return;
      }
      final actions = ref.read(habitActionsProvider);
      switch (action) {
        case _LibraryAction.pause:
          await actions.pause(habit.id);
        case _LibraryAction.resume:
          await actions.resume(habit.id);
        case _LibraryAction.archive:
          await actions.archive(habit.id);
        case _LibraryAction.restore:
          await actions.restore(habit.id);
        default:
          return;
      }
      if (!mounted) return;
      final result = switch (action) {
        _LibraryAction.pause => strings.paused,
        _LibraryAction.archive => strings.archived,
        _ => hasEndedBefore(fresh.endDate, currentDay()) ? strings.ended : strings.navigationActive,
      };
      EmberHaptics.selection(context);
      _message('${habit.name} · $result');
    } catch (_) {
      if (mounted) _message(strings.saveFailed);
    } finally {
      if (mounted) setState(() => _busy.remove(habit.id));
    }
  }

  Future<void> _reorder(List<int> visible, int from, int to) async {
    if (_reordering || _filtered || _sort != LibrarySort.saved || from == to) return;
    final persisted = ref.read(allHabitsProvider).valueOrNull;
    final next = persisted == null ? null : libraryReorder(
      persisted: persisted, visible: visible, oldIndex: from, newIndex: to, today: currentDay(),
    );
    if (next == null) {
      _message(strings.quickCheckUnavailable);
      return;
    }
    _reordering = true;
    try {
      await ref.read(habitActionsProvider).reorder(next);
      if (mounted) EmberHaptics.selection(context);
    } catch (_) {
      if (mounted) _message(strings.saveFailed);
    } finally {
      _reordering = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(dayStartProvider);
    final today = currentDay();
    final all = ref.watch(allHabitsProvider);
    final collection = all.valueOrNull ?? const <Habit>[];
    final projection = LibraryProjection(collection, today, query: _query, category: _category);
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
    final categoryLabel = _category == null ? strings.allCategories
        : _category == '' ? strings.uncategorized
        : projection.categories[_category] ?? _category!;
    String tabLabel(LibraryStatus status) => status == LibraryStatus.active && !widget.mainTab
        ? strings.reorder : status.label;

    return DefaultTabController(
      length: LibraryStatus.values.length,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.mainTab,
          title: Text(widget.mainTab ? strings.habits : strings.habitLibrary),
          actions: [
            IconButton(
              key: const Key('library-reminders'),
              tooltip: strings.reminderCenter,
              icon: const Icon(Icons.notifications_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const ReminderCenterScreen(),
              )),
            ),
          ],
          bottom: TabBar(
            onTap: (_) => FocusScope.of(context).unfocus(),
            isScrollable: _filtered || strings != AppLanguage.en || MediaQuery.sizeOf(context).width < 360 || scale > 1.28,
            labelPadding: const EdgeInsets.symmetric(horizontal: 4),
            tabs: [
              for (final status in LibraryStatus.values)
                Tab(
                  key: Key('library-tab-${status.name}'),
                  text: _filtered
                      ? '${tabLabel(status)} · ${projection.matches[status]!.length}'
                      : tabLabel(status),
                ),
            ],
          ),
        ),
        body: all.when(
          loading: () => const Center(child: LoadingState()),
          error: (_, __) => Center(child: LoadErrorState(onRetry: () => ref.invalidate(allHabitsProvider))),
          data: (_) => SafeArea(
            top: false,
            child: LayoutBuilder(builder: (context, viewport) => Column(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: viewport.maxHeight * .55),
                  child: SingleChildScrollView(
                    primary: false,
                    keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
                    child: Padding(
                  padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.sm, EmberSpace.page, EmberSpace.sm),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TextField(
                        key: const Key('library-search'),
                        controller: _search,
                        onChanged: (value) => setState(() => _query = value),
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        decoration: InputDecoration(
                          hintText: strings.librarySearch,
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty ? null : IconButton(
                            key: const Key('library-clear-search'),
                            tooltip: strings.settingsClearSearch,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: _clearSearch,
                          ),
                        ),
                      ),
                      const SizedBox(height: EmberSpace.sm),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final categoryButton = OutlinedButton(
                            key: const Key('library-category'),
                            onPressed: () => _chooseCategory(projection),
                            child: Row(
                              children: [
                                const Icon(Icons.folder_outlined, size: 18),
                                const SizedBox(width: EmberSpace.xs),
                                Expanded(child: Text(categoryLabel, maxLines: scale > 1.4 ? null : 1,
                                    overflow: scale > 1.4 ? TextOverflow.visible : TextOverflow.ellipsis)),
                                const Icon(Icons.expand_more_rounded, size: 18),
                              ],
                            ),
                          );
                          final sortButton = OutlinedButton(
                            key: const Key('library-sort'),
                            onPressed: _chooseSort,
                            child: Row(
                              children: [
                                const Icon(Icons.sort_rounded, size: 18),
                                const SizedBox(width: EmberSpace.xs),
                                Expanded(child: Text(_sort.label, maxLines: scale > 1.4 ? null : 1,
                                    overflow: scale > 1.4 ? TextOverflow.visible : TextOverflow.ellipsis)),
                                const Icon(Icons.expand_more_rounded, size: 18),
                              ],
                            ),
                          );
                          if (constraints.maxWidth < 300 || scale > 1.4) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [categoryButton, const SizedBox(height: EmberSpace.xs), sortButton],
                            );
                          }
                          return Row(children: [
                            Expanded(child: categoryButton),
                            const SizedBox(width: EmberSpace.sm),
                            Expanded(child: sortButton),
                          ]);
                        },
                      ),
                      if (_category != null)
                        Align(
                          alignment: Alignment.centerRight,
                          child: TextButton(
                            key: const Key('library-clear-filters'),
                            onPressed: _clearFilters,
                            child: Text(strings.clearFilters),
                          ),
                        ),
                    ],
                  ),
                ),
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      for (final status in LibraryStatus.values)
                        _LibraryList(
                          key: ValueKey(status),
                          status: status,
                          today: today,
                          items: projection.matches[status]!,
                          total: projection.all[status]!.length,
                          sort: _sort,
                          filtered: _filtered,
                          busy: _busy,
                          onAction: _perform,
                          onReorder: _reorder,
                        ),
                    ],
                  ),
                ),
              ],
            )),
          ),
        ),
      ),
    );
  }
}

HabitHeroTag _tag(Habit habit, DateTime today) => (
  habitId: habit.id,
  day: dayKey(hasEndedBefore(habit.endDate, today) ? habit.endDate! : today),
  origin: HabitHeroOrigin.library,
);

class _LibraryList extends ConsumerWidget {
  const _LibraryList({
    super.key,
    required this.status,
    required this.today,
    required this.items,
    required this.total,
    required this.sort,
    required this.filtered,
    required this.busy,
    required this.onAction,
    required this.onReorder,
  });

  final LibraryStatus status;
  final DateTime today;
  final List<Habit> items;
  final int total;
  final LibrarySort sort;
  final bool filtered;
  final Set<int> busy;
  final Future<void> Function(Habit, LibraryStatus, _LibraryAction) onAction;
  final Future<void> Function(List<int>, int, int) onReorder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final sorted = sortLibraryHabits(items, status, sort, stats: {
      if (sort.usesStats)
        for (final habit in items) habit.id: ref.watch(habitHistoryProvider(habit.id))?.stats,
    });
    final reorderable = status == LibraryStatus.active && !filtered && sort == LibrarySort.saved;
    final ids = sorted.map((h) => h.id).toList(growable: false);
    final empty = switch (status) {
      LibraryStatus.active => strings.navigationEmptyHabits,
      LibraryStatus.paused => strings.noPausedHabits,
      LibraryStatus.archived => strings.noArchivedHabits,
      LibraryStatus.ended => strings.noEndedHabits,
    };
    if (sorted.isEmpty) {
      return ListView(
        primary: false,
        key: PageStorageKey('library-empty-${status.name}'),
        padding: EmberSpace.pagePadding,
        children: [
          EmberEmptyState(
            icon: filtered && total > 0 ? Icons.search_off_rounded : Icons.checklist_rounded,
            title: filtered && total > 0 ? strings.noHabitsMatchTheseFilters : empty,
          ),
        ],
      );
    }

    Widget card(int index) {
      final habit = sorted[index];
      return Padding(
        key: ValueKey(habit.id),
        padding: const EdgeInsets.only(bottom: EmberSpace.md),
        child: _LibraryCard(
          habit: habit,
          status: status,
          today: today,
          dragIndex: reorderable ? index : null,
          moveUp: reorderable && index > 0 ? () => onReorder(ids, index, index - 1) : null,
          moveDown: reorderable && index < ids.length - 1 ? () => onReorder(ids, index, index + 1) : null,
          busy: busy.contains(habit.id),
          onAction: (action) => onAction(habit, status, action),
        ),
      );
    }

    final heading = Padding(
      padding: const EdgeInsets.only(top: EmberSpace.xs, bottom: EmberSpace.md),
      child: Semantics(
        liveRegion: true,
        child: Text(
          '${strings.libraryResults(sorted.length)}${status == LibraryStatus.active ? ' · ${reorderable ? strings.dragToChangeDashboardOrder : strings.libraryReorderDisabled}' : ''}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ),
    );
    return reorderable
        ? ReorderableListView.builder(
            key: const PageStorageKey('active-habits'),
            primary: false,
            header: heading,
            padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, 96),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            buildDefaultDragHandles: false,
            itemCount: sorted.length,
            onReorderItem: (from, to) => onReorder(ids, from, to),
            itemBuilder: (_, index) => card(index),
          )
        : ListView.builder(
            key: PageStorageKey('library-${status.name}'),
            primary: false,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, 96),
            itemCount: sorted.length + 1,
            itemBuilder: (_, index) => index == 0 ? heading : card(index - 1),
          );
  }
}

class _LibraryCard extends ConsumerWidget {
  const _LibraryCard({
    required this.habit,
    required this.status,
    required this.today,
    required this.dragIndex,
    required this.moveUp,
    required this.moveDown,
    required this.busy,
    required this.onAction,
  });

  final Habit habit;
  final LibraryStatus status;
  final DateTime today;
  final int? dragIndex;
  final VoidCallback? moveUp;
  final VoidCallback? moveDown;
  final bool busy;
  final ValueChanged<_LibraryAction> onAction;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(habitHistoryProvider(habit.id));
    final text = Theme.of(context).textTheme;
    final color = Color(habit.colorValue);
    final iconFill = Color.alphaBlend(color.withValues(alpha: .14), EmberColors.surface);
    final active = status == LibraryStatus.active;
    final dateFormat = DateFormat.yMMMd();
    final dateLabel = switch (status) {
      LibraryStatus.active => hasStartedBy(habit.createdAt, today) ? null : strings.startsOn(dateFormat.format(habit.createdAt)),
      LibraryStatus.paused => strings.libraryPausedOn(dateFormat.format(habit.pausedAt!)),
      LibraryStatus.archived => strings.libraryArchivedOn(dateFormat.format(habit.archivedAt!)),
      LibraryStatus.ended => strings.endedOn(dateFormat.format(habit.endDate!)),
    };
    final stats = history?.stats;
    final summary = active && history != null && hasStartedBy(habit.createdAt, today)
        ? HabitDaySummary(history, today, through: today) : null;
    final actions = <(_LibraryAction, IconData, String)>[
      (_LibraryAction.edit, Icons.edit_outlined, strings.editHabit),
      (_LibraryAction.history, Icons.insights_rounded, strings.statsHistory),
      if (status == LibraryStatus.active)
        (_LibraryAction.pause, Icons.pause_circle_outline, strings.pause),
      if (status == LibraryStatus.paused)
        (_LibraryAction.resume, Icons.play_circle_outline, strings.resume),
      if (status == LibraryStatus.archived)
        (_LibraryAction.restore, Icons.unarchive_outlined, strings.restore),
      if (status != LibraryStatus.archived)
        (_LibraryAction.archive, Icons.inventory_2_outlined, strings.archive),
      if (moveUp != null)
        (_LibraryAction.moveUp, Icons.arrow_upward_rounded, strings.libraryMoveUp),
      if (moveDown != null)
        (_LibraryAction.moveDown, Icons.arrow_downward_rounded, strings.libraryMoveDown),
    ];

    final (primary, primaryIcon, primaryLabel) = switch (status) {
      LibraryStatus.active => (_LibraryAction.history, Icons.insights_rounded, strings.statsHistory),
      LibraryStatus.paused => (_LibraryAction.resume, Icons.play_arrow_rounded, strings.resume),
      LibraryStatus.archived => (_LibraryAction.restore, Icons.unarchive_outlined, strings.restore),
      LibraryStatus.ended => (_LibraryAction.edit, Icons.edit_outlined, strings.editHabit),
    };

    return EmberSurface(
      key: Key('library-card-${habit.id}'),
      padding: const EdgeInsets.all(EmberSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: InkWell(
                  key: Key('library-open-${habit.id}'),
                  borderRadius: EmberRadius.controlBorder,
                  onTap: busy ? null : () => onAction(active ? _LibraryAction.edit : _LibraryAction.history),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: EmberSpace.xs),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 21,
                          backgroundColor: iconFill,
                          child: HabitSharedIcon(
                            tag: _tag(habit, today),
                            icon: habitIconFor(habit.iconKey),
                            color: emberReadableForeground(color, [iconFill], minimum: 3),
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: EmberSpace.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(habit.name, style: text.titleMedium),
                              if (habit.category.trim().isNotEmpty)
                                Text(habit.category.trim(), style: text.bodySmall),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (dragIndex != null)
                ReorderableDragStartListener(
                  index: dragIndex!,
                  enabled: !busy,
                  child: Tooltip(
                    message: strings.reorder,
                    child: SizedBox.square(
                      key: Key('library-drag-${habit.id}'),
                      dimension: 48,
                      child: Icon(Icons.drag_handle_rounded, color: EmberColors.textMuted),
                    ),
                  ),
                ),
              PopupMenuButton<_LibraryAction>(
                key: Key('library-menu-${habit.id}'),
                tooltip: strings.libraryActionsFor(habit.name),
                enabled: !busy,
                icon: const Icon(Icons.more_vert_rounded),
                onSelected: (action) {
                  if (action == _LibraryAction.moveUp) {
                    moveUp?.call();
                  } else if (action == _LibraryAction.moveDown) {
                    moveDown?.call();
                  } else {
                    onAction(action);
                  }
                },
                itemBuilder: (_) => [
                  for (final (action, icon, label) in actions)
                    PopupMenuItem(value: action, child: Row(
                      children: [
                        Icon(icon, size: 20),
                        const SizedBox(width: EmberSpace.sm),
                        Flexible(child: Text(label)),
                      ],
                    )),
                ],
              ),
            ],
          ),
          const SizedBox(height: EmberSpace.sm),
          Text((history?.schedule ?? scheduleForHabit(habit)).describe(), style: text.bodySmall),
          if (dateLabel != null) Text(dateLabel, style: text.bodySmall),
          if (summary != null)
            Text('${strings.today} · ${summary.status} · ${summary.progressLabel}',
                key: Key('library-day-${habit.id}'), style: text.bodyMedium),
          const SizedBox(height: EmberSpace.sm),
          if (stats != null && stats.totalPeriods > 0) ...[
            Wrap(
              spacing: EmberSpace.lg,
              runSpacing: EmberSpace.xs,
              children: [
                Text('${strings.currentStreak}: ${stats.currentStreak.longLabel}',
                    key: Key('library-streak-${habit.id}'), style: text.labelMedium),
                Text('${strings.libraryCompletionRate}: ${(stats.completionRate * 100).round()}%',
                    key: Key('library-completion-${habit.id}'), style: text.labelMedium),
              ],
            ),
            const SizedBox(height: EmberSpace.xs),
            InsightProgress(value: stats.completionRate, color: color, height: 5),
          ] else
            Text(history == null ? strings.libraryHistoryUnavailable : strings.libraryNoProgress,
                style: text.bodySmall),
          const SizedBox(height: EmberSpace.sm),
          TextButton.icon(
            key: Key('library-primary-${habit.id}'),
            onPressed: busy ? null : () => onAction(primary),
            icon: Icon(primaryIcon),
            label: Text(primaryLabel),
          ),
        ],
      ),
    );
  }
}

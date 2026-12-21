import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/habit_icons.dart';
import '../../core/habit_order.dart';
import '../../core/streak.dart';
import '../../data/providers.dart';
import '../../health/health_sync.dart';
import '../../theme/ember_theme.dart';
import '../../theme/interaction_controller.dart';
import '../common/ember_empty_state.dart';
import '../common/ember_surface.dart';
import '../../theme/ember_design.dart';
import '../add_habit/add_habit_screen.dart';
import '../notes/notes_screen.dart';
import '../review/review_screen.dart';
import '../recovery/recovery_screen.dart';
import 'up_next_fold.dart';
import '../common/text_dialogs.dart';
import '../common/ember_motion.dart';
import '../common/ember_navigation.dart';
import '../common/loading_state.dart';
import '../milestones/milestones_screen.dart';
import '../stats/insights_screen.dart';
import '../timer/running_timers_banner.dart';
import 'dashboard.dart';
import 'dashboard_preferences.dart';
import 'dashboard_customize_sheet.dart';
import 'dashboard_display.dart';
import 'habit_row_card.dart';
import 'daily_completion_banner.dart';
import 'dashboard_controls.dart';
import 'habit_details_sheet.dart';
import 'habit_log_feedback.dart';
import 'habit_tile.dart';
import 'home_day_overview.dart';
import 'quick_check_in_sheet.dart';

String _habitActionLabel(HabitView view) {
  if (view.habit.healthMetric != 0) return strings.refreshHabitHealth;
  if (view.habit.taskType == HabitTaskType.timed.index) return strings.logTimeFor(view.habit.name);
  if (view.isDone) return strings.undoCompletion;
  if (view.target <= 1) return strings.markComplete;
  return strings.addHabitProgress(view.habit.stepSize, view.habit.unitLabel.trim());
}

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  void _openAddHabit(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const AddHabitScreen()));
  }

  Future<void> _pickDay(BuildContext context, WidgetRef ref, DateTime selected) async {
    final now = currentDay();
    final picked = await showDatePicker(
      context: context,
      initialDate: selected,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      helpText: strings.reviewDayHint,
    );
    if (picked != null) ref.read(todayProvider.notifier).state = startOfDay(picked);
  }

  Future<void> _handleHabitTap(BuildContext context, WidgetRef ref, HabitView view, DateTime day) async {
    final actions = ref.read(habitActionsProvider);
    if (view.habit.healthMetric != 0) {
      // Filled in from Health Connect: tapping refreshes it instead of logging by hand.
      final changed = await ref.read(healthSyncProvider).syncNow();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(changed > 0 ? strings.updatedFromHealthConnect : strings.nothingNewInHealthConnect)),
      );
      return;
    }
    final previousAmount = view.countToday;
    // Capture the visible day's due set before logging, not after a stream
    // refresh or navigation to another date.
    final before = ref.read(habitViewsProvider).valueOrNull;
    final int nextAmount;
    final String message;
    if (view.habit.taskType != HabitTaskType.timed.index) {
      nextAmount = view.amountAfterTap;
      await actions.tap(view, day);
      final step = view.habit.stepSize;
      final unit = view.habit.unitLabel.trim();
      message = view.isDone
          ? strings.markedIncomplete(view.habit.name)
          : step > 1 || unit.isNotEmpty
              ? '${view.habit.name}: +$step${unit.isEmpty ? '' : ' $unit'}'
              : strings.habitLogged(view.habit.name);
    } else {
      final minutes = await showLogTimeDialog(
        context,
        habitName: view.habit.name,
        canClear: previousAmount > 0,
      );
      if (minutes == null || !context.mounted) return;
      if (minutes == clearLoggedTime) {
        nextAmount = 0;
        await actions.setTimedProgress(view, day, nextAmount);
        message = strings.timeCleared(view.habit.name);
      } else {
        nextAmount = previousAmount + minutes * 60;
        await actions.setTimedProgress(view, day, nextAmount);
        message = strings.minutesLogged(view.habit.name, minutes);
      }
    }
    if (!context.mounted) return;
    final reward = playHabitLogFeedback(
      context,
      ref,
      view: view,
      savedAmount: nextAmount,
      day: day,
      before: before,
    );
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        // Keep the existing undo action and show the reward even if the
        // person completed a card below the visible dashboard banner.
        content: reward
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(strings.dailyGoalsComplete, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(message),
                ],
              )
            : Text(message),
        action: SnackBarAction(
          label: strings.undo,
          onPressed: () async {
            await actions.setAmount(view, day, previousAmount);
            if (context.mounted) EmberHaptics.selection(context);
          },
        ),
      ),
    );
  }

  Future<void> _editDayNote(BuildContext context, WidgetRef ref, DateTime day) async {
    final actions = ref.read(habitActionsProvider);
    final existing = await actions.loadNote(day);
    if (!context.mounted) return;
    await showNoteDialog(
      context,
      title: strings.datedNote(DateFormat('d MMM yyyy').format(day)),
      initialText: existing ?? '',
      onSave: (draft) => actions.saveNoteIfUnchanged(day, existing ?? '', draft),
      hintText: strings.whatHappenedToday,
    );
  }

  bool _allDueDone(List<HabitView> views, DateTime day) {
    final due = views.where((view) => view.isDueOn(day)).toList();
    return due.isNotEmpty && due.every((view) => view.isDone);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final viewsAsync = ref.watch(habitViewsProvider);
    final selectedDay = ref.watch(todayProvider);
    final celebrationDay = ref.watch(dailyCelebrationDayProvider);
    final activeVacation = ref.watch(protectionsProvider).valueOrNull?.where((p) =>
        p.habitId == null && p.startsOn.compareTo(currentDayKey()) <= 0 &&
        p.endsOn.compareTo(currentDayKey()) >= 0).firstOrNull;
    final filter = ref.watch(dashboardFilterProvider);
    final grouped = ref.watch(groupRingsProvider) ?? true;
    final preferences = ref.watch(dashboardPreferencesProvider);
    final interaction = ref.watch(interactionPreferencesProvider);
    final completedExpanded = ref.watch(completedDashboardExpandedProvider);

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          key: const PageStorageKey('today-dashboard'),
          slivers: [
            SliverToBoxAdapter(
              child: _Header(
                day: selectedDay,
                views: viewsAsync.valueOrNull,
                showSummary: preferences.showSummary,
                onQuickCheck: interaction.reachableActions == ReachableActions.standard &&
                    viewsAsync.valueOrNull?.isNotEmpty == true
                    ? () => showQuickCheckIn(context, selectedDay, viewsAsync.valueOrNull!)
                    : null,
                onCustomize: () => showDashboardCustomizeSheet(context),
                onPickDay: () => _pickDay(context, ref, selectedDay),
                onToday: () => ref.read(todayProvider.notifier).state = currentDay(),
                onNote: () => _editDayNote(context, ref, selectedDay),
                onInsights: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => InsightsScreen(through: selectedDay, category: filter.category),
                )),
                onReview: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => ReviewScreen(initialDay: selectedDay),
                )),
                onNotes: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => NotesScreen(initialDay: selectedDay))),
              ),
            ),
            if (activeVacation != null && selectedDay == currentDay())
              SliverToBoxAdapter(
                child: ListTile(
                  leading: Icon(Icons.beach_access_rounded, color: EmberColors.glow),
                  title: Text(strings.vacationActive),
                  subtitle: Text(strings.through(DateFormat.yMMMd().format(DateTime.parse(activeVacation.endsOn)))),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                    builder: (_) => const MilestonesScreen(initialTab: 2),
                  )),
                ),
              ),
            const SliverToBoxAdapter(child: RunningTimersBanner()),
            ...viewsAsync.when<List<Widget>>(
              data: (views) {
                if (views.isEmpty) {
                  return [
                    _EmptyState(
                      // Habits only exist from their start date, so an empty
                      // past day doesn't mean the person has no habits.
                      pastDay: dayKey(selectedDay) != currentDayKey(),
                      showArrow: interaction.reachableActions != ReachableActions.left,
                      onAdd: () => _openAddHabit(context),
                      onToday: () => ref.read(todayProvider.notifier).state = currentDay(),
                    ),
                  ];
                }
                final dashboard = Dashboard(views, selectedDay, filter);
                final display = DashboardDisplay(dashboard, selectedDay, preferences, grouped: grouped);
                return [
                  SliverToBoxAdapter(
                    child: DailyCompletionBanner(
                      key: ValueKey(dayKey(selectedDay)),
                      visible: _allDueDone(views, selectedDay),
                      requested: celebrationDay == dayKey(selectedDay) &&
                          dayKey(selectedDay) == currentDayKey(),
                    ),
                  ),
                  SliverToBoxAdapter(child: DashboardControls(dashboard: dashboard)),
                  if (selectedDay == currentDay())
                    const SliverToBoxAdapter(child: HomeRecoveryPrompt()),
                  if (dashboard.visible.isEmpty)
                    const SliverToBoxAdapter(child: NoMatchingHabits())
                  else ...[
                    if (preferences.showUpNext && display.remaining.isNotEmpty)
                      SliverToBoxAdapter(
                        child: _UpNext(
                          views: display.remaining,
                          day: selectedDay,
                          onTap: (view) => _handleHabitTap(context, ref, view, selectedDay),
                          onDetails: (view) => showHabitDetails(
                            context, ref, view, selectedDay,
                            heroTag: (habitId: view.habit.id, day: dayKey(selectedDay), origin: HabitHeroOrigin.upNext),
                          ),
                          onReorder: (ids) => ref.read(habitActionsProvider).reorder(ids),
                        ),
                      ),
                    for (final section in display.sections) ...[
                      if (section.title != null)
                        SliverToBoxAdapter(
                          key: ValueKey('header:${section.key}'),
                          child: _CategoryHeader(label: section.title!, count: section.views.length),
                        ),
                      _buildHabitSection(context, ref, section, selectedDay, preferences, interaction.visibleHabitMenus),
                      if (section.title != null) const SliverToBoxAdapter(child: SizedBox(height: 24)),
                    ],
                    if (display.completed.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: EmberSpace.page, vertical: EmberSpace.sm),
                          child: ListTile(
                            key: const Key('dashboard-completed-toggle'),
                            shape: const RoundedRectangleBorder(borderRadius: EmberRadius.cardBorder),
                            tileColor: EmberColors.surface,
                            leading: Icon(Icons.check_circle_outline_rounded, color: EmberColors.accentText),
                            title: Text('${strings.completed} (${display.completed.length})'),
                            subtitle: Text(completedExpanded ? strings.habitListExpanded : strings.habitListCollapsed),
                            trailing: Icon(completedExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                            onTap: () => ref.read(completedDashboardExpandedProvider.notifier).state = !completedExpanded,
                          ),
                        ),
                      ),
                      if (completedExpanded)
                        _buildHabitSection(context, ref, DashboardSection('completed', null, display.completed), selectedDay, preferences, interaction.visibleHabitMenus),
                    ],
                  ],
                ];
              },
              loading: () => const [SliverFillRemaining(hasScrollBody: false, child: LoadingState())],
              error: (_, __) => [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: LoadErrorState(onRetry: () {
                    ref.invalidate(habitsProvider);
                    ref.invalidate(completionsProvider);
                    ref.invalidate(goalsProvider);
                    ref.invalidate(protectionsProvider);
                  }),
                ),
              ],
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 96)),
          ],
        ),
      ),
    );
  }

  Widget _buildHabitSection(BuildContext context, WidgetRef ref, DashboardSection section, DateTime day, DashboardPreferences preferences, bool showMenuButton) {
    final list = section.views;
    final dense = preferences.density == DashboardDensity.compact;
    final spacing = dense ? EmberSpace.sm : EmberSpace.md;
    final sectionKey = ValueKey((section.key, preferences.layout));
    if (preferences.layout != DashboardLayout.grid) {
      return SliverPadding(
        key: sectionKey,
        padding: const EdgeInsets.symmetric(horizontal: EmberSpace.page),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            (_, index) {
              final view = list[index];
              return Padding(
                key: ValueKey((view.habit.id, dayKey(day), view.target, view.habit.limitMode)),
                padding: EdgeInsets.only(bottom: index + 1 < list.length ? spacing : 0),
                child: HabitRowCard(
                  view: view,
                  day: day,
                  statusLabel: _habitStatusLabel(view, day),
                  actionLabel: _habitActionLabel(view),
                  detailed: preferences.layout == DashboardLayout.detailed,
                  showMenuButton: showMenuButton,
                  dense: dense,
                  heroTag: (habitId: view.habit.id, day: dayKey(day), origin: HabitHeroOrigin.grid),
                  onTap: () => _handleHabitTap(context, ref, view, day),
                  onLongPress: () => _openDetails(context, ref, view, day, shareIcon: true),
                ),
              );
            },
            childCount: list.length,
          ),
        ),
      );
    }
    const sidePadding = EmberSpace.page;
    return SliverLayoutBuilder(
      key: sectionKey,
      builder: (layoutContext, constraints) {
        final available = (constraints.crossAxisExtent - sidePadding * 2).clamp(0.0, double.infinity);
        // Keep readable text and a generous tap target at large text sizes,
        // even when that means showing just one card per row.
        final scale = MediaQuery.textScalerOf(layoutContext).scale(14) / 14;
        final minWidth = (dense && scale < 1.5 ? 84 : 112) * scale.clamp(1.0, 2.5);
        final columns = ((available + spacing) / (minWidth + spacing)).floor().clamp(1, 6);
        final tileWidth = (available - spacing * (columns - 1)) / columns;
        // Unlike a Wrap in a SliverToBoxAdapter, this creates only the
        // visible and nearby rows. Cards can still grow with large text.
        final rowCount = (list.length + columns - 1) ~/ columns;
        return SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: sidePadding),
          sliver: SliverList(
            delegate: SliverChildBuilderDelegate(
              (_, row) {
                final first = row * columns;
                final last = (first + columns).clamp(0, list.length);
                return Padding(
                  padding: EdgeInsets.only(bottom: row + 1 < rowCount ? spacing : 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (var index = first; index < last; index++) ...[
                        if (index > first) SizedBox(width: spacing),
                        _gridTile(context, ref, list[index], day, tileWidth, dense, showMenuButton),
                      ],
                    ],
                  ),
                );
              },
              childCount: rowCount,
            ),
          ),
        );
      },
    );
  }

  Widget _gridTile(BuildContext context, WidgetRef ref, HabitView view, DateTime day, double tileWidth, bool dense, bool showMenuButton) {
    return SizedBox(
      // A different viewed day, target or limit mode is a
      // fresh visual state, not a goal completion transition.
      key: ValueKey((view.habit.id, dayKey(day), view.target, view.habit.limitMode)),
      width: tileWidth,
      child: HabitTile(
        name: view.habit.name,
        dense: dense,
        icon: habitIconFor(view.habit.iconKey),
        color: Color(view.habit.colorValue),
        progress: view.progress,
        heroTag: (habitId: view.habit.id, day: dayKey(day), origin: HabitHeroOrigin.grid),
        celebrateCompletion: !view.habit.limitMode,
        showMenuButton: showMenuButton,
        announceProgress: !view.habit.limitMode && view.isDueOn(day),
        actionLabel: _habitActionLabel(view),
        statusLabel: _habitStatusLabel(view, day),
        streakLabel: view.streak.shortLabel,
        streakActive: view.streak.length > 0,
        atRisk: view.atRisk && !view.isDone,
        onTap: () => _handleHabitTap(context, ref, view, day),
        onLongPress: () => _openDetails(context, ref, view, day, shareIcon: view.progress < 1),
      ),
    );
  }

  String _habitStatusLabel(HabitView view, DateTime day) => view.isProtected
      ? strings.streakProtected
      : !view.isDueOn(day)
          ? strings.offDay
          : view.progressText ?? (view.isDone
              ? strings.completed
              : view.progress > 0
                  ? '${(view.progress * 100).round()}%'
                  : strings.toDo);

  void _openDetails(BuildContext context, WidgetRef ref, HabitView view, DateTime day, {required bool shareIcon}) {
    EmberHaptics.confirmation(context);
    showHabitDetails(
      context, ref, view, day,
      heroTag: shareIcon
          ? (habitId: view.habit.id, day: dayKey(day), origin: HabitHeroOrigin.grid)
          : null,
    );
  }
}

class _CategoryHeader extends StatelessWidget {
  const _CategoryHeader({required this.label, required this.count});
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
      child: Row(
        children: [
          Flexible(
            child: Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Text('$count', style: Theme.of(context).textTheme.labelMedium?.copyWith(color: EmberColors.textMuted)),
          const SizedBox(width: 12),
          Expanded(child: Divider(color: EmberColors.track)),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.day, required this.views, required this.showSummary, required this.onQuickCheck, required this.onCustomize, required this.onPickDay, required this.onToday, required this.onNote, required this.onNotes, required this.onInsights, required this.onReview});
  final DateTime day;
  final List<HabitView>? views;
  final bool showSummary;
  final VoidCallback? onQuickCheck;
  final VoidCallback onCustomize;
  final VoidCallback onPickDay;
  final VoidCallback onToday;
  final VoidCallback onNote;
  final VoidCallback onNotes;
  final VoidCallback onInsights;
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final due = views?.where((v) => v.isDueOn(day)).toList() ?? const <HabitView>[];
    final done = due.where((v) => v.isDone).length;
    final isToday = dayKey(day) == currentDayKey();
    final scale = MediaQuery.textScalerOf(context).scale(14) / 14;

    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset(
          'assets/branding/ember_arc_basic_dark.png',
          width: 26,
          height: 26,
          excludeFromSemantics: true,
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            'Ember Arc',
            style: textTheme.titleSmall?.copyWith(
              color: EmberColors.accentText,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      ],
    );
    final tools = Wrap(
      children: [
        if (onQuickCheck != null)
          IconButton(
            key: const Key('home-quick-check'),
            tooltip: strings.quickCheckIn,
            onPressed: onQuickCheck,
            icon: Icon(Icons.playlist_add_check_rounded, color: EmberColors.accentText),
          ),
        IconButton(
          key: const Key('dashboard-customize'),
          tooltip: strings.dashboardCustomize,
          onPressed: onCustomize,
          icon: const Icon(Icons.tune_rounded),
        ),
        IconButton(
          tooltip: strings.dailyNote,
          onPressed: onNote,
          icon: const Icon(Icons.note_alt_outlined),
        ),
      ],
    );
    // Only the date area opens the picker; adjacent actions have their own
    // independent targets rather than nested buttons inside the date target.
    final date = Semantics(
      button: true,
      label: MaterialLocalizations.of(context).formatFullDate(day),
      hint: strings.reviewDayHint,
      onTap: onPickDay,
      excludeSemantics: true,
      child: InkWell(
        key: const Key('home-date-picker'),
        borderRadius: EmberRadius.controlBorder,
        onTap: onPickDay,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isToday ? DateFormat('EEEE').format(day) : DateFormat('EEEE, d MMM').format(day),
                      style: textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                    ),
                    Text(
                      isToday ? DateFormat('d MMMM').format(day) : strings.pastDayEditYourHistory,
                      style: textTheme.bodyMedium?.copyWith(color: EmberColors.textMuted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 4),
              Icon(Icons.calendar_month_rounded, color: EmberColors.glow, size: 20),
            ],
          ),
        ),
      ),
    );
    final dayTools = Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!isToday) TextButton(onPressed: onToday, child: Text(strings.today)),
        IconButton(
          key: const Key('home-insights'),
          tooltip: strings.insights,
          onPressed: onInsights,
          icon: Icon(Icons.insights_rounded, color: EmberColors.glow),
        ),
        IconButton(
          key: const Key('home-review'),
          tooltip: strings.reviewTitle,
          onPressed: onReview,
          icon: const Icon(Icons.fact_check_outlined),
        ),
        IconButton(
          key: const Key('notes-button'),
          tooltip: strings.journalTitle,
          onPressed: onNotes,
          icon: Icon(Icons.sticky_note_2_outlined, color: EmberColors.textMuted),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.md, EmberSpace.page, EmberSpace.md),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < 350 || scale > 1.25;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (constraints.maxWidth < 280 || scale > 1.5) ...[
                brand,
                Align(alignment: Alignment.centerRight, child: tools),
              ] else
                Row(children: [Expanded(child: brand), tools]),
              const SizedBox(height: 10),
              if (stacked || (!isToday && constraints.maxWidth < 430)) ...[
                date,
                Align(alignment: Alignment.centerRight, child: dayTools),
              ] else
                Row(children: [Expanded(child: date), dayTools]),
              if (showSummary && (views?.isNotEmpty ?? false)) ...[
                const SizedBox(height: 10),
                HomeDayOverview(
                  key: ValueKey(dayKey(day)),
                  done: done,
                  total: due.length,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// With more habits than this, the list starts folded so the rings stay in view.
const upNextAutoCollapseAbove = 4;

class _UpNext extends ConsumerStatefulWidget {
  const _UpNext({required this.views, required this.day, required this.onTap, required this.onDetails, required this.onReorder});
  final List<HabitView> views;
  final DateTime day;
  final ValueChanged<HabitView> onTap;
  final ValueChanged<HabitView> onDetails;
  final ValueChanged<List<int>> onReorder;

  @override
  ConsumerState<_UpNext> createState() => _UpNextState();
}

class _UpNextState extends ConsumerState<_UpNext> {
  @override
  Widget build(BuildContext context) {
    final views = widget.views;
    final day = widget.day;
    final onTap = widget.onTap;
    final onDetails = widget.onDetails;
    final onReorder = widget.onReorder;
    // The person's saved choice wins; otherwise long lists start folded.
    final open = ref.watch(upNextFoldProvider) ?? views.length <= upNextAutoCollapseAbove;
    final ordered = [
      ...views.where((v) => v.isDueOn(day) && !v.isDone),
      ...views.where((v) => !v.isDueOn(day) || v.isDone),
    ];
    final pending = ordered.where((v) => v.isDueOn(day) && !v.isDone).length;
    void toggle() => ref.read(upNextFoldProvider.notifier).set(!open);
    return Padding(
      padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, EmberSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            button: true,
            label: '${strings.upNext}, ${strings.remaining(pending)}',
            value: open ? strings.habitListExpanded : strings.habitListCollapsed,
            onTap: toggle,
            excludeSemantics: true,
            child: InkWell(
              key: const Key('up-next-toggle'),
              borderRadius: BorderRadius.circular(8),
              onTap: toggle,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(strings.upNext, style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          letterSpacing: strings == AppLanguage.en ? 1.2 : 0,
                          fontWeight: FontWeight.w800,
                        )),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(strings.remaining(pending),
                          textAlign: TextAlign.end,
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(color: EmberColors.textMuted)),
                      ),
                      const SizedBox(width: 4),
                      AnimatedRotation(
                        turns: open ? 0.5 : 0,
                        duration: EmberMotion.duration(context, EmberMotion.standard),
                        curve: EmberMotion.curve,
                        child: Icon(Icons.expand_more_rounded, color: EmberColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          AnimatedSize(
            duration: EmberMotion.duration(context, EmberMotion.standard),
            curve: EmberMotion.curve,
            alignment: Alignment.topCenter,
            child: open ? _list(context, ordered, views, day, onTap, onDetails, onReorder) : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    List<HabitView> ordered,
    List<HabitView> views,
    DateTime day,
    ValueChanged<HabitView> onTap,
    ValueChanged<HabitView> onDetails,
    ValueChanged<List<int>> onReorder,
  ) {
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // A Material (not a coloured DecoratedBox) so the ListTiles can paint
          // their tap ripple instead of having it hidden behind the background.
          EmberSurface(
            padding: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: ordered.length,
              onReorderItem: (oldIndex, newIndex) {
                final moved = [...ordered];
                final item = moved.removeAt(oldIndex);
                moved.insert(newIndex, item);
                // Only reorder inside the dragged habit's own group, so the
                // pending-first display order never leaks into the saved order.
                final itemIsPending = item.isDueOn(day) && !item.isDone;
                bool isPending(HabitView v) => v.isDueOn(day) && !v.isDone;
                // Preserve the slots of hidden categories, statuses and dates.
                final active = ref.read(habitsProvider).valueOrNull;
                if (active == null) return;
                onReorder(
                  reorderWithinGroup(
                    persisted: active.map((h) => h.id).toList(),
                    displayedAfterMove: moved.map((v) => v.habit.id).toList(),
                    group: {
                      for (final v in views)
                        if (isPending(v) == itemIsPending) v.habit.id,
                    },
                  ),
                );
                EmberHaptics.selection(context);
              },
              itemBuilder: (context, index) {
                final view = ordered[index];
                final done = view.isDone;
                final due = view.isDueOn(day);
                return ListTile(
                  key: ValueKey(view.habit.id),
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: Color(view.habit.colorValue).withValues(alpha: .16),
                    // Keep the habit identity stable (the trailing check
                    // already communicates completion).
                    child: HabitSharedIcon(
                      tag: (habitId: view.habit.id, day: dayKey(day), origin: HabitHeroOrigin.upNext),
                      icon: habitIconFor(view.habit.iconKey),
                      size: 18,
                      color: emberReadableForeground(
                        Color(view.habit.colorValue),
                        [Color.alphaBlend(Color(view.habit.colorValue).withValues(alpha: .16), EmberColors.surface)],
                        minimum: 3,
                      ),
                    ),
                  ),
                  title: Text(
                    view.habit.name,
                    maxLines: MediaQuery.textScalerOf(context).scale(14) >= 21 ? null : 1,
                    overflow: MediaQuery.textScalerOf(context).scale(14) >= 21 ? TextOverflow.visible : TextOverflow.ellipsis,
                  ),
                  subtitle: Text(done ? strings.completed : view.isProtected ? strings.streakProtected
                      : due ? (view.progressText ?? strings.readyWhenYouAre) : view.schedule.describe(),
                      style: TextStyle(color: done ? EmberColors.glow : EmberColors.textMuted, fontSize: 12)),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: _habitActionLabel(view),
                        onPressed: due ? () => onTap(view) : null,
                        icon: Icon(done ? Icons.check_circle_rounded : Icons.circle_outlined,
                            color: done ? EmberColors.glow : EmberColors.textMuted),
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: Tooltip(
                          message: strings.reorder,
                          child: SizedBox.square(
                            dimension: 48,
                            child: Icon(Icons.drag_handle_rounded, color: EmberColors.textMuted),
                          ),
                        ),
                      ),
                    ],
                  ),
                  onTap: () => onDetails(view),
                );
              },
            ),
          ),
        ],
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.pastDay, required this.onAdd, required this.onToday, required this.showArrow});
  final bool pastDay;
  final bool showArrow;
  final VoidCallback onAdd;
  final VoidCallback onToday;
  @override
  Widget build(BuildContext context) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Stack(
        children: [
          Center(
            child: Padding(
              padding: const EdgeInsets.all(EmberSpace.xxl),
              child: EmberEmptyState(
                icon: Icons.local_fire_department_rounded,
                title: pastDay ? strings.noHabitsOnThisDay : strings.lightYourFirstEmber,
                message: pastDay ? strings.pastDayEmpty : strings.addFirstHabit,
                action: pastDay
                    ? FilledButton(onPressed: onToday, child: Text(strings.backToToday))
                    : FilledButton(onPressed: onAdd, child: Text(strings.addAHabit)),
                illustration: ExcludeSemantics(
                  child: Container(
                    key: const Key('empty-illustration'),
                    width: 112,
                    height: 112,
                    decoration: BoxDecoration(
                      color: EmberColors.surface,
                      border: Border.all(color: EmberColors.roles.divider),
                      borderRadius: BorderRadius.circular(EmberRadius.illustration),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Icon(Icons.local_fire_department_rounded, size: 60, color: EmberColors.accentText),
                        if (!pastDay)
                          Positioned(
                            right: 14,
                            bottom: 14,
                            child: Container(
                              width: 26,
                              height: 26,
                              decoration: BoxDecoration(color: EmberColors.ember, shape: BoxShape.circle),
                              child: Icon(Icons.add_rounded, size: 18, color: EmberColors.onEmber),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          if (showArrow && !pastDay && MediaQuery.sizeOf(context).height >= 700 && MediaQuery.textScalerOf(context).scale(16) <= 20)
            Positioned(
              right: 30,
              bottom: 96,
              child: IgnorePointer(
                child: CustomPaint(
                  key: const Key('empty-arrow'),
                  size: const Size(64, 72),
                  painter: _HintArrowPainter(EmberColors.textMuted),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A dashed curve with an arrow head, pointing down and right at the + button.
class _HintArrowPainter extends CustomPainter {
  _HintArrowPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const start = Offset(2, 2);
    final end = Offset(size.width - 6, size.height - 6);
    final path = Path()
      ..moveTo(start.dx, start.dy)
      ..quadraticBezierTo(size.width * .1, size.height * .85, end.dx - 4, end.dy);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 11) {
        canvas.drawPath(m.extractPath(d, (d + 6).clamp(0, m.length)), paint);
      }
    }
    final head = Path()
      ..moveTo(end.dx - 12, end.dy - 8)
      ..lineTo(end.dx, end.dy)
      ..lineTo(end.dx - 12, end.dy + 7);
    canvas.drawPath(head, paint..strokeJoin = StrokeJoin.round);
  }

  @override
  bool shouldRepaint(_HintArrowPainter old) => old.color != color;
}

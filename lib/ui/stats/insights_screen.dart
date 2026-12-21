import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../core/habit_icons.dart';
import '../../core/insights.dart';
import '../../core/review.dart';
import '../../core/streak.dart';
import '../../core/timer.dart';
import '../../data/database.dart';
import '../../data/insights.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_surface.dart';
import '../recovery/recovery_screen.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';
import '../milestones/milestones_screen.dart';
import '../review/review_screen.dart';
import 'activity_heatmap.dart';
import 'analytics_view.dart';
import 'insight_progress.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key, required this.through, this.habitId, this.category, this.mainTab = false});

  final DateTime through;
  final int? habitId;
  final String? category;
  final bool mainTab;

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  late int? _habitId = widget.habitId;
  late String? _category = widget.category;

  String _categoryName(String label) => label.isEmpty ? strings.uncategorized : label;

  void _select({int? habitId, String? category}) {
    setState(() {
      _habitId = habitId;
      _category = category;
    });
  }

  void _choose(InsightData data) {
    final categories = [
      ...data.categories.values,
      if (data.available.any((h) => h.category.isEmpty)) '',
    ];
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: EmberMotion.sheetStyle(context),
      useSafeArea: true,
      showDragHandle: true,
      backgroundColor: EmberColors.surfaceHigh,
      builder: (sheet) {
        Widget option(String label, IconData icon, {int? id, String? category}) {
          final selected = id == _habitId && category?.toLowerCase() == _category?.toLowerCase();
          return ListTile(
            leading: Icon(icon),
            title: Text(label),
            selected: selected,
            trailing: selected ? const Icon(Icons.check_rounded) : null,
            onTap: () {
              Navigator.pop(sheet);
              _select(habitId: id, category: category);
            },
          );
        }

        return SafeArea(
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              option(strings.allHabits, Icons.grid_view_rounded),
              if (data.categories.isNotEmpty) ...[
                _SectionTitle(strings.categories),
                for (final c in categories) option(_categoryName(c), Icons.folder_outlined, category: c),
              ],
              _SectionTitle(strings.habits),
              for (final h in data.available) option(h.name, habitIconFor(h.iconKey), id: h.id),
            ],
          ),
        );
      },
    );
  }

  void _showHelp() => showDialog<void>(
    context: context,
    builder: (dialog) => AlertDialog(
      scrollable: true,
      title: Text(strings.howInsightsWork),
      content: Text('${strings.insightsHelp}\n\n${strings.analysisHelp}'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog), child: Text(strings.close)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(insightsProvider(widget.through));
    final compact = MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(14) > 18;
    final useMenu = compact && widget.mainTab;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          bottom: TabBar(isScrollable: compact || strings != AppLanguage.en, tabs: [
            Tab(text: strings.weeklyOverview),
            Tab(key: const Key('analytics-tab'), text: strings.advancedAnalytics),
          ]),
          automaticallyImplyLeading: !widget.mainTab,
          title: Text(widget.mainTab ? strings.navigationProgress : strings.insights),
          actions: [
            IconButton(
              key: const Key('progress-review'),
              tooltip: strings.reviewTitle,
              icon: const Icon(Icons.fact_check_outlined),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ReviewScreen(initialDay: widget.through, initialMode: ReviewMode.weekly),
              )),
            ),
            if (widget.mainTab && !useMenu)
              IconButton(
                key: const Key('progress-recovery'),
                tooltip: strings.recoveryTitle,
                icon: const Icon(Icons.restart_alt_rounded),
                onPressed: () => openRecoveryScreen(context),
              ),
            if (widget.mainTab)
              IconButton(
                key: const Key('progress-milestones'),
                tooltip: strings.milestones,
                icon: Icon(Icons.emoji_events_outlined, color: EmberColors.glow),
                onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                  builder: (_) => const MilestonesScreen(),
                )),
              ),
            if (useMenu)
              PopupMenuButton<bool>(
                key: const Key('progress-more'),
                tooltip: strings.more,
                onSelected: (recovery) {
                  if (recovery) {
                    openRecoveryScreen(context);
                  } else {
                    _showHelp();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: true,
                    key: const Key('progress-recovery-menu'),
                    child: Text(strings.recoveryTitle),
                  ),
                  PopupMenuItem(
                    value: false,
                    child: Text(strings.howInsightsWork),
                  ),
                ],
              )
            else
              IconButton(
                tooltip: strings.howInsightsWork,
                icon: const Icon(Icons.info_outline_rounded),
                onPressed: _showHelp,
              ),
          ],
        ),
        body: SafeArea(
          child: TabBarView(children: [
            data.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (_, __) => Center(child: Text(strings.couldNotLoadHabitHistory)),
              data: _content,
            ),
            AnalyticsView(
              through: widget.through, habitId: _habitId, category: _category, onSelect: _select,
            ),
          ]),
        ),
      ),
    );
  }

  Widget _content(InsightData data) {
    if (data.available.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Text(strings.emptyInsights, textAlign: TextAlign.center),
        ),
      );
    }
    final habits = data.select(habitId: _habitId, category: _category);
    final single = _habitId == null ? null : habits.firstOrNull;
    final title = single?.name ?? (_category == null ? strings.allHabits : _categoryName(_category!));
    final report = data.reportFor(habits);
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: Column(
          children: [
            ListTile(
              key: const Key('insights-scope'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 22),
              leading: Icon(single == null ? Icons.filter_list_rounded : habitIconFor(single.iconKey),
                  color: EmberColors.glow),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text(strings.through(DateFormat.yMMMd().format(widget.through))),
              trailing: const Icon(Icons.expand_more_rounded),
              onTap: () => _choose(data),
            ),
            if (habits.isEmpty)
              TextButton(onPressed: () => _select(), child: Text(strings.showAllHabits))
            else
              Expanded(
                child: ListView(
                  key: PageStorageKey((_habitId, _category)),
                  padding: const EdgeInsets.fromLTRB(EmberSpace.lg, 0, EmberSpace.lg, EmberSpace.xxl),
                  children: [
                    _Panel(child: _WeekComparison(report, single)),
                    const SizedBox(height: EmberSpace.md),
                    _Panel(child: ActivityHeatmap(report: report, habits: habits)),
                    const SizedBox(height: EmberSpace.md),
                    _Panel(
                      child: single == null
                          ? _HabitBreakdown(report, habits, (habit) => _select(habitId: habit.id))
                          : _DailyBreakdown(report.recent, single),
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

class _Panel extends StatelessWidget {
  const _Panel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => EmberSurface(child: child);
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title);
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 4),
        child: Text(title, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: EmberColors.glow)),
      );
}

class _WeekComparison extends StatelessWidget {
  const _WeekComparison(this.report, this.habit);
  final InsightReport report;
  final Habit? habit;

  @override
  Widget build(BuildContext context) {
    final current = report.recent;
    final previous = report.previous;
    final change = report.change;
    final text = Theme.of(context).textTheme;
    final single = habit;
    final timed = single?.taskType == HabitTaskType.timed.index;
    final unit = single?.unitLabel.trim() ?? '';

    String dates(InsightWeek week) {
      final from = DateFormat(week.start.month == week.end.month ? 'd' : 'd MMM').format(week.start);
      return '$from–${DateFormat('d MMM').format(week.end)}';
    }

    Widget row(String label, String Function(InsightWeek week) value, {bool heading = false}) {
      final style = heading ? text.labelSmall?.copyWith(color: EmberColors.textMuted) : text.bodyMedium;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          children: [
            Expanded(flex: 4, child: Text(label, style: style)),
            for (final week in [current, previous])
              Expanded(
                flex: 3,
                child: Text(
                  heading || week.hasGoals ? value(week) : '—',
                  textAlign: TextAlign.end,
                  style: !heading && week == current ? text.titleSmall?.copyWith(color: EmberColors.glow) : style,
                ),
              ),
          ],
        ),
      );
    }

    final summary = change == null
        ? current.hasGoals ? strings.noEarlierGoalsToCompare : strings.noGoalsInTheLastDays
        : change == 0
            ? strings.sameNumberOfGoalsMet
            : strings.goalChange(change);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.weeklyComparison, style: text.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            if (change != null) ...[
              Icon(change > 0 ? Icons.trending_up_rounded : change < 0 ? Icons.trending_down_rounded : Icons.trending_flat_rounded,
                  color: EmberColors.glow),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text(summary, key: const Key('weekly-change'), style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          ],
        ),
        const SizedBox(height: 10),
        row(strings.weekComparison, dates, heading: true),
        Divider(color: EmberColors.track, height: 8),
        row(strings.goalsMet, (w) {
          final total = w.days.fold<int>(0, (sum, day) => sum + day.goals.length);
          return '${w.met} / $total';
        }),
        Row(
          children: [
            const Spacer(flex: 4),
            for (final week in [current, previous])
              Expanded(
                flex: 3,
                child: Padding(
                  padding: const EdgeInsets.only(left: EmberSpace.sm),
                  child: week.hasGoals
                      ? InsightProgress(
                          value: week.met / week.days.fold<int>(0, (sum, day) => sum + day.goals.length),
                          color: week == current ? EmberColors.ember : EmberColors.textMuted,
                          height: 6,
                        )
                      : const SizedBox(height: 6),
                ),
              ),
          ],
        ),
        if (single?.limitMode != true) row(strings.partialGoals, (w) => '${w.partial}'),
        row(strings.daysWithProgress, (w) => '${w.activeDays}'),
        if (single != null)
          row(timed ? strings.timeLogged : unit.isEmpty ? strings.totalLogged : strings.totalWithUnit(unit), (w) {
            final amount = w.amountFor(single.id);
            return timed ? formatClock(amount) : '$amount';
          }),
      ],
    );
  }
}

class _HabitBreakdown extends StatelessWidget {
  const _HabitBreakdown(this.report, this.habits, this.onSelect);
  final InsightReport report;
  final List<Habit> habits;
  final ValueChanged<Habit> onSelect;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.byHabit, style: text.titleMedium),
        Text(strings.goalComparison, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
        const SizedBox(height: 8),
        for (final h in habits)
          ListTile(
            key: Key('insight-habit-${h.id}'),
            contentPadding: EdgeInsets.zero,
            leading: Icon(habitIconFor(h.iconKey), color: Color(h.colorValue)),
            title: Text(h.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('${report.previous.metFor(h.id) ?? '—'}  →  ${report.recent.metFor(h.id) ?? '—'}',
                    style: text.titleMedium),
                Icon(Icons.chevron_right_rounded, color: EmberColors.textMuted),
              ],
            ),
            onTap: () => onSelect(h),
          ),
      ],
    );
  }
}

class _DailyBreakdown extends StatelessWidget {
  const _DailyBreakdown(this.week, this.habit);
  final InsightWeek week;
  final Habit habit;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.lastDays, style: Theme.of(context).textTheme.titleMedium),
          for (final day in week.days.reversed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Expanded(child: Text(DateFormat('EEE d MMM').format(day.date))),
                  const SizedBox(width: 10),
                  Flexible(child: Text(goalLabel(day.goals[habit.id], habit), textAlign: TextAlign.end)),
                ],
              ),
            ),
        ],
      );
}

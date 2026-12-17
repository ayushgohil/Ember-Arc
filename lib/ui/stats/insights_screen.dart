import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/habit_icons.dart';
import '../../core/insights.dart';
import '../../core/streak.dart';
import '../../core/timer.dart';
import '../../data/database.dart';
import '../../data/insights.dart';
import '../../theme/ember_theme.dart';
import 'activity_heatmap.dart';

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key, required this.through, this.habitId, this.category});

  final DateTime through;
  final int? habitId;
  final String? category;

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  late int? _habitId = widget.habitId;
  late String? _category = widget.category;

  String _categoryName(String label) => label.isEmpty ? 'Uncategorized' : label;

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
              option('All habits', Icons.grid_view_rounded),
              if (data.categories.isNotEmpty) ...[
                const _SectionTitle('Categories'),
                for (final c in categories) option(_categoryName(c), Icons.folder_outlined, category: c),
              ],
              const _SectionTitle('Habits'),
              for (final h in data.available) option(h.name, habitIconFor(h.iconKey), id: h.id),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(insightsProvider(widget.through));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Insights'),
        actions: [
          IconButton(
            tooltip: 'How insights work',
            icon: const Icon(Icons.info_outline_rounded),
            onPressed: () => showDialog<void>(
              context: context,
              builder: (dialog) => AlertDialog(
                scrollable: true,
                title: const Text('How insights work'),
                content: const Text(
                  'A habit can meet its daily goal once per day. Partial logs add colour to the heatmap. '
                  'Staying within a limit counts, including days with no time used. '
                  'The brightest shade marks the most progress in the selected view.\n\n'
                  'Each day uses the goal and schedule in effect then. For flexible schedules, '
                  'each day you log counts toward activity. Weekly and monthly streaks still use their own quotas.\n\n'
                  'The view excludes paused and archived habits. Ended habits count through their final day. '
                  'A dash means there were no eligible goals for that period.',
                ),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Close')),
                ],
              ),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: data.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => const Center(child: Text('Could not load habit history.')),
          data: _content,
        ),
      ),
    );
  }

  Widget _content(InsightData data) {
    if (data.available.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(28),
          child: Text('No habits in this period. Insights appear once a habit starts.', textAlign: TextAlign.center),
        ),
      );
    }
    final habits = data.select(habitId: _habitId, category: _category);
    final single = _habitId == null ? null : habits.firstOrNull;
    final title = single?.name ?? (_category == null ? 'All habits' : _categoryName(_category!));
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
              subtitle: Text('Through ${DateFormat.yMMMd().format(widget.through)}'),
              trailing: const Icon(Icons.expand_more_rounded),
              onTap: () => _choose(data),
            ),
            if (habits.isEmpty)
              TextButton(onPressed: () => _select(), child: const Text('Show all habits'))
            else
              Expanded(
                child: ListView(
                  key: ValueKey((_habitId, _category)),
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  children: [
                    _Panel(child: _WeekComparison(report, single)),
                    const SizedBox(height: 14),
                    _Panel(child: ActivityHeatmap(report: report, habits: habits)),
                    const SizedBox(height: 14),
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
  Widget build(BuildContext context) => Material(
        color: EmberColors.surface,
        borderRadius: BorderRadius.circular(20),
        child: Padding(padding: const EdgeInsets.all(16), child: child),
      );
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
        ? current.hasGoals ? 'No earlier goals to compare' : 'No goals in the last 7 days'
        : change == 0
            ? 'Same number of goals met'
            : '${change.abs()} ${change > 0 ? 'more' : 'fewer'} ${change.abs() == 1 ? 'goal' : 'goals'} met';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Weekly comparison', style: text.titleMedium),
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
        row('Last 7 vs prior 7', dates, heading: true),
        Divider(color: EmberColors.track, height: 8),
        row('Goals met', (w) => '${w.met}'),
        if (single?.limitMode != true) row('Partial goals', (w) => '${w.partial}'),
        row('Days with progress', (w) => '${w.activeDays}'),
        if (single != null)
          row(timed ? 'Time logged' : unit.isEmpty ? 'Total logged' : 'Total ($unit)', (w) {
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
        Text('By habit', style: text.titleMedium),
        Text('Days meeting the goal · Previous 7 → Latest 7', style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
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
          Text('Last 7 days', style: Theme.of(context).textTheme.titleMedium),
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

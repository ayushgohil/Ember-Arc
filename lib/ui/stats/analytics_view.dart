import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/analytics.dart';
import '../../core/day.dart';
import '../../core/habit_category.dart';
import '../../core/habit_icons.dart';
import '../../data/analytics.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_surface.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';
import '../common/loading_state.dart';
import 'bar_chart.dart';
import 'insight_progress.dart';

typedef SelectAnalyticsScope = void Function({int? habitId, String? category});

/// Date selection is retained while switching back to the weekly overview.
class AnalyticsView extends ConsumerStatefulWidget {
  const AnalyticsView({
    super.key, required this.through, required this.habitId, required this.category, required this.onSelect,
  });

  final DateTime through;
  final int? habitId;
  final String? category;
  final SelectAnalyticsScope onSelect;

  @override
  ConsumerState<AnalyticsView> createState() => _AnalyticsViewState();
}

class _AnalyticsViewState extends ConsumerState<AnalyticsView> with AutomaticKeepAliveClientMixin {
  static const _maxRangeDays = 3660;
  late AnalyticsRange _range = AnalyticsRange.ending(widget.through, 30);
  int? _preset = 30;
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _select({int? habitId, String? category}) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    widget.onSelect(habitId: habitId, category: category);
  }

  @override
  bool get wantKeepAlive => true;

  void _choosePreset(int days) {
    setState(() {
      _preset = days;
      _range = AnalyticsRange.ending(widget.through, days);
    });
  }

  Future<void> _chooseDates(AnalyticsData data) async {
    final last = startOfDay(widget.through);
    var first = addDays(last, -_maxRangeDays);
    for (final habit in data.habits) {
      final start = startOfDay(habit.createdAt);
      if (start.isBefore(first)) first = start;
    }
    final picked = await showDateRangePicker(
      context: context,
      firstDate: first,
      lastDate: last,
      initialDateRange: DateTimeRange(start: _range.start, end: _range.end),
      helpText: strings.analysisCustom,
    );
    if (!mounted || picked == null) return;
    final range = AnalyticsRange(picked.start, picked.end);
    if (range.length > _maxRangeDays) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.analysisRangeLimit)));
      return;
    }
    setState(() {
      _preset = null;
      _range = range;
    });
  }

  String _categoryName(String label) => label.isEmpty ? strings.uncategorized : label;
  String _dates(AnalyticsRange range) =>
      '${DateFormat.yMMMd().format(range.start)} – ${DateFormat.yMMMd().format(range.end)}';

  void _chooseScope(List<Habit> habits) {
    final categories = categoryNames(habits.map((h) => h.category));
    if (habits.any((h) => categoryKey(h.category).isEmpty)) categories[''] = '';
    showModalBottomSheet<void>(
      context: context,
      sheetAnimationStyle: EmberMotion.sheetStyle(context),
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) {
        Widget option(String name, IconData icon, {int? id, String? category}) {
          final selected = id == widget.habitId &&
              (category == null ? widget.category == null
                  : widget.category != null && categoryKey(category) == categoryKey(widget.category!));
          return ListTile(
            leading: Icon(icon),
            title: Text(name),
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
              if (categories.isNotEmpty) ...[
                ListTile(title: Text(strings.categories)),
                for (final label in categories.values) option(_categoryName(label), Icons.folder_outlined, category: label),
              ],
              ListTile(title: Text(strings.habits)),
              for (final habit in habits) option(habit.name, habitIconFor(habit.iconKey), id: habit.id),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final data = ref.watch(analyticsDataProvider);
    return data.when(
      loading: () => const LoadingState(),
      error: (_, __) => LoadErrorState(onRetry: () {
        ref.invalidate(allHabitsProvider);
        ref.invalidate(goalsProvider);
        ref.invalidate(completionsProvider);
        ref.invalidate(protectionsProvider);
      }),
      data: _content,
    );
  }

  Widget _content(AnalyticsData data) {
    final available = data.available(_range);
    final selected = data.select(_range, habitId: widget.habitId, category: widget.category);
    final title = widget.habitId != null
        ? data.habits.where((h) => h.id == widget.habitId).firstOrNull?.name ?? strings.habit
        : widget.category == null ? strings.allHabits : _categoryName(widget.category!);
    final report = data.reportFor(_range, selected, currentDay());
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620),
        child: ListView(
          key: const PageStorageKey('analytics-scroll'),
          controller: _scroll,
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            ListTile(
              key: const Key('analytics-scope'),
              contentPadding: const EdgeInsets.symmetric(horizontal: 6),
              leading: Icon(Icons.filter_list_rounded, color: EmberColors.glow),
              title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
              trailing: const Icon(Icons.expand_more_rounded),
              onTap: () => _chooseScope(available),
            ),
            Text(strings.analysisRange, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final days in [7, 30, 90, 365])
                  ChoiceChip(
                    key: Key('analytics-range-$days'),
                    label: Text(strings.analysisDays(days)),
                    selected: _preset == days,
                    onSelected: (_) => _choosePreset(days),
                  ),
                ChoiceChip(
                  key: const Key('analytics-custom'),
                  label: Text(strings.analysisCustom),
                  selected: _preset == null,
                  onSelected: (_) => _chooseDates(data),
                ),
              ],
            ),
            const SizedBox(height: 5),
            Text(_dates(_range), key: const Key('analytics-dates'), style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: EmberSpace.md),
            if (selected.isEmpty)
              _AnalyticsPanel(child: Column(
                children: [
                  Text(strings.analysisNoHabit, textAlign: TextAlign.center),
                  if (widget.habitId != null || widget.category != null)
                    TextButton(onPressed: () => _select(), child: Text(strings.showAllHabits)),
                ],
              ))
            else ...[
              _AnalyticsPanel(child: _ScoreCard(report.summary())),
              const SizedBox(height: EmberSpace.md),
              _AnalyticsPanel(child: _TrendCard(report.summary(), _dates(_range.previous))),
              const SizedBox(height: EmberSpace.md),
              _AnalyticsPanel(child: _PersonalCard(report.summary())),
              const SizedBox(height: EmberSpace.md),
              _AnalyticsPanel(child: _WeekdaysCard(report, key: ValueKey((widget.habitId, widget.category)))),
              const SizedBox(height: EmberSpace.md),
              _AnalyticsPanel(child: _MonthsCard(report)),
              if (widget.habitId == null) ...[
                const SizedBox(height: EmberSpace.md),
                _AnalyticsPanel(child: _HabitsCard(report, selected, _select)),
                if (widget.category == null) ...[
                  const SizedBox(height: EmberSpace.md),
                  _AnalyticsPanel(child: _CategoriesCard(report, selected, _select)),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _AnalyticsPanel extends StatelessWidget {
  const _AnalyticsPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => EmberSurface(child: child);
}

String _percent(AnalyticsTotals totals) => totals.percent == null ? '—' : '${totals.percent}%';
String _trend(AnalyticsSummary summary) {
  final points = summary.changePoints;
  if (points == null) return strings.analysisNoComparison;
  return points == 0 ? strings.analysisSteady : strings.analysisPoints(points);
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard(this.summary);
  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final totals = summary.current;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.analysisConsistency, style: text.titleMedium),
        Text(_percent(totals), key: const Key('analytics-score'),
            style: text.displaySmall?.copyWith(color: EmberColors.glow, fontWeight: FontWeight.w800)),
        Text(totals.total == 0 ? strings.analysisNoPeriods : strings.analysisCompleted(totals.completed, totals.total)),
        if (totals.rate != null) ...[
          const SizedBox(height: 10),
          InsightProgress(
            value: totals.rate!,
            partial: totals.partial / totals.total,
            height: 12,
            semanticLabel: strings.analysisConsistency,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 8,
            children: [
              _OutcomeLegend(totals.completed, strings.analysisMet, EmberColors.roles.primary),
              _OutcomeLegend(totals.partial, strings.analysisPartial, InsightProgress.partialColor(EmberColors.roles.primary)),
              _OutcomeLegend(totals.missed, strings.analysisMissed, EmberColors.track),
            ],
          ),
        ],
        const SizedBox(height: 10),
        Text(strings.analysisScoreHint, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
        Text(strings.analysisClosedHint, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
      ],
    );
  }
}

class _OutcomeLegend extends StatelessWidget {
  const _OutcomeLegend(this.count, this.label, this.color);
  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: EmberColors.textMuted.withValues(alpha: .45)),
        ),
      ),
      const SizedBox(width: EmberSpace.xs),
      Flexible(child: Text('$count · $label')),
    ],
  );
}

class _TrendCard extends StatelessWidget {
  const _TrendCard(this.summary, this.previousDates);
  final AnalyticsSummary summary;
  final String previousDates;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final points = summary.changePoints;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.analysisTrend, style: text.titleMedium),
        const SizedBox(height: 8),
        Row(
          children: [
            if (points != null) ...[
              Icon(points > 0 ? Icons.trending_up_rounded : points < 0 ? Icons.trending_down_rounded : Icons.trending_flat_rounded,
                color: EmberColors.glow),
              const SizedBox(width: 8),
            ],
            Expanded(child: Text(_trend(summary), key: const Key('analytics-trend'), style: text.titleLarge)),
          ],
        ),
        const SizedBox(height: 8),
        _RateRow(strings.analysisCurrent, summary.comparableCurrent),
        _RateRow(strings.analysisPrevious, summary.comparablePrevious),
        Text(previousDates, style: text.bodySmall),
        const SizedBox(height: 8),
        Text(strings.analysisTrendHint, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
      ],
    );
  }
}

class _PersonalCard extends StatelessWidget {
  const _PersonalCard(this.summary);
  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final suggestion = switch (suggestionFor(summary)) {
      InsightSuggestion.moreHistory => strings.analysisMoreHistory,
      InsightSuggestion.improving => strings.analysisImprovingTip,
      InsightSuggestion.declining => strings.analysisDecliningTip,
      InsightSuggestion.finishPartial => strings.analysisPartialTip,
      InsightSuggestion.reviewGoal => strings.analysisReviewTip,
      InsightSuggestion.steady => strings.analysisSteadyTip,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.analysisPersonal, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text(suggestion, key: const Key('analytics-suggestion')),
      ],
    );
  }
}

class _RateRow extends StatelessWidget {
  const _RateRow(this.label, this.totals, {this.showOutcomes = false});
  final String label;
  final AnalyticsTotals totals;
  final bool showOutcomes;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 8),
            Text(_percent(totals), style: Theme.of(context).textTheme.titleSmall),
          ],
        ),
        if (totals.rate != null) ...[
          const SizedBox(height: 4),
          InsightProgress(
            value: totals.rate!,
            partial: showOutcomes ? totals.partial / totals.total : 0,
            semanticLabel: label,
          ),
          Text(strings.analysisCompleted(totals.completed, totals.total), style: Theme.of(context).textTheme.bodySmall),
        ],
      ],
    ),
  );
}

class _WeekdaysCard extends StatelessWidget {
  const _WeekdaysCard(this.report, {super.key});
  final AnalyticsReport report;

  String _day(int weekday) => DateFormat.EEEE().format(DateTime(2024, 1, weekday));

  String _detail(int weekday, AnalyticsTotals totals) {
    final detail = totals.total == 0
        ? strings.analysisNoPeriods
        : '${_percent(totals)} · ${strings.analysisCompleted(totals.completed, totals.total)}';
    return '${_day(weekday)} · $detail';
  }

  @override
  Widget build(BuildContext context) {
    final weekdays = report.weekdays;
    final best = report.bestWeekdays(weekdays);
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.analysisWeekdays, style: text.titleMedium),
        const SizedBox(height: 6),
        Text(best.isEmpty ? strings.analysisNoBestDay : strings.analysisBestDays(best.map(_day).join(', '))),
        const SizedBox(height: 8),
        if (weekdays.any((day) => day.total > 0))
          EmberBarChart(
            key: const Key('analytics-weekday-chart'),
            values: [for (final day in weekdays) day.rate ?? 0],
            labels: [for (var i = 1; i <= weekdays.length; i++) DateFormat.E().format(DateTime(2024, 1, i))],
            available: [for (final day in weekdays) day.total > 0],
            maxValue: 1,
            color: EmberColors.ember,
            axisTop: '100%',
            axisMid: '50%',
            valueTexts: [for (final day in weekdays) _percent(day)],
            tooltips: [
              for (var i = 0; i < weekdays.length; i++)
                _detail(i + 1, weekdays[i]),
            ],
            seriesId: (report.range.start, report.range.end),
            emptyLabel: strings.chartInteractionHint,
            highlightLast: false,
          ),
        Text(strings.analysisWeekdayHint, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
      ],
    );
  }
}

class _MonthsCard extends StatelessWidget {
  const _MonthsCard(this.report);
  final AnalyticsReport report;

  @override
  Widget build(BuildContext context) {
    final months = report.months;
    final text = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.analysisMonthly, style: text.titleMedium),
        Text(strings.analysisMonthHint, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
        const SizedBox(height: 8),
        if (months.isEmpty) Text(strings.analysisNoPeriods),
        for (final month in months.entries) ...[
          _RateRow(DateFormat.yMMM().format(month.key), month.value, showOutcomes: true),
          Text(strings.analysisMonthCounts(month.value.completed, month.value.partial, month.value.missed),
              style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _HabitsCard extends StatelessWidget {
  const _HabitsCard(this.report, this.habits, this.onSelect);
  final AnalyticsReport report;
  final List<Habit> habits;
  final SelectAnalyticsScope onSelect;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(strings.byHabit, style: Theme.of(context).textTheme.titleMedium),
      for (final habit in habits)
        _BreakdownTile(
          key: Key('analytics-habit-${habit.id}'),
          name: habit.name,
          icon: habitIconFor(habit.iconKey),
          color: Color(habit.colorValue),
          summary: report.summary([habit.id]),
          onTap: () => onSelect(habitId: habit.id),
        ),
    ],
  );
}

class _CategoriesCard extends StatelessWidget {
  const _CategoriesCard(this.report, this.habits, this.onSelect);
  final AnalyticsReport report;
  final List<Habit> habits;
  final SelectAnalyticsScope onSelect;

  @override
  Widget build(BuildContext context) {
    final labels = categoryNames(habits.map((h) => h.category));
    if (habits.any((h) => categoryKey(h.category).isEmpty)) labels[''] = '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.analysisByCategory, style: Theme.of(context).textTheme.titleMedium),
        for (final entry in labels.entries)
          _BreakdownTile(
            key: Key('analytics-category-${entry.key}'),
            name: entry.value.isEmpty ? strings.uncategorized : entry.value,
            icon: Icons.folder_outlined,
            color: EmberColors.glow,
            summary: report.summary(habits.where((h) => categoryKey(h.category) == entry.key).map((h) => h.id)),
            onTap: () => onSelect(category: entry.value),
          ),
      ],
    );
  }
}

class _BreakdownTile extends StatelessWidget {
  const _BreakdownTile({super.key, required this.name, required this.icon, required this.color, required this.summary, required this.onTap});
  final String name;
  final IconData icon;
  final Color color;
  final AnalyticsSummary summary;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    contentPadding: EdgeInsets.zero,
    leading: Icon(icon, color: color),
    title: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis),
    subtitle: Text('${strings.analysisCompleted(summary.current.completed, summary.current.total)}\n${_trend(summary)}'),
    trailing: Text(_percent(summary.current), style: Theme.of(context).textTheme.titleMedium),
    onTap: onTap,
  );
}

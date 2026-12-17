import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/goals.dart';
import '../../core/habit_icons.dart';
import '../../core/streak.dart';
import '../../data/database.dart';
import '../../data/milestones.dart';
import '../../data/providers.dart';
import '../../theme/ember_theme.dart';

part 'time_off.dart';

String _date(String key) => DateFormat.yMMMd().format(parseDayKey(key));

class MilestonesScreen extends ConsumerWidget {
  const MilestonesScreen({super.key, this.initialTab = 0});
  final int initialTab;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(milestonesProvider);
    return DefaultTabController(
      initialIndex: initialTab,
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Milestones'),
          bottom: const TabBar(
            labelPadding: EdgeInsets.symmetric(horizontal: 3),
            tabs: [Tab(text: 'Badges'), Tab(text: 'Challenges'), Tab(text: 'Time off')],
          ),
        ),
        body: SafeArea(
          child: state.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => const Center(child: Text('Could not load milestones.')),
            data: (data) => TabBarView(
              children: [
                _Badges(data),
                _Challenges(data, ref.read(databaseProvider)),
                _TimeOff(data, ref.read(databaseProvider)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Badges extends StatelessWidget {
  const _Badges(this.data);
  final Milestones data;

  static const _icons = [
    Icons.local_fire_department_rounded, Icons.apps_rounded, Icons.star_rounded,
    Icons.bolt_rounded, Icons.emoji_events_rounded, Icons.workspace_premium_rounded,
  ];

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final badges = data.achievements;
    final unlocked = badges.where((b) => b.unlocked).length;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.emoji_events_rounded, size: 36, color: EmberColors.glow),
              const SizedBox(height: 10),
              Text('$unlocked of ${badges.length} badges earned', style: text.headlineSmall),
              const SizedBox(height: 12),
              _Progress(unlocked, badges.length),
              const SizedBox(height: 12),
              Text('Badges reflect your saved history. Editing a log can change your progress.',
                  style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
            ],
          ),
        ),
        for (final (index, badge) in badges.indexed)
          _Card(
            child: Row(
              children: [
                CircleAvatar(
                  backgroundColor: badge.unlocked ? EmberColors.ember : EmberColors.surfaceHigh,
                  child: Icon(_icons[index], color: badge.unlocked ? EmberColors.onEmber : EmberColors.textMuted),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(badge.name, style: text.titleMedium),
                      Text(badge.description, style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
                      if (!badge.unlocked) ...[
                        const SizedBox(height: 8),
                        _Progress(badge.count, badge.target),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                if (badge.unlocked)
                  Icon(Icons.check_circle_rounded, semanticLabel: 'Earned', color: EmberColors.glow)
                else
                  Text('${badge.count}/${badge.target}', style: text.labelMedium),
              ],
            ),
          ),
      ],
    );
  }
}

class _Challenges extends StatelessWidget {
  const _Challenges(this.data, this.db);
  final Milestones data;
  final AppDatabase db;

  Future<void> _start(BuildContext context) async {
    final habit = await _pickHabit(context, data.eligible);
    if (habit == null || !context.mounted) return;
    var target = 7;
    final chosen = await showDialog<int>(
      context: context,
      builder: (dialog) => StatefulBuilder(builder: (context, update) => AlertDialog(
        scrollable: true,
        title: Text(habit.name),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('How many days do you want to meet your goal?'),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                for (final n in [3, 7, 14, 30])
                  ChoiceChip(
                    label: Text('$n days'),
                    selected: n == target,
                    showCheckmark: false,
                    onSelected: (_) => update(() => target = n),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            const Text('Starts today. The days can be separate. A freeze never adds a win.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialog, target), child: const Text('Start challenge')),
        ],
      )),
    );
    if (chosen != null && context.mounted) {
      await _save(context, () => db.startChallenge(habit.id, chosen));
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        if (data.eligible.isNotEmpty)
          FilledButton.icon(
            icon: const Icon(Icons.add_rounded),
            label: const Text('New challenge'),
            onPressed: () => _start(context),
          )
        else
          Text(data.active.isEmpty
              ? 'Add or resume a habit to start a challenge.'
              : 'One challenge per habit. Start another the day after finishing.'),
        const SizedBox(height: 16),
        if (data.progress.isEmpty)
          const _Card(child: Text('Choose a habit and reach its goal on 3, 7, 14 or 30 days. There is no deadline.')),
        for (final result in data.progress)
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(result.complete ? Icons.emoji_events_rounded : habitIconFor(result.habit.iconKey),
                        color: EmberColors.glow),
                    const SizedBox(width: 10),
                    Expanded(child: Text(result.habit.name, style: text.titleMedium)),
                    if (!result.complete)
                      IconButton(
                        tooltip: 'Cancel challenge',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () async {
                          final ok = await _confirm(context, 'Cancel challenge?',
                              'Your habit, streak and logs will stay intact.', 'Cancel challenge');
                          if (ok && context.mounted) {
                            await _save(context, () => db.cancelChallenge(result.challenge));
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                _Progress(result.days.length, result.challenge.targetDays),
                const SizedBox(height: 10),
                Text(result.complete
                    ? 'Completed ${_date(result.finishedOn!)}'
                    : '${result.days.length} of ${result.challenge.targetDays} days met'),
                Text('Started ${_date(result.challenge.startsOn)}',
                    style: text.bodySmall?.copyWith(color: EmberColors.textMuted)),
                if (!result.complete && !data.active.any((h) => h.habit.id == result.habit.id))
                  const Text('This habit is currently inactive.'),
              ],
            ),
          ),
      ],
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.value, this.target);
  final int value;
  final int target;

  @override
  Widget build(BuildContext context) => LinearProgressIndicator(
        value: (value / target).clamp(0.0, 1.0).toDouble(),
        borderRadius: BorderRadius.circular(6),
        minHeight: 7,
        color: EmberColors.ember,
        backgroundColor: EmberColors.track,
      );
}

class _Card extends StatelessWidget {
  const _Card({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Material(
          color: EmberColors.surface,
          borderRadius: BorderRadius.circular(18),
          child: Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      );
}

Future<Habit?> _pickHabit(BuildContext context, List<Habit> habits) => showModalBottomSheet<Habit>(
      context: context,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: habits.length,
          itemBuilder: (_, i) => ListTile(
            leading: Icon(habitIconFor(habits[i].iconKey), color: Color(habits[i].colorValue)),
            title: Text(habits[i].name),
            subtitle: Text(scheduleForHabit(habits[i]).describe()),
            onTap: () => Navigator.pop(sheet, habits[i]),
          ),
        ),
      ),
    );

Future<bool> _confirm(BuildContext context, String title, String detail, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: Text(title),
        content: Text(detail),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Go back')),
          FilledButton(onPressed: () => Navigator.pop(dialog, true), child: Text(action)),
        ],
      ),
    ) ?? false;

Future<void> _save(BuildContext context, Future<void> Function() change) async {
  try {
    await change();
  } catch (_) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not save this change. Try again.')));
    }
  }
}

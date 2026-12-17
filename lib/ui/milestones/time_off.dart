part of 'milestones_screen.dart';

class _TimeOff extends StatelessWidget {
  const _TimeOff(this.data, this.db);
  final Milestones data;
  final AppDatabase db;

  Future<void> _vacation(BuildContext context) async {
    final today = data.today;
    final duration = await showDialog<int>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: const Text('Vacation dates'),
        children: [
          for (final (days, label) in [(1, 'Today only'), (7, '7 days from today'), (0, 'Choose dates')])
            SimpleDialogOption(onPressed: () => Navigator.pop(dialog, days), child: Text(label)),
        ],
      ),
    );
    if (duration == null || !context.mounted) return;
    final dates = duration == 0
        ? await showDateRangePicker(
            context: context,
            firstDate: today,
            lastDate: DateTime(today.year + 10, today.month, today.day),
            helpText: 'Choose vacation dates',
          )
        : DateTimeRange(start: today, end: addDays(today, duration - 1));
    if (dates == null || !context.mounted) return;
    final first = DateFormat.yMMMd().format(dates.start);
    final last = DateFormat.yMMMd().format(dates.end);
    final ok = await _confirm(context, 'Schedule vacation?',
        '$first – $last, including both dates. Habit reminders will resume automatically. Running timers stay active.',
        'Schedule');
    if (ok && context.mounted) await _save(context, () => db.scheduleVacation(dates.start, dates.end));
  }

  Future<void> _freeze(BuildContext context) async {
    final habit = await _pickHabit(context, data.active.map((h) => h.habit).toList());
    if (habit == null || !context.mounted) return;
    final history = data.active.firstWhere((h) => h.habit.id == habit.id);
    final today = data.today;
    final start = startOfDay(habit.createdAt);
    bool eligible(DateTime date) {
      final key = dayKey(date);
      final schedule = history.scheduleOn(date);
      return !date.isBefore(start) && !history.protectedDays.contains(key) &&
          (schedule.type != ScheduleType.weekdays || schedule.isDue(date)) &&
          (!history.doneDays.contains(key) || (habit.limitMode && !history.amounts.containsKey(key)));
    }

    final date = await showDialog<DateTime>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text('Freeze a day for ${habit.name}'),
        children: [
          for (final (date, label) in [(today, 'Today'), (addDays(today, -1), 'Yesterday')])
            if (eligible(date))
              SimpleDialogOption(onPressed: () => Navigator.pop(dialog, date), child: Text(label)),
          SimpleDialogOption(
            onPressed: () async {
              final picked = await showDatePicker(
                context: dialog, firstDate: start, lastDate: today,
                selectableDayPredicate: eligible, helpText: 'Choose an unfinished day',
              );
              if (picked != null && dialog.mounted) Navigator.pop(dialog, picked);
            },
            child: const Text('Choose another date'),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Text('Only unfinished, unprotected days are available. You can remove a freeze later.'),
          ),
        ],
      ),
    );
    if (date != null && context.mounted) await _save(context, () => db.freezeDay(habit.id, date));
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final vacation = data.vacation;
    final underway = vacation != null && vacation.startsOn.compareTo(dayKey(data.today)) <= 0;
    final freezes = data.protections.where((row) => row.habitId != null).toList()
      ..sort((a, b) => b.startsOn.compareTo(a.startsOn));
    return ListView(
      padding: const EdgeInsets.all(18),
      children: [
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.beach_access_rounded, color: EmberColors.glow),
              const SizedBox(height: 8),
              Text(underway ? 'Vacation active' : 'Vacation mode', style: text.titleLarge),
              const SizedBox(height: 6),
              const Text('Protect all habits and silence habit reminders. You can still log progress.'),
              const SizedBox(height: 12),
              if (vacation == null)
                FilledButton(onPressed: () => _vacation(context), child: const Text('Plan vacation'))
              else ...[
                Text('${_date(vacation.startsOn)} – ${_date(vacation.endsOn)}'),
                TextButton(
                  onPressed: () async {
                    final ok = await _confirm(context, underway ? 'End vacation today?' : 'Cancel vacation?',
                        'Earlier days stay protected. Your regular schedule will resume.', 'Confirm');
                    if (ok && context.mounted) await _save(context, () => db.endVacation(vacation));
                  },
                  child: Text(underway ? 'End vacation' : 'Cancel vacation'),
                ),
              ],
            ],
          ),
        ),
        _Card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.ac_unit_rounded, color: EmberColors.glow),
              const SizedBox(height: 8),
              Text('Streak freezes', style: text.titleLarge),
              const SizedBox(height: 6),
              const Text('Protect one day for one habit. A protected day can cover one missed goal without adding to your streak.'),
              const SizedBox(height: 12),
              if (data.active.isEmpty)
                const Text('Add or resume a habit to freeze a day.')
              else
                OutlinedButton(onPressed: () => _freeze(context), child: const Text('Freeze a day')),
              for (final freeze in freezes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(data.names[freeze.habitId] ?? 'Habit'),
                  subtitle: Text(_date(freeze.startsOn)),
                  trailing: IconButton(
                    tooltip: 'Remove freeze',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () async {
                      final ok = await _confirm(context, 'Remove freeze?', 'The original log will determine your streak.', 'Remove');
                      if (ok && context.mounted) {
                        await _save(context, () => db.removeFreeze(freeze.habitId!, freeze.startsOn));
                      }
                    },
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

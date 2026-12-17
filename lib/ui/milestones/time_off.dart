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
        title: Text(strings.vacationDates),
        children: [
          for (final (days, label) in [(1, strings.todayOnly), (7, strings.daysFromToday), (0, strings.chooseDates)])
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
            helpText: strings.chooseVacationDates,
          )
        : DateTimeRange(start: today, end: addDays(today, duration - 1));
    if (dates == null || !context.mounted) return;
    final first = DateFormat.yMMMd().format(dates.start);
    final last = DateFormat.yMMMd().format(dates.end);
    final ok = await _confirm(context, strings.scheduleVacation,
        strings.vacationConfirmation(first, last),
        strings.schedule);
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
        title: Text(strings.freezeFor(habit.name)),
        children: [
          for (final (date, label) in [(today, strings.today), (addDays(today, -1), strings.yesterday)])
            if (eligible(date))
              SimpleDialogOption(onPressed: () => Navigator.pop(dialog, date), child: Text(label)),
          SimpleDialogOption(
            onPressed: () async {
              final picked = await showDatePicker(
                context: dialog, firstDate: start, lastDate: today,
                selectableDayPredicate: eligible, helpText: strings.chooseAnUnfinishedDay,
              );
              if (picked != null && dialog.mounted) Navigator.pop(dialog, picked);
            },
            child: Text(strings.chooseAnotherDate),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
            child: Text(strings.freezeEligibility),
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
              Text(underway ? strings.vacationActive : strings.vacationMode, style: text.titleLarge),
              const SizedBox(height: 6),
              Text(strings.vacationInfo),
              const SizedBox(height: 12),
              if (vacation == null)
                FilledButton(onPressed: () => _vacation(context), child: Text(strings.planVacation))
              else ...[
                Text('${_date(vacation.startsOn)} – ${_date(vacation.endsOn)}'),
                TextButton(
                  onPressed: () async {
                    final ok = await _confirm(context, underway ? strings.endVacationToday : strings.cancelVacation,
                        strings.earlierDaysStayProtectedYourRegular, strings.confirm);
                    if (ok && context.mounted) await _save(context, () => db.endVacation(vacation));
                  },
                  child: Text(underway ? strings.endVacation : strings.cancelVacationLabel),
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
              Text(strings.streakFreezes, style: text.titleLarge),
              const SizedBox(height: 6),
              Text(strings.freezeInfo),
              const SizedBox(height: 12),
              if (data.active.isEmpty)
                Text(strings.addOrResumeAHabitToLabel)
              else
                OutlinedButton(onPressed: () => _freeze(context), child: Text(strings.freezeADay)),
              for (final freeze in freezes)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(data.names[freeze.habitId] ?? strings.habit),
                  subtitle: Text(_date(freeze.startsOn)),
                  trailing: IconButton(
                    tooltip: strings.removeFreeze,
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () async {
                      final ok = await _confirm(context, strings.removeFreezeLabel, strings.theOriginalLogWillDetermineYour, strings.remove);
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

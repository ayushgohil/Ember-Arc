import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/goals.dart' show parseDayKey;
import '../../core/history.dart' show monthGrid;
import '../../core/journal.dart';
import '../../core/streak.dart' show weekdayShortNames;
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_empty_state.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import 'journal_editor_screen.dart';
import 'journal_model.dart';

export 'journal_model.dart' show filterNotes;

/// A single journal for every existing day note. Timeline filters only affect
/// the timeline; the calendar always shows all saved entries.
class NotesScreen extends ConsumerStatefulWidget {
  const NotesScreen({super.key, this.initialDay});
  final DateTime? initialDay;

  @override
  ConsumerState<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends ConsumerState<NotesScreen> {
  final _search = TextEditingController();
  final _pinning = <String>{};
  bool _calendar = false;
  bool _pinnedOnly = false;
  String _query = '';
  late DateTime _month = journalMonth(widget.initialDay ?? currentDay());

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _open(DateTime day) {
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => JournalEditorScreen(day: day),
    ));
  }

  Future<void> _chooseDate(JournalDates dates) async {
    FocusScope.of(context).unfocus();
    final day = await showDatePicker(
      context: context,
      initialDate: dates.today,
      firstDate: dates.first,
      lastDate: dates.last,
      selectableDayPredicate: dates.available,
      helpText: strings.journalChooseDate,
    );
    if (day != null && mounted) {
      setState(() => _month = journalMonth(day));
      _open(day);
    }
  }

  void _switch(bool calendar) {
    FocusScope.of(context).unfocus();
    setState(() => _calendar = calendar);
    EmberHaptics.selection(context);
  }

  Future<void> _pin(DayNote note) async {
    if (_pinning.contains(note.day)) return;
    setState(() => _pinning.add(note.day));
    try {
      await ref.read(habitActionsProvider).setNotePinned(note.day, !note.pinned);
      if (mounted) EmberHaptics.selection(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.saveFailed)));
      }
    } finally {
      if (mounted) setState(() => _pinning.remove(note.day));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(dayStartProvider);
    final notes = ref.watch(allNotesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(strings.journalTitle)),
      body: SafeArea(
        child: notes.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
            child: Padding(
              padding: EmberSpace.pagePadding,
              child: EmberEmptyState(
                icon: Icons.error_outline_rounded,
                title: strings.journalLoadFailed,
                error: true,
                action: FilledButton(
                  onPressed: () => ref.invalidate(allNotesProvider),
                  child: Text(strings.tryAgain),
                ),
              ),
            ),
          ),
          data: (rows) {
            final dates = JournalDates(currentDay(), rows);
            final month = dates.clampMonth(_month);
            final groups = journalGroups(rows, query: _query, onlyPinned: _pinnedOnly);
            final theme = Theme.of(context).textTheme;
            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 680),
                child: ListView(
                  key: PageStorageKey(_calendar ? 'journal-calendar-scroll' : 'journal-timeline-scroll'),
                  keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: EmberSpace.pagePadding,
                  children: [
                    Text('${strings.journalEntryCount(rows.length)} · ${strings.journalThisMonth(dates.countInMonth(dates.today))}',
                        style: theme.labelLarge),
                    const SizedBox(height: EmberSpace.sm),
                    Wrap(
                      spacing: EmberSpace.sm,
                      runSpacing: EmberSpace.xs,
                      children: [
                        FilledButton.icon(
                          key: const Key('journal-write-today'),
                          onPressed: () => _open(dates.today),
                          icon: const Icon(Icons.edit_note_rounded),
                          label: Text(strings.journalWriteToday),
                        ),
                        OutlinedButton.icon(
                          key: const Key('journal-choose-date'),
                          onPressed: () => _chooseDate(dates),
                          icon: const Icon(Icons.calendar_today_outlined),
                          label: Text(strings.journalChooseDate),
                        ),
                      ],
                    ),
                    const SizedBox(height: EmberSpace.sm),
                    Wrap(
                      spacing: EmberSpace.sm,
                      runSpacing: EmberSpace.xs,
                      children: [
                        ChoiceChip(
                          key: const Key('journal-timeline'),
                          selected: !_calendar,
                          onSelected: (_) => _switch(false),
                          label: Text(strings.journalTimeline),
                        ),
                        ChoiceChip(
                          key: const Key('journal-calendar'),
                          selected: _calendar,
                          onSelected: (_) => _switch(true),
                          label: Text(strings.journalCalendar),
                        ),
                      ],
                    ),
                    const SizedBox(height: EmberSpace.sm),
                    if (_calendar) ...[
                      Row(
                        children: [
                          IconButton(
                            key: const Key('journal-previous-month'),
                            tooltip: strings.calendarPreviousMonth,
                            onPressed: month.isAfter(journalMonth(dates.first))
                                ? () => setState(() => _month = shiftJournalMonth(month, -1)) : null,
                            icon: const Icon(Icons.chevron_left_rounded),
                          ),
                          Expanded(
                            child: Text(DateFormat.yMMMM().format(month),
                                key: const Key('journal-month-label'),
                                textAlign: TextAlign.center, style: theme.titleMedium),
                          ),
                          IconButton(
                            key: const Key('journal-next-month'),
                            tooltip: strings.calendarNextMonth,
                            onPressed: month.isBefore(journalMonth(dates.last))
                                ? () => setState(() => _month = shiftJournalMonth(month, 1)) : null,
                            icon: const Icon(Icons.chevron_right_rounded),
                          ),
                        ],
                      ),
                      Text(strings.journalEntryCount(dates.countInMonth(month)), style: theme.labelMedium,
                          textAlign: TextAlign.center),
                      const SizedBox(height: EmberSpace.sm),
                      _JournalCalendar(dates: dates, month: month, onOpen: _open),
                      const SizedBox(height: EmberSpace.sm),
                      Text(strings.journalCalendarHint, style: theme.bodySmall),
                    ] else ...[
                      TextField(
                        key: const Key('notes-search'),
                        controller: _search,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => FocusScope.of(context).unfocus(),
                        decoration: InputDecoration(
                          hintText: strings.searchNotes,
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty ? null : IconButton(
                            key: const Key('journal-clear-search'),
                            tooltip: strings.journalClearSearch,
                            icon: const Icon(Icons.close_rounded),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() => _query = v),
                      ),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilterChip(
                          key: const Key('journal-pinned-only'),
                          label: Text(strings.journalPinnedOnly),
                          selected: _pinnedOnly,
                          onSelected: (selected) => setState(() => _pinnedOnly = selected),
                        ),
                      ),
                      const SizedBox(height: EmberSpace.xs),
                      if (groups.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: EmberSpace.lg),
                          child: EmberEmptyState(
                            icon: rows.isEmpty ? Icons.note_alt_outlined : Icons.search_off_rounded,
                            title: rows.isEmpty ? strings.journalEmpty
                                : _pinnedOnly && _query.trim().isEmpty ? strings.journalNoPinned : strings.noNoteMatchesThat,
                            compact: true,
                          ),
                        ),
                      for (final group in groups) ...[
                        Padding(
                          padding: const EdgeInsets.only(top: EmberSpace.xs, bottom: EmberSpace.sm),
                          child: Semantics(
                            header: true,
                            child: Text(group.month == null ? strings.journalPinned : DateFormat.yMMMM().format(group.month!),
                                style: theme.titleMedium),
                          ),
                        ),
                        for (final note in group.notes)
                          Padding(
                            key: ValueKey('journal-timeline-${note.day}'),
                            padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                            child: _NoteCard(
                              note: note,
                              onOpen: () => _open(parseDayKey(note.day)),
                              onPin: _pinning.contains(note.day) ? null : () => _pin(note),
                            ),
                          ),
                      ],
                    ],
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _NoteCard extends StatelessWidget {
  const _NoteCard({required this.note, required this.onOpen, required this.onPin});
  final DayNote note;
  final VoidCallback onOpen;
  final VoidCallback? onPin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return EmberSurface(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: InkWell(
              key: Key('note-${note.day}'),
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(EmberSpace.md, EmberSpace.md, 0, EmberSpace.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(DateFormat.MMMEd().format(parseDayKey(note.day)),
                        style: theme.titleSmall?.copyWith(color: EmberColors.accentText)),
                    const SizedBox(height: EmberSpace.xs),
                    Text(note.note, maxLines: 4, overflow: TextOverflow.ellipsis, style: theme.bodyMedium),
                    const SizedBox(height: EmberSpace.xs),
                    Text(strings.journalWords(journalWordCount(note.note)), style: theme.labelSmall),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            key: Key('pin-${note.day}'),
            tooltip: note.pinned ? strings.unpin : strings.pinToTheTop,
            onPressed: onPin,
            icon: Icon(note.pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
                color: note.pinned ? EmberColors.accentText : EmberColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _JournalCalendar extends StatelessWidget {
  const _JournalCalendar({required this.dates, required this.month, required this.onOpen});
  final JournalDates dates;
  final DateTime month;
  final ValueChanged<DateTime> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    final weeks = monthGrid(month);
    return EmberSurface(
      padding: const EdgeInsets.all(EmberSpace.sm),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final largeText = MediaQuery.textScalerOf(context).scale(14) > 20;
          // Maintain 48dp targets; the list is equally actionable on small
          // screens or enlarged text instead of shrinking the calendar cells.
          if (constraints.maxWidth < 7 * 48 || largeText) {
            final days = weeks.expand((week) => week).whereType<DateTime>().where(dates.available);
            return Column(
              key: const Key('journal-calendar-list'),
              children: [
                if (days.isEmpty) Text(strings.journalNoEntry),
                for (final date in days)
                  ListTile(
                    key: Key('journal-day-${dayKey(date)}'),
                    contentPadding: const EdgeInsets.symmetric(horizontal: EmberSpace.sm),
                    title: Text(DateFormat.MMMEd().format(date)),
                    subtitle: Text(dates.entries[dayKey(date)]?.note ?? strings.journalNoEntry,
                        maxLines: 2, overflow: TextOverflow.ellipsis),
                    trailing: Icon(dates.entries.containsKey(dayKey(date)) ? Icons.edit_note_rounded : Icons.add_rounded),
                    onTap: () => onOpen(date),
                  ),
              ],
            );
          }
          return Column(
            key: const Key('journal-calendar-grid'),
            children: [
              Row(
                children: [
                  for (final label in weekdayShortNames)
                    Expanded(child: Text(label, textAlign: TextAlign.center, style: theme.labelSmall)),
                ],
              ),
              for (final week in weeks)
                Row(
                  children: [
                    for (final day in week)
                      Expanded(
                        child: day == null ? const SizedBox(height: 48)
                            : _CalendarDay(date: day, note: dates.entries[dayKey(day)],
                                today: day == dates.today,
                                enabled: dates.available(day),
                                onOpen: () => onOpen(day)),
                      ),
                  ],
                ),
              const SizedBox(height: EmberSpace.xs),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.circle, color: EmberColors.accentText, size: 8),
                  const SizedBox(width: EmberSpace.xs),
                  Flexible(child: Text(strings.journalHasEntry, style: theme.labelSmall)),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CalendarDay extends StatelessWidget {
  const _CalendarDay({required this.date, required this.note, required this.today,
    required this.enabled, required this.onOpen});
  final DateTime date;
  final DayNote? note;
  final bool today;
  final bool enabled;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final color = enabled ? EmberColors.accentText : EmberColors.textMuted;
    final fullDate = MaterialLocalizations.of(context).formatFullDate(date);
    final label = '$fullDate · ${enabled ? (note == null ? strings.journalNoEntry : strings.journalHasEntry) : strings.calendarFuture}';
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      onTap: enabled ? onOpen : null,
      excludeSemantics: true,
      child: InkWell(
        key: Key('journal-day-${dayKey(date)}'),
        onTap: enabled ? onOpen : null,
        borderRadius: EmberRadius.controlBorder,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: EmberRadius.controlBorder,
            border: today ? Border.all(color: EmberColors.accentText) : null,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('${date.day}', style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: enabled ? null : color,
                  fontWeight: today || note != null ? FontWeight.w700 : FontWeight.normal)),
              const SizedBox(height: 2),
              if (note != null)
                Icon(note!.pinned ? Icons.push_pin_rounded : Icons.circle, color: color, size: 9)
              else
                const SizedBox(height: 9),
            ],
          ),
        ),
      ),
    );
  }
}

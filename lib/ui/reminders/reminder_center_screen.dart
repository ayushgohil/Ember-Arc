import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/day.dart';
import '../../core/reminder_plan.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/reminder_center.dart';
import '../../data/reminder_data.dart';
import '../../l10n/strings.dart';
import '../../notifications/habit_notification_service.dart';
import '../../theme/ember_design.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../common/loading_state.dart';

final reminderPermissionCheckProvider = Provider<Future<bool?> Function()>(
  (_) => HabitNotificationService.instance.notificationsEnabled,
);
final reminderPermissionRequestProvider = Provider<Future<bool> Function()>(
  (_) => HabitNotificationService.instance.requestPermission,
);

class ReminderCenterScreen extends ConsumerStatefulWidget {
  const ReminderCenterScreen({super.key});

  @override
  ConsumerState<ReminderCenterScreen> createState() => _ReminderCenterScreenState();
}

enum _Filter { all, enabled, disabled, inactive }

class _ReminderCenterScreenState extends ConsumerState<ReminderCenterScreen>
    with WidgetsBindingObserver {
  Timer? _clock;
  bool? _permission;
  bool _checking = true;
  bool _manage = false;
  bool _todayOnly = true;
  final _search = TextEditingController();
  String _query = '';
  _Filter _filter = _Filter.all;
  final _saving = <int>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
    unawaited(_checkPermission());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    _search.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_checking) unawaited(_checkPermission());
  }

  Future<void> _checkPermission({bool request = false}) async {
    if (mounted) setState(() => _checking = true);
    bool? allowed;
    try {
      if (request) await ref.read(reminderPermissionRequestProvider)();
      if (!mounted) return;
      allowed = await ref.read(reminderPermissionCheckProvider)();
    } catch (_) {
      allowed = null;
    }
    if (!mounted) return;
    setState(() {
      _permission = allowed;
      _checking = false;
    });
  }

  String _time(DateTime when) => TimeOfDay.fromDateTime(when).format(context);

  String _when(DateTime when, {required DateTime logicalDay, bool includeDate = false}) {
    final date = MaterialLocalizations.of(context).formatShortDate(when);
    return includeDate || startOfDay(when) != logicalDay ? '$date · ${_time(when)}' : _time(when);
  }

  String _status(ReminderTodayStatus status) => switch (status) {
    ReminderTodayStatus.archived => strings.archived,
    ReminderTodayStatus.paused => strings.paused,
    ReminderTodayStatus.ended => strings.ended,
    ReminderTodayStatus.disabled => strings.noRemindersSet,
    ReminderTodayStatus.notStarted => strings.reminderFutureStart,
    ReminderTodayStatus.protected => strings.streakProtected,
    ReminderTodayStatus.offDay => strings.offDay,
    ReminderTodayStatus.completed => strings.completed,
    ReminderTodayStatus.passed => strings.reminderTimesPassed,
    ReminderTodayStatus.upcoming => strings.reminderPlannedToday,
  };

  Future<void> _save(Habit habit, ReminderConfiguration next) async {
    if (!_saving.add(habit.id)) return;
    setState(() {});
    String? message;
    try {
      final saved = await ref.read(habitActionsProvider).updateReminderConfiguration(
        habit.id, reminderConfiguration(habit), next,
      );
      message = saved ? null : strings.reminderEditConflict;
    } catch (_) {
      message = strings.saveFailed;
    }
    if (!mounted) return;
    setState(() => _saving.remove(habit.id));
    if (message != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    }
  }

  Future<void> _edit(Habit habit) async {
    final next = await showModalBottomSheet<ReminderConfiguration>(
      context: context, isScrollControlled: true, useSafeArea: true,
      showDragHandle: true, sheetAnimationStyle: EmberMotion.sheetStyle(context),
      builder: (_) => _ReminderEditor(habit: habit),
    );
    if (next != null && mounted) await _save(habit, next);
  }

  Widget _permissionCard() {
    final title = _checking ? strings.reminderCheckingPermission
        : _permission == true ? strings.reminderPermissionOn
        : _permission == false ? strings.reminderPermissionOff
        : strings.reminderPermissionUnknown;
    return EmberSurface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(_permission == false ? Icons.notifications_off_outlined : Icons.notifications_outlined),
          const SizedBox(width: 12),
          Expanded(child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
          IconButton(
            tooltip: strings.reminderCheckPermission,
            key: const Key('reminder-permission-refresh'),
            onPressed: _checking ? null : () => _checkPermission(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ]),
        if (_permission == false && !_checking) ...[
          Text(strings.notificationsDenied),
          const SizedBox(height: 6),
          OutlinedButton(
            key: const Key('reminder-permission-request'),
            onPressed: () => _checkPermission(request: true),
            child: Text(strings.reminderAllowNotifications),
          ),
        ],
      ]),
    );
  }

  Widget _choice(String label, String key, bool selected, VoidCallback change) => ChoiceChip(
    key: Key(key), label: Text(label), selected: selected, onSelected: (_) => change(),
  );

  Widget _summary(ReminderCenterPlan plan) => EmberSurface(
    raised: true,
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(strings.reminderTodaySummary(plan.today.length),
          style: Theme.of(context).textTheme.headlineSmall),
      const SizedBox(height: 4),
      Text(strings.reminderActiveSummary(plan.enabledHabits)),
      if (plan.entries.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text(strings.reminderNext, style: Theme.of(context).textTheme.labelLarge),
        Text('${plan.entries.first.habit.name} · ${_when(plan.entries.first.reminder.when,
          logicalDay: currentDay(plan.now), includeDate: currentDay(plan.entries.first.reminder.when) != currentDay(plan.now))}'),
      ],
    ]),
  );

  String _slot(PlannedReminder reminder) => reminder.nudge ? strings.partialProgressNudge
      : reminder.extra ? strings.reminderExtraTime : strings.dailyReminder;

  List<Widget> _forecastControls() => [
    Wrap(spacing: 8, runSpacing: 4, children: [
      _choice(strings.todayOnly, 'reminder-today', _todayOnly, () => setState(() => _todayOnly = true)),
      _choice(strings.reminderNextDays(reminderHorizonDays), 'reminder-horizon', !_todayOnly,
          () => setState(() => _todayOnly = false)),
    ]),
    Text(strings.reminderForecastHint, style: Theme.of(context).textTheme.bodySmall),
    const SizedBox(height: 12),
  ];

  Widget _forecastEntry(List<ReminderCenterEntry> entries, int index, DateTime now) {
    final entry = entries[index];
    final day = currentDay(entry.reminder.when);
    final newDay = index == 0 || currentDay(entries[index - 1].reminder.when) != day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (newDay)
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 8),
            child: Text(
              day == currentDay(now) ? strings.today : MaterialLocalizations.of(context).formatFullDate(day),
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: EmberSurface(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Icon(entry.reminder.nudge ? Icons.notifications_active_outlined : Icons.schedule_rounded,
                  color: Theme.of(context).colorScheme.primary),
              const SizedBox(width: 12),
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_when(entry.reminder.when, logicalDay: day),
                    style: Theme.of(context).textTheme.titleMedium),
                Text(entry.habit.name),
                Text(_slot(entry.reminder), style: Theme.of(context).textTheme.bodySmall),
              ])),
            ]),
          ),
        ),
      ],
    );
  }

  bool _matches(ReminderHabitPlan row) {
    final filter = switch (_filter) {
      _Filter.all => true,
      _Filter.enabled => row.editable && row.habit.reminderEnabled,
      _Filter.disabled => row.editable && !row.habit.reminderEnabled,
      _Filter.inactive => !row.editable,
    };
    final query = _query.trim().toLowerCase().split(RegExp(r'\s+'));
    final haystack = '${row.habit.name} ${row.habit.category}'.toLowerCase();
    return filter && query.every(haystack.contains);
  }

  List<Widget> _managementControls() {
    final labels = {
      _Filter.all: strings.all,
      _Filter.enabled: strings.reminderOn,
      _Filter.disabled: strings.noRemindersSet,
      _Filter.inactive: strings.reminderInactive,
    };
    return [
      TextField(
        key: const Key('reminder-search'),
        controller: _search,
        onChanged: (query) => setState(() => _query = query),
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search_rounded),
          hintText: strings.librarySearch,
          suffixIcon: _query.isEmpty ? null : IconButton(
            key: const Key('reminder-clear-search'),
            tooltip: strings.journalClearSearch,
            onPressed: () {
              _search.clear();
              setState(() => _query = '');
            },
            icon: const Icon(Icons.close_rounded),
          ),
        ),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 4, children: [
        for (final f in _Filter.values)
          _choice(labels[f]!, 'reminder-filter-${f.name}', _filter == f, () => setState(() => _filter = f)),
      ]),
      const SizedBox(height: 12),
    ];
  }

  Widget _habitCard(ReminderHabitPlan row, DateTime now) {
    final habit = row.habit;
    final next = row.reminders.isEmpty ? null : row.reminders.reduce((a, b) => a.when.isBefore(b.when) ? a : b);
    final c = reminderConfiguration(habit);
    final busy = _saving.contains(habit.id);
    final primary = TimeOfDay(hour: c.hour, minute: c.minute).format(context);
    return EmberSurface(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(habit.name, style: Theme.of(context).textTheme.titleMedium)),
          const SizedBox(width: 8),
          if (row.editable)
            Semantics(
              label: '${strings.dailyReminder}: ${habit.name}',
              child: Switch(
                key: Key('reminder-toggle-${habit.id}'),
                value: c.enabled, onChanged: busy ? null : (value) => _save(habit, toggleReminder(c, value)),
              ),
            ),
        ]),
        Text(_status(row.status), style: Theme.of(context).textTheme.bodySmall),
        if (row.editable) ...[
          const SizedBox(height: 4),
          Text('${c.smart ? strings.fallbackTime : strings.reminderTime}: $primary'
              '${c.smart ? ' · ${strings.smartReminders}' : ''}'),
          if (next != null)
            Text('${strings.reminderNext}: ${_when(next.when, logicalDay: currentDay(now), includeDate: currentDay(next.when) != currentDay(now))}'),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              key: Key('reminder-edit-${habit.id}'),
              onPressed: busy ? null : () => _edit(habit),
              icon: const Icon(Icons.edit_outlined),
              label: Text(strings.reminderEdit),
            ),
          ),
        ] else Text(strings.reminderInactiveHint),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(dayStartProvider);
    final habits = ref.watch(allHabitsProvider);
    final logs = ref.watch(completionsProvider);
    final protections = ref.watch(protectionsProvider);
    final dataReady = habits.hasValue && logs.hasValue && protections.hasValue;
    return Scaffold(
      appBar: AppBar(title: Text(strings.reminderCenter)),
      body: SafeArea(
        child: habits.hasError || logs.hasError || protections.hasError
            ? LoadErrorState(onRetry: () {
                ref.invalidate(allHabitsProvider);
                ref.invalidate(completionsProvider);
                ref.invalidate(protectionsProvider);
              })
            : !dataReady ? const LoadingState()
            : Builder(builder: (context) {
                final plan = ReminderCenterPlan(
                  habits: habits.requireValue, completions: logs.requireValue,
                  protections: protections.requireValue, now: DateTime.now(),
                );
                final rows = _manage ? plan.rows.where(_matches).toList() : <ReminderHabitPlan>[];
                final entries = _todayOnly ? plan.today : plan.entries;
                final headers = <Widget>[
                  _summary(plan),
                  const SizedBox(height: 12),
                  _permissionCard(),
                  const SizedBox(height: 12),
                  Wrap(spacing: 8, runSpacing: 4, children: [
                    _choice(strings.reminderUpcoming, 'reminder-upcoming', !_manage,
                        () {
                          FocusScope.of(context).unfocus();
                          setState(() => _manage = false);
                        }),
                    _choice(strings.reminderManage, 'reminder-manage', _manage,
                        () => setState(() => _manage = true)),
                  ]),
                  const SizedBox(height: 12),
                  if (_manage) ..._managementControls() else ..._forecastControls(),
                ];
                final count = _manage ? rows.length : entries.length;
                return Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 620),
                    child: ListView.builder(
                      key: const PageStorageKey('reminder-center-scroll'),
                      padding: EmberSpace.pagePadding,
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: headers.length + (count == 0 ? 1 : count),
                      itemBuilder: (_, index) {
                        if (index < headers.length) return headers[index];
                        final row = index - headers.length;
                        if (count == 0) {
                          return EmberSurface(child: Text(_manage
                              ? strings.noHabitsMatchTheseFilters : strings.reminderNothingPlanned));
                        }
                        if (!_manage) return _forecastEntry(entries, row, plan.now);
                        return Padding(
                          key: ValueKey(rows[row].habit.id),
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _habitCard(rows[row], plan.now),
                        );
                      },
                    ),
                  ),
                );
              }),
      ),
    );
  }
}

class _ReminderEditor extends StatefulWidget {
  const _ReminderEditor({required this.habit});
  final Habit habit;

  @override
  State<_ReminderEditor> createState() => _ReminderEditorState();
}

class _ReminderEditorState extends State<_ReminderEditor> {
  late final ReminderConfiguration _original = reminderConfiguration(widget.habit);
  late bool _enabled = _original.enabled;
  late bool _smart = _original.smart && canMarkDone(widget.habit);
  late bool _nudge = _original.nudge;
  late TimeOfDay _main = TimeOfDay(hour: _original.hour, minute: _original.minute);
  late TimeOfDay _nudgeTime = TimeOfDay(hour: _original.nudgeHour, minute: _original.nudgeMinute);
  late final List<TimeOfDay> _extras = parseExtraReminders(_original.extras)
      .map((t) => TimeOfDay(hour: t.$1, minute: t.$2)).toList();

  Future<void> _pick(TimeOfDay initial, ValueChanged<TimeOfDay> change) async {
    final time = await showTimePicker(context: context, initialTime: initial);
    if (time != null && mounted) setState(() => change(time));
  }

  void _save() {
    Navigator.of(context).pop((
      enabled: _enabled, smart: _smart, hour: _main.hour, minute: _main.minute,
      nudge: _nudge, nudgeHour: _nudgeTime.hour, nudgeMinute: _nudgeTime.minute,
      extras: formatExtraReminders(_extras.map((t) => (t.hour, t.minute)).toList()),
    ));
  }

  Widget _timeTile(String label, TimeOfDay value, String key, ValueChanged<TimeOfDay> change) =>
      ListTile(
        key: Key(key), title: Text(label), subtitle: Text(value.format(context)),
        trailing: const Icon(Icons.schedule_rounded), onTap: () => _pick(value, change),
      );

  @override
  Widget build(BuildContext context) => FractionallySizedBox(
    heightFactor: .9,
    child: SafeArea(
      top: false,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
          child: Text(widget.habit.name, style: Theme.of(context).textTheme.titleLarge),
        ),
        Expanded(child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          children: [
            SwitchListTile(
              key: const Key('reminder-editor-enabled'), title: Text(strings.dailyReminder),
              subtitle: Text(strings.reminderKeepTimes),
              value: _enabled, onChanged: (v) => setState(() => _enabled = v),
            ),
            if (canMarkDone(widget.habit))
              SwitchListTile(
                key: const Key('reminder-editor-smart'),
                title: Text(strings.smartReminders), subtitle: Text(strings.smartReminderHint),
                value: _smart, onChanged: (v) => setState(() => _smart = v),
              ),
            _timeTile(_smart ? strings.fallbackTime : strings.reminderTime, _main, 'reminder-editor-time', (v) => _main = v),
            SwitchListTile(
              key: const Key('reminder-editor-nudge'),
              title: Text(strings.partialProgressNudge), subtitle: Text(strings.nudgeHint),
              value: _nudge, onChanged: (v) => setState(() => _nudge = v),
            ),
            if (_nudge) _timeTile(strings.nudgeTime, _nudgeTime, 'reminder-editor-nudge-time', (v) => _nudgeTime = v),
            for (final (index, value) in _extras.indexed)
              ListTile(
                title: Text(strings.reminderExtraTime),
                subtitle: Text(value.format(context)),
                trailing: IconButton(
                  tooltip: '${strings.remove}: ${value.format(context)}',
                  onPressed: () => setState(() => _extras.removeAt(index)),
                  icon: const Icon(Icons.close_rounded),
                ),
              ),
            if (_extras.length < maxExtraReminders)
              TextButton.icon(
                key: const Key('reminder-editor-add-extra'),
                onPressed: () => _pick(_main, (time) {
                  if (!_extras.contains(time)) _extras.add(time);
                }),
                icon: const Icon(Icons.add_rounded), label: Text(strings.addAnotherTime),
              ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Text(strings.reminderDuplicateHint, style: Theme.of(context).textTheme.bodySmall),
            ),
          ],
        )),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          child: OverflowBar(spacing: 8, overflowSpacing: 8, children: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(strings.cancel)),
            FilledButton(key: const Key('reminder-editor-save'), onPressed: _save, child: Text(strings.saveChanges)),
          ]),
        ),
      ]),
    ),
  );
}

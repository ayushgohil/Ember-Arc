import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../l10n/strings.dart';
import '../../core/day.dart';
import '../../core/habit_category.dart';
import '../../core/habit_icons.dart';
import '../../core/health.dart';
import '../../core/reminder_plan.dart';
import '../../core/link.dart';
import '../../core/streak.dart';
import '../../health/health_writer.dart';
import '../../core/timer.dart';
import '../../data/database.dart';
import '../../data/providers.dart';
import '../../data/reminder_data.dart';
import '../../health/health_sync.dart';
import '../../notifications/habit_notification_service.dart';
import '../../theme/ember_theme.dart';
import '../../theme/ember_design.dart';
import '../../core/habit_templates.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import 'habit_created_screen.dart';
import 'icon_picker.dart';

class AddHabitScreen extends ConsumerStatefulWidget {
  const AddHabitScreen({super.key, this.habit, this.initialTemplate})
      : assert(habit == null || initialTemplate == null);

  final Habit? habit;

  /// An optional manual starter from onboarding. It populates the editable
  /// draft, not the database. Health permissions still require explicit input.
  final HabitTemplate? initialTemplate;

  @override
  ConsumerState<AddHabitScreen> createState() => _AddHabitScreenState();
}

class _AddHabitScreenState extends ConsumerState<AddHabitScreen> {
  final _name = TextEditingController();
  final _category = TextEditingController();
  final _target = TextEditingController(text: '1');
  final _duration = TextEditingController(text: '30');
  final _session = TextEditingController();
  final _unit = TextEditingController();
  final _link = TextEditingController();
  bool _writeHealth = false;
  final _step = TextEditingController(text: '1');
  final _stepScroll = List.generate(4, (_) => ScrollController());
  List<(int, int)> _extraTimes = [];
  String _icon = habitIconEntries.first.key;
  Color _color = habitPalette.first;
  ScheduleType _schedule = ScheduleType.daily;
  HabitTaskType _taskType = HabitTaskType.normal;
  HealthMetric _health = HealthMetric.none;
  int _weekdayMask = Schedule.allDaysMask;
  int _timesPerWeek = 3;
  int _intervalDays = 2;
  int _periodTarget = 1;
  bool _twoDayRule = false;
  bool _limit = false;
  bool _reminderEnabled = false;
  bool _smartReminders = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);
  bool _partialNudgeEnabled = false;
  TimeOfDay _partialNudgeTime = const TimeOfDay(hour: 21, minute: 0);
  bool _saving = false;
  bool _nameError = false;
  bool _weekdayError = false;
  bool _linkError = false;
  bool _returnToReview = false;

  /// Which step of the form is showing, and which way the last move went.
  int _stepIndex = 0;
  bool _forward = true;

  /// The name field takes focus only when the form first opens.
  bool _nameAutofocus = true;

  /// The first day the habit exists. Stored as the habit's creation date.
  DateTime _startDate = currentDay();

  /// The last day the habit is scheduled; null means it never ends.
  DateTime? _endDate;

  static List<String> get _stepNames => [strings.basics, strings.goal, strings.schedule, strings.review];

  @override
  void initState() {
    super.initState();
    final h = widget.habit;
    if (h == null) {
      final starter = widget.initialTemplate;
      if (starter != null) {
        _fillTemplate(starter);
        _nameAutofocus = false;
      }
      return;
    }
    _nameAutofocus = false;
    _startDate = startOfDay(h.createdAt);
    _endDate = h.endDate == null ? null : startOfDay(h.endDate!);
    _name.text = h.name;
    _category.text = h.category;
    _target.text = h.dailyTarget.toString();
    _unit.text = h.unitLabel;
    _link.text = h.linkUrl;
    _writeHealth = h.writeToHealth;
    _step.text = h.stepSize.toString();
    _extraTimes = parseExtraReminders(h.extraReminders);
    _duration.text = (h.targetDurationSeconds ~/ 60).toString();
    if (h.sessionSeconds > 0) _session.text = (h.sessionSeconds ~/ 60).toString();
    _icon = h.iconKey;
    _color = Color(h.colorValue);
    _schedule = ScheduleType.values[h.scheduleType];
    _taskType = HabitTaskType.values[h.taskType];
    _limit = h.limitMode;
    _health = HealthMetric.fromIndex(h.healthMetric);
    _weekdayMask = h.weekdayMask;
    _timesPerWeek = h.timesPerWeek;
    _intervalDays = h.intervalDays;
    _periodTarget = h.periodTarget;
    _twoDayRule = h.twoDayRule;
    _reminderEnabled = h.reminderEnabled;
    _smartReminders = h.smartReminders;
    _reminderTime = TimeOfDay(hour: h.reminderHour, minute: h.reminderMinute);
    _partialNudgeEnabled = h.partialNudgeEnabled;
    _partialNudgeTime = TimeOfDay(hour: h.partialNudgeHour, minute: h.partialNudgeMinute);
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _target.dispose();
    _duration.dispose();
    _session.dispose();
    _unit.dispose();
    _link.dispose();
    _step.dispose();
    for (final controller in _stepScroll) {
      controller.dispose();
    }
    super.dispose();
  }

  /// Step goals are in the thousands; other counts stay small.
  int get _targetMax => _health == HealthMetric.steps ? 200000 : (_unit.text.trim().isNotEmpty ? 100000 : 999);

  /// Populate a draft without a permission request or a database write.
  void _fillTemplate(HabitTemplate t) {
    _name.text = t.name;
    _nameError = false;
    _icon = t.iconKey;
    _color = t.color;
    _taskType = t.taskType;
    _twoDayRule = false;
    _limit = false;
    _writeHealth = false;
    _health = HealthMetric.none;
    _unit.text = t.unit;
    _step.text = '${t.step}';
    _session.text = t.sessionMinutes > 0 ? '${t.sessionMinutes}' : '';
    if (t.taskType == HabitTaskType.timed) {
      _duration.text = '${t.target}';
    } else {
      _target.text = '${t.target}';
    }
  }

  /// Fills the form from a ready-made habit. Everything stays editable.
  Future<void> _applyTemplate(HabitTemplate t) async {
    setState(() => _fillTemplate(t));
    if (t.health != HealthMetric.none) {
      await _pickHealth(t.health);
      if (!mounted) return;
      setState(() {
        if (t.taskType == HabitTaskType.timed) {
          _duration.text = '${t.target}';
        } else {
          _target.text = '${t.target}';
        }
      });
    }
  }

  /// What is saved for the unit, step and extra reminder times. Negative and
  /// timed habits, and ones filled in from Health Connect, keep the defaults.
  bool get _countsInUnits =>
      _health == HealthMetric.none && _taskType == HabitTaskType.normal;
  /// The link to save: cleaned up, or '' for none. Null when what was typed is not a link.
  String? get _linkValue => normalizeLink(_link.text);

  /// Water in millilitres can also be written to Health Connect.
  bool get _writeHealthValue => _countsInUnits && countsInMillilitres(_unit.text) && _writeHealth;
  String get _unitValue => _countsInUnits ? _unit.text.trim() : '';
  int get _stepValue => _countsInUnits ? _positive(_step, 1, _targetMax) : 1;
  /// A limit ("stay under") only makes sense for a plain timed habit.
  bool get _limitValue => _taskType == HabitTaskType.timed && _health == HealthMetric.none && _limit;

  /// Seconds per session for a timed habit, or 0 when it is one session.
  int get _sessionValue {
    if (_taskType != HabitTaskType.timed || _health != HealthMetric.none || _limit) return 0;
    final minutes = int.tryParse(_session.text.trim()) ?? 0;
    return normalizeSessionSeconds(_positive(_duration, 30, 1440) * 60, minutes * 60);
  }

  bool get _smartAvailable => _health == HealthMetric.none && !_limitValue;
  bool get _smartValue => _reminderEnabled && _smartAvailable && _smartReminders;

  String _smartStatus(BuildContext context) {
    final now = DateTime.now();
    final logs = ref.read(completionsProvider).valueOrNull ?? const <Completion>[];
    final samples = ReminderData.group(logs, now)[widget.habit?.id]?.checkIns ?? const <String, int>{};
    final minute = smartReminderMinute(samples, currentDay(now));
    if (minute == null) return strings.learningReminder;
    final time = TimeOfDay(hour: minute ~/ 60, minute: minute % 60);
    return strings.smartTime(time.format(context));
  }

  String get _extraValue => _reminderEnabled ? formatExtraReminders(_extraTimes) : '';

  String _sessionSummary() {
    final plan = SessionPlan(
      goalSeconds: _positive(_duration, 30, 1440) * 60,
      sessionSeconds: _sessionValue,
    );
    final last = plan.lengthOf(plan.count);
    if (last == plan.sessionSeconds && plan.sessionSeconds % 60 == 0) {
      return strings.sessionsSummary(plan.count, plan.sessionSeconds ~/ 60);
    }
    return strings.sessionsWithFinal(plan.count, formatClock(plan.sessionSeconds), formatClock(last));
  }

  Future<void> _addExtraTime() async {
    final picked = await showTimePicker(context: context, initialTime: const TimeOfDay(hour: 12, minute: 0));
    if (picked == null || !mounted) return;
    final time = (picked.hour, picked.minute);
    if (_extraTimes.contains(time) || _extraTimes.length >= maxExtraReminders) return;
    setState(() => _extraTimes = [..._extraTimes, time]..sort((a, b) => (a.$1 * 60 + a.$2).compareTo(b.$1 * 60 + b.$2)));
  }

  Future<void> _pickHealth(HealthMetric metric) async {
    setState(() {
      _health = metric;
      if (metric != HealthMetric.none) {
        _taskType = metric.taskType;
        if (metric == HealthMetric.steps && (int.tryParse(_target.text) ?? 1) < 100) _target.text = '8000';
        if (metric == HealthMetric.exercise) _duration.text = '30';
        if (metric == HealthMetric.sleep) _duration.text = '480';
      }
    });
    if (metric == HealthMetric.none) return;
    final granted = await ref.read(healthSourceProvider).requestPermission(metric);
    if (!mounted || granted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(strings.healthUnavailable)),
    );
  }

  int _positive(TextEditingController c, int fallback, int max) {
    final value = int.tryParse(c.text) ?? fallback;
    return value.clamp(1, max);
  }

  /// Preserve the existing normalization rules, but show what the stored
  /// number will be rather than silently substituting a fallback or clamp.
  String? _numberHint(TextEditingController controller, int fallback, int max) {
    final normalized = _positive(controller, fallback, max);
    return int.tryParse(controller.text) == normalized ? null : strings.setupSavedNumber(normalized);
  }

  void _chooseWeekdays(int mask) {
    if (_weekdayMask == mask) return;
    EmberHaptics.selection(context);
    setState(() {
      _weekdayMask = mask;
      if (mask != 0) _weekdayError = false;
    });
  }

  Future<void> _pickReminderTime({required bool nudge}) async {
    final picked = await showTimePicker(context: context, initialTime: nudge ? _partialNudgeTime : _reminderTime);
    if (picked == null || !mounted) return;
    setState(() {
      if (nudge) { _partialNudgeTime = picked; } else { _reminderTime = picked; }
    });
  }

  Future<void> _pickStartDate() async {
    final now = currentDay();
    final picked = await showDatePicker(
      context: context,
      initialDate: _startDate,
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 1, now.month, now.day),
      helpText: strings.habitStartDate,
    );
    if (picked == null || !mounted) return;
    setState(() {
      final end = _endDate;
      final newStart = startOfDay(picked);
      // Moving the start moves the end with it, so the habit keeps its length.
      if (end != null) _endDate = addDays(newStart, daysBetween(_startDate, end));
      _startDate = newStart;
    });
  }

  Future<void> _pickEndDate() async {
    final end = _endDate ?? addDays(_startDate, 29);
    final picked = await showDatePicker(
      context: context,
      initialDate: end.isBefore(_startDate) ? _startDate : end,
      firstDate: _startDate,
      lastDate: DateTime(_startDate.year + 5, _startDate.month, _startDate.day),
      helpText: strings.habitEndDate,
    );
    if (picked != null && mounted) setState(() => _endDate = startOfDay(picked));
  }

  void _say(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _goTo(int index) {
    if (_saving) return;
    final target = index.clamp(0, _stepNames.length - 1);
    if (target == _stepIndex) return;
    FocusScope.of(context).unfocus();
    EmberHaptics.selection(context);
    setState(() {
      if (_stepIndex == 0) _nameAutofocus = false;
      _forward = target > _stepIndex;
      _stepIndex = target;
    });
  }

  void _selectTab(int index) {
    if (_saving) return;
    setState(() => _returnToReview = false);
    _goTo(index);
  }

  void _editFromReview(int index) {
    if (_saving) return;
    setState(() => _returnToReview = widget.habit == null);
    _goTo(index);
  }

  void _back() {
    if (_returnToReview) {
      _selectTab(3);
    } else {
      _goTo(_stepIndex - 1);
    }
  }

  // Invalid fields live near the top of their step. Bring them into view
  // even if the user tried to continue from the bottom of a long form.
  void _showInvalidStep(int index) {
    _goTo(index);
    final controller = _stepScroll[index];
    if (controller.hasClients) controller.jumpTo(0);
  }

  bool get _weekdaysOk => _schedule != ScheduleType.weekdays || _weekdayMask != 0;

  /// Moves on from the current step once what it asks for is filled in.
  void _next() {
    if (_stepIndex == 0 && _name.text.trim().isEmpty) {
      setState(() => _nameError = true);
      _showInvalidStep(0);
      return;
    }
    if (_stepIndex == 2 && !_weekdaysOk) {
      setState(() => _weekdayError = true);
      _showInvalidStep(2);
      return;
    }
    if (_returnToReview) {
      _selectTab(3);
    } else {
      _goTo(_stepIndex + 1);
    }
  }

  Schedule get _scheduleValue => Schedule(
        type: _schedule,
        weekdayMask: _weekdayMask,
        timesPerWeek: _timesPerWeek,
        intervalDays: _intervalDays,
        periodTarget: _periodTarget,
        anchorDate: _startDate,
      );

  /// The goal in a few words, for the preview card.
  String _goalText() {
    String minutes(int m) {
      if (m < 60) return strings.minutesValue(m);
      return m % 60 == 0 ? strings.hoursValue(m ~/ 60) : strings.hoursMinutes(m ~/ 60, m % 60);
    }

    if (_health == HealthMetric.steps) return '${_positive(_target, 1, _targetMax)} ${_health.goalUnit}';
    switch (_taskType) {
      case HabitTaskType.timed:
        final m = _positive(_duration, 30, 1440);
        return _limitValue ? strings.underLimit(minutes(m)) : minutes(m);
      case HabitTaskType.negative:
        return strings.avoidIt;
      case HabitTaskType.normal:
        final t = _positive(_target, 1, _targetMax);
        final unit = _unit.text.trim();
        if (unit.isNotEmpty) return '$t $unit';
        return t == 1 ? strings.once : strings.timesValue(t);
    }
  }

  List<String> _goalDetails() => [
        _goalText(),
        if (_countsInUnits && (_stepValue > 1 || _unitValue.isNotEmpty))
          '${strings.eachTapAdds}: $_stepValue${_unitValue.isEmpty ? '' : ' $_unitValue'}',
        if (_sessionValue > 0) _sessionSummary(),
        if (_health != HealthMetric.none) strings.healthSource(_health.label),
        if (_writeHealthValue) strings.saveToHealthConnect,
        if (_taskType == HabitTaskType.negative && _twoDayRule) strings.applyTheDayRule,
      ];

  List<String> _scheduleDetails(BuildContext context) => [
        _scheduleValue.describe(),
        strings.startsOn(DateFormat.yMMMd().format(_startDate)),
        if (_endDate == null)
          strings.noEndDateSet
        else
          strings.endsOn(DateFormat.yMMMd().format(_endDate!)),
        if (!_reminderEnabled)
          strings.noRemindersSet
        else ...[
          '${strings.reminders}: ${_smartValue ? strings.smartFallback(_reminderTime.format(context)) : _reminderTime.format(context)}',
          if (_extraTimes.isNotEmpty)
            _extraTimes.map((time) => TimeOfDay(hour: time.$1, minute: time.$2).format(context)).join(', '),
          if (_partialNudgeEnabled) '${strings.nudgeTime}: ${_partialNudgeTime.format(context)}',
        ],
      ];

  Future<bool?> _confirm({required String title, required String message, required String action}) {
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: Text(strings.cancel)),
          FilledButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: Text(action)),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() {
        _nameError = true;
        _returnToReview = false;
      });
      _showInvalidStep(0);
      return;
    }
    if (!_weekdaysOk) {
      setState(() {
        _weekdayError = true;
        _returnToReview = false;
      });
      _showInvalidStep(2);
      return;
    }
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      _goTo(2);
      _say(strings.invalidEndDate);
      return;
    }
    if (_linkValue == null) {
      setState(() {
        _linkError = true;
        _returnToReview = false;
      });
      _showInvalidStep(3);
      return;
    }
    FocusScope.of(context).unfocus();
    // Lock the draft before permissions or historical-goal dialogs. Duplicate
    // taps must not start another save or create two habits.
    setState(() => _saving = true);
    try {
      await _saveDraft(name);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveDraft(String name) async {
    if (_reminderEnabled) {
      final granted = await HabitNotificationService.instance.requestPermission();
      if (!granted && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(strings.notificationsDenied)),
        );
      }
    }
    if (!mounted) return;
    final schedule = _scheduleValue;
    final newTarget = _taskType == HabitTaskType.timed
        ? _positive(_duration, 30, 1440) * 60
        : _positive(_target, 1, _targetMax);
    var wholeHistory = false;
    final old = widget.habit;
    if (old != null) {
      if (dayKey(_startDate) != dayKey(old.createdAt)) {
        final ok = await _confirm(
          title: strings.confirmStartChange,
          message: strings.startChangeInfo,
          action: strings.confirmChange,
        );
        if (ok != true || !mounted) return;
      }
      final goalChanged = old.taskType != _taskType.index ||
          (old.taskType == HabitTaskType.timed.index ? old.targetDurationSeconds : old.dailyTarget) != newTarget ||
          old.scheduleType != schedule.type.index ||
          old.weekdayMask != schedule.weekdayMask ||
          old.timesPerWeek != schedule.timesPerWeek ||
          old.intervalDays != schedule.intervalDays ||
          old.periodTarget != schedule.periodTarget;
      if (goalChanged) {
        if (!mounted) return;
        final choice = await showDialog<_GoalChange>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(strings.goalChangeTitle),
            content: Text(strings.goalChangeInfo),
            actions: [
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(_GoalChange.cancel), child: Text(strings.cancel)),
              TextButton(onPressed: () => Navigator.of(dialogContext).pop(_GoalChange.allDays), child: Text(strings.allPastDays)),
              FilledButton(onPressed: () => Navigator.of(dialogContext).pop(_GoalChange.fromToday), child: Text(strings.fromToday)),
            ],
          ),
        );
        if (choice == null || choice == _GoalChange.cancel || !mounted) return;
        wholeHistory = choice == _GoalChange.allDays;
      }
    }
    if (!mounted) return;
    final actions = ref.read(habitActionsProvider);
    late final int savedHabitId;
    if (widget.habit == null) {
      final existing = ref.read(habitsProvider).valueOrNull?.length ?? 0;
      savedHabitId = await actions.add(
        name: name,
        category: _category.text,
        iconKey: _icon,
        colorValue: _color.toARGB32(),
        schedule: schedule,
        dailyTarget: _positive(_target, 1, _targetMax),
        sortOrder: existing,
        taskType: _taskType,
        twoDayRule: _twoDayRule,
        targetDurationSeconds: _positive(_duration, 30, 1440) * 60,
        reminderEnabled: _reminderEnabled,
        smartReminders: _smartValue,
        reminderHour: _reminderTime.hour,
        reminderMinute: _reminderTime.minute,
        partialNudgeEnabled: _partialNudgeEnabled,
        partialNudgeHour: _partialNudgeTime.hour,
        partialNudgeMinute: _partialNudgeTime.minute,
        startDate: _startDate,
        healthMetric: _health.index,
        unitLabel: _unitValue,
        stepSize: _stepValue,
        extraReminders: _extraValue,
        sessionSeconds: _sessionValue,
        limitMode: _limitValue,
        linkUrl: _linkValue ?? '',
        writeToHealth: _writeHealthValue,
        endDate: _endDate,
      );
    } else {
      savedHabitId = widget.habit!.id;
      await actions.edit(
        id: widget.habit!.id,
        name: name,
        category: _category.text,
        iconKey: _icon,
        colorValue: _color.toARGB32(),
        schedule: schedule,
        dailyTarget: _positive(_target, 1, _targetMax),
        taskType: _taskType,
        twoDayRule: _twoDayRule,
        targetDurationSeconds: _positive(_duration, 30, 1440) * 60,
        reminderEnabled: _reminderEnabled,
        smartReminders: _smartValue,
        reminderHour: _reminderTime.hour,
        reminderMinute: _reminderTime.minute,
        partialNudgeEnabled: _partialNudgeEnabled,
        partialNudgeHour: _partialNudgeTime.hour,
        partialNudgeMinute: _partialNudgeTime.minute,
        startDate: _startDate,
        applyToWholeHistory: wholeHistory,
        healthMetric: _health.index,
        unitLabel: _unitValue,
        stepSize: _stepValue,
        extraReminders: _extraValue,
        sessionSeconds: _sessionValue,
        limitMode: _limitValue,
        linkUrl: _linkValue ?? '',
        writeToHealth: _writeHealthValue,
        endDate: _endDate,
      );
    }
    if (!mounted) return;
    final db = ref.read(databaseProvider);
    final savedHabit = await (db.select(db.habits)
          ..where((row) => row.id.equals(savedHabitId)))
        .getSingle();
    await HabitNotificationService.instance.syncHabit(
      savedHabit, protections: await db.protectionsNow(), progress: await ReminderData.forHabit(db, savedHabitId),
    );
    if (!mounted) return;
    if (_health != HealthMetric.none) {
      // Fill in today from Health Connect right away; never blocks saving.
      ref.read(healthSyncProvider).syncNow();
    }
    if (!mounted) return;
    if (old == null) {
      // A new habit gets a short celebration before landing on Home.
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
        builder: (_) => HabitCreatedScreen(
          name: name,
          iconKey: _icon,
          color: _color,
          scheduleText: schedule.describe(),
          startDate: _startDate,
          startsToday: dayKey(_startDate) == currentDayKey(),
        ),
      ));
    } else {
      Navigator.of(context).pop();
    }
  }

  static List<String> get _stepTitles => [
    strings.nameHabit,
    strings.setTheGoal,
    strings.chooseASchedule,
    strings.reviewAndCreate,
  ];
  static List<String> get _stepHints => [
    strings.nameHint,
    strings.goalHint,
    strings.scheduleHint,
    strings.reviewHint,
  ];

  static const _durationPresets = [5, 10, 15, 20, 30, 45, 60, 90];

  static List<(ScheduleType, String, String)> get _scheduleChoices => [
    (ScheduleType.daily, strings.everyDay, strings.onceADayEveryDay),
    (ScheduleType.weekdays, strings.specificDays, strings.weekdayHint),
    (ScheduleType.timesPerWeek, strings.weeklyCount, strings.flexibleWeekHint),
    (ScheduleType.everyNDays, strings.everyFewDays, strings.intervalHint),
    (ScheduleType.weekly, strings.weeklyGoal, strings.weeklyGoalHint),
    (ScheduleType.fortnightly, strings.fortnightlyGoal, strings.fortnightlyGoalHint),
    (ScheduleType.monthly, strings.monthlyGoal, strings.monthlyGoalHint),
    (ScheduleType.yearly, strings.yearlyGoal, strings.yearlyGoalHint),
  ];

  @override
  Widget build(BuildContext context) {
    final editing = widget.habit != null;
    final last = _stepIndex == _stepNames.length - 1;
    final stepHeight = (MediaQuery.textScalerOf(context).scale(12) * 2 + 32).clamp(56.0, 105.0).toDouble();
    return PopScope(
      // While creating, Back goes to the previous step before it leaves.
      canPop: !_saving && (editing || (_stepIndex == 0 && !_returnToReview)),
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(editing ? strings.editHabit : strings.newHabit),
          bottom: PreferredSize(
            preferredSize: Size.fromHeight(stepHeight),
            child: _StepTabs(
              labels: _stepNames,
              current: _stepIndex,
              color: _color,
              height: stepHeight,
              onTap: _saving ? null : _selectTab,
            ),
          ),
        ),
        body: AbsorbPointer(
          absorbing: _saving,
          child: AnimatedSwitcher(
            duration: EmberMotion.duration(context, EmberMotion.standard),
            switchInCurve: EmberMotion.curve,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween<Offset>(begin: Offset(_forward ? .06 : -.06, 0), end: Offset.zero).animate(animation),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey(_stepIndex), child: _stepBody(context)),
          ),
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.sm, EmberSpace.page, EmberSpace.lg),
            child: Row(
              children: [
                if (!editing && (_stepIndex > 0 || _returnToReview)) ...[
                  OutlinedButton(
                    key: const Key('step-back'),
                    onPressed: _saving ? null : _back,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
                      child: Text(strings.back),
                    ),
                  ),
                  const SizedBox(width: 12),
                ],
                Expanded(
                  child: FilledButton(
                    key: const Key('primary-action'),
                    onPressed: _saving ? null : (editing || last ? _save : _next),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Text(
                        _saving ? strings.savingHabit
                            : editing ? strings.saveChanges
                            : last ? strings.createHabit
                            : _returnToReview ? strings.returnToReview
                            : strings.continueLabel,
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _stepBody(BuildContext context) {
    final children = switch (_stepIndex) {
      0 => _basicsStep(context),
      1 => _goalStep(context),
      2 => _scheduleStep(context),
      _ => _reviewStep(context),
    };
    return ListView(
      controller: _stepScroll[_stepIndex],
      padding: const EdgeInsets.fromLTRB(EmberSpace.page, EmberSpace.lg, EmberSpace.page, EmberSpace.xl),
      children: [
        _StepHeading(
          title: widget.habit != null && _stepIndex == 3 ? strings.reviewChanges : _stepTitles[_stepIndex],
          hint: widget.habit != null && _stepIndex == 3 ? strings.reviewChangesHint : _stepHints[_stepIndex],
        ),
        ...children,
      ],
    );
  }

  // ---- Step 1: name, look ---------------------------------------------------

  List<Widget> _basicsStep(BuildContext context) {
    final editing = widget.habit != null;
    final habits = ref.watch(allHabitsProvider).valueOrNull;
    final templates = habitTemplates;
    final categories = categoryNames([
      if (habits != null) for (final h in habits) h.category,
      strings.health, strings.learning, strings.work, strings.personal,
    ]).values.toList();
    return [
      const SizedBox(height: 16),
      TextField(
        key: const Key('habit-name'),
        controller: _name,
        autofocus: _nameAutofocus,
        maxLength: 60,
        textCapitalization: TextCapitalization.sentences,
        onChanged: (_) => setState(() => _nameError = false),
        decoration: InputDecoration(
          labelText: strings.habitName,
          errorText: _nameError ? strings.giveYourHabitAName : null,
          errorMaxLines: 3,
        ),
      ),
      const SizedBox(height: 4),
      _HabitPreview(
        key: const Key('habit-preview'),
        name: _name.text.trim(),
        iconKey: _icon,
        color: _color,
        details: [
          _goalText(),
          _scheduleValue.describe(),
          if (_category.text.trim().isNotEmpty) categoryLabel(_category.text),
        ],
      ),
      if (!editing) ...[
        _Label(strings.quickStart),
        SizedBox(
          height: (MediaQuery.textScalerOf(context).scale(13) * 3 + 44).clamp(84.0, 152.0).toDouble(),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: templates.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final t = templates[i];
              return _TemplateCard(
                key: Key('template-${t.id}'),
                template: t,
                onTap: () {
                  EmberHaptics.selection(context);
                  _applyTemplate(t);
                },
              );
            },
          ),
        ),
      ],
      const SizedBox(height: 20),
      TextField(
        key: const Key('habit-category'),
        controller: _category,
        textCapitalization: TextCapitalization.words,
        maxLength: 32,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: strings.categoryOptional,
          hintText: strings.categoryHint,
          prefixIcon: const Icon(Icons.folder_outlined),
          counterText: '',
          suffixIcon: _category.text.isEmpty
              ? null
              : IconButton(
                  tooltip: strings.clearCategory,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => setState(_category.clear),
                ),
        ),
      ),
      const SizedBox(height: 8),
      SizedBox(
        height: 48,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: categories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final label = categories[i];
            return ChoiceChip(
              label: Text(label),
              selected: categoryKey(_category.text) == categoryKey(label),
              onSelected: (selected) => setState(() => _category.text = selected ? label : ''),
            );
          },
        ),
      ),
      _Label(strings.icon),
      IconPicker(selected: _icon, color: _color, onChanged: (key) => setState(() => _icon = key)),
      _Label(strings.colour),
      Wrap(
        spacing: EmberSpace.sm,
        runSpacing: EmberSpace.sm,
        children: [
          for (var i = 0; i < habitPalette.length; i++)
            _ColorSwatch(
              key: Key('colour-$i'),
              color: habitPalette[i],
              selected: _color == habitPalette[i],
              onTap: () {
                if (_color == habitPalette[i]) return;
                EmberHaptics.selection(context);
                setState(() => _color = habitPalette[i]);
              },
            ),
          // A starter or restored habit may use a color outside the palette.
          if (!habitPalette.contains(_color))
            _ColorSwatch(key: const Key('colour-custom'), color: _color, selected: true, onTap: () {}),
        ],
      ),
    ];
  }

  // ---- Step 2: goal ---------------------------------------------------------

  static List<(HabitTaskType, IconData, String, String)> get _typeChoices => [
    (HabitTaskType.normal, Icons.check_circle_outline_rounded, strings.doIt, strings.positiveHabitHint),
    (HabitTaskType.negative, Icons.block_rounded, strings.avoidIt, strings.negativeHabitHint),
    (HabitTaskType.timed, Icons.timer_outlined, strings.timed, strings.timedHabitHint),
  ];

  static String _presetLabel(int minutes) =>
      minutes >= 60 && minutes % 60 == 0 ? strings.hoursValue(minutes ~/ 60) : strings.minutesValue(minutes);

  List<Widget> _goalStep(BuildContext context) {
    final muted = Theme.of(context).textTheme.bodySmall?.copyWith(color: EmberColors.textMuted);
    final fromHealth = _health != HealthMetric.none;
    final targetTitle = _taskType == HabitTaskType.timed
        ? (!fromHealth ? (_limit ? strings.dailyTimeLimit : strings.dailyTimeTarget) : _health.goalLabel)
        : (!fromHealth ? strings.dailyCompletionTarget : _health.goalLabel);
    return [
      _Section(strings.type),
      for (final (type, icon, title, subtitle) in _typeChoices)
        _ChoiceCard(
          key: Key('type-${type.name}'),
          icon: icon,
          title: title,
          subtitle: subtitle,
          selected: _taskType == type,
          color: _color,
          // A habit filled in from a health app has a fixed type.
          enabled: !fromHealth,
          onTap: () => setState(() => _taskType = type),
        ),
      if (fromHealth) Text(strings.healthTypeHint, style: muted),
      if (_taskType == HabitTaskType.negative)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.applyTheDayRule),
          subtitle: Text(strings.twoDayExplanation),
          value: _twoDayRule,
          onChanged: (v) => setState(() => _twoDayRule = v),
        ),
      _Section(targetTitle),
      if (_taskType == HabitTaskType.timed) ...[
        if (!fromHealth)
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final m in _durationPresets)
                ChoiceChip(
                  key: Key('preset-$m'),
                  label: Text(_presetLabel(m)),
                  selected: _positive(_duration, 30, 1440) == m,
                  onSelected: (_) => setState(() => _duration.text = '$m'),
                ),
            ],
          ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('habit-duration'),
          controller: _duration,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            suffixText: strings.minutes,
            helperText: _numberHint(_duration, 30, 1440),
            helperMaxLines: 3,
          ),
        ),
        if (!fromHealth)
          SwitchListTile(
            key: const Key('limit-switch'),
            contentPadding: EdgeInsets.zero,
            title: Text(strings.keepUnderThisTime),
            subtitle: Text(strings.limitExplanation),
            value: _limit,
            onChanged: (v) => setState(() => _limit = v),
          ),
        if (!fromHealth && !_limit) ...[
          _Label(strings.sessionOption),
          TextField(
            key: const Key('session-field'),
            controller: _session,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              suffixText: strings.minutesEach,
              hintText: strings.sessionLengthHint,
            ),
          ),
          if (_sessionValue > 0)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(_sessionSummary(), key: const Key('session-summary'), style: muted),
            ),
        ],
      ] else ...[
        TextField(
          key: const Key('habit-target'),
          controller: _target,
          keyboardType: TextInputType.number,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            suffixText: fromHealth ? _health.goalUnit : (_unitValue.isEmpty ? strings.completionUnits : _unitValue),
            helperText: _numberHint(_target, 1, _targetMax),
            helperMaxLines: 3,
          ),
        ),
        if (!fromHealth && _taskType != HabitTaskType.negative) ...[
          _Label(strings.countedInOptional),
          TextField(
            key: const Key('unit-field'),
            controller: _unit,
            maxLength: 12,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(hintText: strings.mlPagesDoses, counterText: ''),
          ),
          _Label(strings.eachTapAdds),
          TextField(
            key: const Key('step-field'),
            controller: _step,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              suffixText: _unitValue.isEmpty ? null : _unitValue,
              helperText: _numberHint(_step, 1, _targetMax),
              helperMaxLines: 3,
            ),
          ),
          if (countsInMillilitres(_unit.text))
            SwitchListTile(
              key: const Key('health-write-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.saveToHealthConnect),
              subtitle: Text(strings.waterSyncHint),
              value: _writeHealth,
              onChanged: (on) async {
                final messenger = ScaffoldMessenger.of(context);
                setState(() => _writeHealth = on);
                if (on && !await healthWriter.requestWaterPermission() && mounted) {
                  setState(() => _writeHealth = false);
                  messenger.showSnackBar(
                    SnackBar(content: Text(strings.waterSyncDenied)),
                  );
                }
              },
            ),
        ],
      ],
      _Section(strings.fillInAutomatically, optional: true),
      DropdownButtonFormField<HealthMetric>(
        key: const Key('health-metric'),
        isExpanded: true,
        initialValue: _health,
        items: [
          for (final m in HealthMetric.values)
            DropdownMenuItem(
              value: m,
              child: Text(
                m == HealthMetric.none ? strings.noIWillLogItMyself : strings.fromHealth(m.label),
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: (v) => _pickHealth(v ?? _health),
      ),
      if (fromHealth)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            strings.healthHint,
            style: muted,
          ),
        ),
    ];
  }

  // ---- Step 3: schedule -----------------------------------------------------

  Widget _scheduleDetail(ScheduleType type) {
    switch (type) {
      case ScheduleType.daily:
        return const SizedBox.shrink();
      case ScheduleType.weekdays:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: EmberSpace.sm,
                runSpacing: EmberSpace.xs,
                children: [
                  for (final (mask, label) in [
                    (31, strings.selectWeekdays),
                    (96, strings.selectWeekend),
                    (Schedule.allDaysMask, strings.selectAllDays),
                  ])
                    ChoiceChip(
                      key: Key('weekday-preset-$mask'),
                      label: Text(label),
                      selected: _weekdayMask == mask,
                      onSelected: (_) => _chooseWeekdays(mask),
                    ),
                ],
              ),
              Wrap(
                spacing: EmberSpace.xs,
                children: [
                  for (var i = 0; i < 7; i++)
                    FilterChip(
                      key: Key('weekday-$i'),
                      label: Text(weekdayShortNames[i]),
                      selected: (_weekdayMask & (1 << i)) != 0,
                      onSelected: (on) => _chooseWeekdays(
                        on ? _weekdayMask | (1 << i) : _weekdayMask & ~(1 << i),
                      ),
                    ),
                ],
              ),
              if (_weekdayError && _weekdayMask == 0)
                Text(strings.pickAtLeastOneDay, style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ),
        );
      case ScheduleType.timesPerWeek:
        return _NumberSetting(
          label: strings.completionsPerWeek,
          value: _timesPerWeek,
          min: 1,
          max: 7,
          onChanged: (v) => setState(() => _timesPerWeek = v),
        );
      case ScheduleType.everyNDays:
        return _NumberSetting(
          label: strings.repeatEveryNDays,
          value: _intervalDays,
          min: 1,
          max: 365,
          onChanged: (v) => setState(() => _intervalDays = v),
        );
      case ScheduleType.weekly:
      case ScheduleType.fortnightly:
      case ScheduleType.monthly:
      case ScheduleType.yearly:
        return _NumberSetting(
          label: strings.periodGoal,
          value: _periodTarget,
          min: 1,
          max: 366,
          onChanged: (v) => setState(() => _periodTarget = v),
        );
    }
  }

  List<Widget> _scheduleStep(BuildContext context) {
    final end = _endDate;
    return [
      _Section(strings.repeat),
      for (final (type, title, subtitle) in _scheduleChoices) ...[
        _ChoiceCard(
          key: Key('schedule-${type.name}'),
          icon: _scheduleIcon(type),
          title: title,
          subtitle: subtitle,
          selected: _schedule == type,
          color: _color,
          onTap: () => setState(() => _schedule = type),
        ),
        AnimatedSize(
          duration: EmberMotion.duration(context, EmberMotion.standard),
          curve: EmberMotion.curve,
          alignment: Alignment.topCenter,
          child: _schedule == type ? _scheduleDetail(type) : const SizedBox(width: double.infinity),
        ),
      ],
      _Section(strings.dates),
      ListTile(
        key: const Key('start-date'),
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_rounded),
        title: Text(DateFormat('EEEE, d MMM yyyy').format(_startDate)),
        subtitle: Text(strings.startDateHint),
        onTap: _pickStartDate,
      ),
      SwitchListTile(
        key: const Key('end-date-switch'),
        contentPadding: EdgeInsets.zero,
        title: Text(strings.setAnEndDate),
        subtitle: Text(strings.endDateHint),
        value: end != null,
        onChanged: (on) => setState(() => _endDate = on ? addDays(_startDate, 29) : null),
      ),
      if (end != null)
        ListTile(
          key: const Key('end-date'),
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.event_busy_rounded),
          title: Text(DateFormat('EEEE, d MMM yyyy').format(end)),
          subtitle: Text(strings.endDateSummary(_lengthText(end))),
          onTap: _pickEndDate,
        ),
      _Section(strings.reminders),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(strings.dailyReminder),
        subtitle: Text(strings.reminderHint),
        value: _reminderEnabled,
        onChanged: (value) => setState(() => _reminderEnabled = value),
      ),
      if (_reminderEnabled) ...[
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(_smartValue ? strings.fallbackTime : strings.reminderTime),
          subtitle: Text(_reminderTime.format(context)),
          trailing: const Icon(Icons.access_time_rounded),
          onTap: () => _pickReminderTime(nudge: false),
        ),
        if (_smartAvailable)
          SwitchListTile(
            key: const Key('smart-reminders'),
            contentPadding: EdgeInsets.zero,
            title: Text(strings.smartReminders),
            subtitle: Text(strings.smartReminderHint),
            value: _smartReminders,
            onChanged: (value) => setState(() => _smartReminders = value),
          ),
        if (_smartValue)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, size: 18, color: EmberColors.glow),
                const SizedBox(width: 8),
                Expanded(child: Text(_smartStatus(context))),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final t in _extraTimes)
                InputChip(
                  key: Key('extra-${t.$1}-${t.$2}'),
                  label: Text(TimeOfDay(hour: t.$1, minute: t.$2).format(context)),
                  onDeleted: () => setState(() => _extraTimes = [for (final e in _extraTimes) if (e != t) e]),
                ),
              if (_extraTimes.length < maxExtraReminders)
                ActionChip(
                  key: const Key('add-extra-time'),
                  avatar: const Icon(Icons.add_alarm_rounded, size: 18),
                  label: Text(_extraTimes.isEmpty ? strings.addDoseReminder : strings.addAnotherTime),
                  onPressed: _addExtraTime,
                ),
            ],
          ),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(strings.partialProgressNudge),
          subtitle: Text(strings.nudgeHint),
          value: _partialNudgeEnabled,
          onChanged: (value) => setState(() => _partialNudgeEnabled = value),
        ),
        if (_partialNudgeEnabled)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(strings.nudgeTime),
            subtitle: Text(_partialNudgeTime.format(context)),
            trailing: const Icon(Icons.access_time_rounded),
            onTap: () => _pickReminderTime(nudge: true),
          ),
      ],
    ];
  }

  String _lengthText(DateTime end) {
    final days = daysBetween(_startDate, end) + 1;
    return days == 1 ? strings.dayInTotal : strings.daysTotal(days);
  }

  static IconData _scheduleIcon(ScheduleType type) {
    switch (type) {
      case ScheduleType.daily:
        return Icons.today_rounded;
      case ScheduleType.weekdays:
        return Icons.date_range_rounded;
      case ScheduleType.timesPerWeek:
        return Icons.view_week_rounded;
      case ScheduleType.everyNDays:
        return Icons.update_rounded;
      case ScheduleType.weekly:
      case ScheduleType.fortnightly:
      case ScheduleType.monthly:
      case ScheduleType.yearly:
        return Icons.flag_rounded;
    }
  }

  // ---- Step 4: review -------------------------------------------------------

  List<Widget> _reviewStep(BuildContext context) {
    return [
      const SizedBox(height: EmberSpace.lg),
      _HabitPreview(
        key: const Key('habit-preview'),
        name: _name.text.trim(),
        iconKey: _icon,
        color: _color,
        details: const [],
      ),
      _Label(strings.linkOptional),
      TextField(
        key: const Key('link-field'),
        controller: _link,
        keyboardType: TextInputType.url,
        onChanged: (_) => setState(() => _linkError = false),
        decoration: InputDecoration(
          hintText: strings.linkExample,
          helperText: strings.linkHint,
          helperMaxLines: 3,
          errorText: _linkError ? strings.invalidLink : null,
          errorMaxLines: 3,
          prefixIcon: const Icon(Icons.link_rounded),
        ),
      ),
      const SizedBox(height: EmberSpace.lg),
      _ReviewRow(
        key: const Key('review-edit-basics'),
        title: strings.basics,
        icon: Icons.palette_outlined,
        details: [
          _category.text.trim().isEmpty ? strings.noCategorySet : categoryLabel(_category.text),
        ],
        onTap: () => _editFromReview(0),
      ),
      _ReviewRow(
        key: const Key('review-edit-goal'),
        title: strings.goal,
        icon: Icons.flag_outlined,
        details: _goalDetails(),
        onTap: () => _editFromReview(1),
      ),
      _ReviewRow(
        key: const Key('review-edit-schedule'),
        title: strings.schedule,
        icon: Icons.date_range_rounded,
        details: _scheduleDetails(context),
        onTap: () => _editFromReview(2),
      ),
    ];
  }
}

/// A big title and one line of help at the top of each step.
class _StepHeading extends StatelessWidget {
  const _StepHeading({required this.title, required this.hint});
  final String title;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.headlineSmall),
        const SizedBox(height: 4),
        Text(hint, style: textTheme.bodyMedium?.copyWith(color: EmberColors.textMuted)),
      ],
    );
  }
}

/// A numbered, responsive step navigator. Numbers indicate position, not
/// completion: steps may still be visited in any order.
class _StepTabs extends StatelessWidget {
  const _StepTabs({
    required this.labels,
    required this.current,
    required this.color,
    required this.height,
    required this.onTap,
  });
  final List<String> labels;
  final int current;
  final Color color;
  final double height;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = emberReadableForeground(color, [EmberColors.background, EmberColors.surface], minimum: 3);
    final onAccent = emberReadableForeground(EmberColors.onEmber, [accent]);
    return SizedBox(
      height: height,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md),
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++)
              Expanded(
                child: Semantics(
                  label: strings.setupStep(i + 1, labels.length, labels[i]),
                  selected: i == current,
                  button: true,
                  enabled: onTap != null,
                  onTap: onTap == null ? null : () => onTap!(i),
                  excludeSemantics: true,
                  child: InkWell(
                    key: Key('step-tab-$i'),
                    borderRadius: EmberRadius.controlBorder,
                    onTap: onTap == null ? null : () => onTap!(i),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: EmberSpace.xs),
                      child: Column(
                        children: [
                          AnimatedContainer(
                            duration: EmberMotion.duration(context, EmberMotion.quick),
                            width: 22,
                            height: 22,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i == current ? accent : EmberColors.surfaceHigh,
                              border: Border.all(color: i == current ? accent : EmberColors.roles.divider),
                            ),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Text(
                                '${i + 1}',
                                style: text.labelSmall?.copyWith(
                                  color: i == current ? onAccent : EmberColors.textMuted,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 2),
                          Expanded(
                            child: Center(
                              child: Text(
                                labels[i],
                                textAlign: TextAlign.center,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: text.labelMedium?.copyWith(
                                  color: i == current ? EmberColors.text : EmberColors.textMuted,
                                  fontWeight: i == current ? FontWeight.w700 : null,
                                ),
                              ),
                            ),
                          ),
                          AnimatedContainer(
                            duration: EmberMotion.duration(context, EmberMotion.standard),
                            curve: EmberMotion.curve,
                            height: 3,
                            decoration: BoxDecoration(
                              color: i == current ? accent : EmberColors.track,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The steps already show the wizard's position; section headings just
/// describe what the controls below them are for.
class _Section extends StatelessWidget {
  const _Section(this.title, {this.optional = false});
  final String title;
  final bool optional;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: EmberSpace.xl, bottom: EmberSpace.md),
      child: Row(
        children: [
          Expanded(child: Text(title, style: text.titleMedium)),
          if (optional) ...[
            const SizedBox(width: EmberSpace.sm),
            Text(strings.optional, style: text.labelSmall?.copyWith(color: EmberColors.textMuted)),
          ],
        ],
      ),
    );
  }
}

/// A tappable card for choosing one of several options.
class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.color,
    required this.onTap,
    this.enabled = true,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final Color color;
  final VoidCallback onTap;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final accent = emberReadableForeground(color, [EmberColors.surface], minimum: 3);
    final fill = selected
        ? Color.alphaBlend(accent.withValues(alpha: .08), EmberColors.surface)
        : EmberColors.surface;
    final readable = emberReadableForeground(accent, [fill], minimum: 3);
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      child: Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AnimatedContainer(
          duration: EmberMotion.duration(context, EmberMotion.quick),
          curve: EmberMotion.curve,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: EmberRadius.cardBorder,
            border: Border.all(
              color: selected ? readable : EmberColors.roles.divider,
              width: 1.5,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(EmberRadius.card - 2),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: enabled ? () {
                if (!selected) EmberHaptics.selection(context);
                onTap();
              } : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Icon(icon, color: selected ? readable : EmberColors.textMuted),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(subtitle, style: textTheme.bodySmall?.copyWith(color: EmberColors.textMuted)),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      selected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                      color: selected ? readable : EmberColors.textMuted,
                      size: 22,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The draft uses the same quiet surfaces and habit accent as Home. It
/// shows configuration only — no invented streak or completed progress.
class _HabitPreview extends StatelessWidget {
  const _HabitPreview({super.key, required this.name, required this.iconKey, required this.color, required this.details});
  final String name;
  final String iconKey;
  final Color color;
  final List<String> details;

  @override
  Widget build(BuildContext context) {
    final fill = Color.alphaBlend(color.withValues(alpha: .06), EmberColors.surface);
    final accent = emberReadableForeground(color, [fill], minimum: 3);
    final foreground = emberReadableForeground(EmberColors.text, [fill]);
    final muted = emberReadableForeground(EmberColors.textMuted, [fill]);
    final iconFill = Color.alphaBlend(accent.withValues(alpha: .12), fill);
    final text = Theme.of(context).textTheme;
    return AnimatedContainer(
      duration: EmberMotion.duration(context, EmberMotion.standard),
      curve: EmberMotion.curve,
      width: double.infinity,
      padding: const EdgeInsets.all(EmberSpace.md),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: EmberRadius.cardBorder,
        border: Border.all(color: EmberColors.roles.divider),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(strings.habitPreview, style: text.labelSmall?.copyWith(color: muted)),
          const SizedBox(height: EmberSpace.sm),
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: iconFill,
                  shape: BoxShape.circle,
                  border: Border.all(color: accent, width: 2),
                ),
                child: Icon(habitIconFor(iconKey), color: emberReadableForeground(accent, [iconFill], minimum: 3), size: 25),
              ),
              const SizedBox(width: EmberSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name.isEmpty ? strings.yourHabit : name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: text.titleMedium?.copyWith(color: foreground, fontWeight: FontWeight.w700),
                    ),
                    if (details.isNotEmpty) ...[
                      const SizedBox(height: EmberSpace.xs),
                      Text(
                        details.join(' · '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: text.bodySmall?.copyWith(color: muted),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({super.key, required this.template, required this.onTap});
  final HabitTemplate template;
  final VoidCallback onTap;

  String get _detail {
    final t = template;
    if (t.taskType == HabitTaskType.timed) return strings.minutesValue(t.target);
    if (t.taskType == HabitTaskType.negative) return strings.avoidIt;
    if (t.health != HealthMetric.none) return '${t.target} ${t.health.goalUnit}';
    return t.unit.isNotEmpty ? '${t.target} ${t.unit}' : t.target == 1 ? strings.once : strings.timesValue(t.target);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final accent = emberReadableForeground(template.color, [EmberColors.surface], minimum: 3);
    final detail = template.health == HealthMetric.none ? _detail : '$_detail · ${strings.healthSource(template.health.label)}';
    return SizedBox(
      width: 156,
      child: EmberSurface(
        padding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(EmberSpace.sm),
            child: Row(
              children: [
                Icon(habitIconFor(template.iconKey), color: accent, size: 22),
                const SizedBox(width: EmberSpace.sm),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Flexible(child: Text(template.name, style: text.titleSmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                      const SizedBox(height: EmberSpace.xs),
                      Flexible(child: Text(detail, style: text.bodySmall, maxLines: 2, overflow: TextOverflow.ellipsis)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ColorSwatch extends StatelessWidget {
  const _ColorSwatch({super.key, required this.color, required this.selected, required this.onTap});
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hex = (color.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase();
    final label = strings.setupColor('#$hex');
    return Semantics(
      label: label,
      selected: selected,
      button: true,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: label,
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 48,
            height: 48,
            child: Center(
              child: AnimatedContainer(
                duration: EmberMotion.duration(context, EmberMotion.quick),
                curve: EmberMotion.curve,
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected
                        ? emberReadableForeground(EmberColors.text, [color], minimum: 3)
                        : EmberColors.roles.divider,
                    width: selected ? 2 : 1,
                  ),
                ),
                child: selected
                    ? Icon(Icons.check_rounded, color: emberReadableForeground(Colors.white, [color]), size: 22)
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A review section is an explicit shortcut back to the corresponding draft
/// step; it never commits edits or opens any permission dialog.
class _ReviewRow extends StatelessWidget {
  const _ReviewRow({super.key, required this.title, required this.icon, required this.details, required this.onTap});
  final String title;
  final IconData icon;
  final List<String> details;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: EmberSpace.sm),
      child: EmberSurface(
        padding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Semantics(
          button: true,
          label: '${strings.editSetupSection(title)}: ${details.join(', ')}',
          onTap: onTap,
          excludeSemantics: true,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(EmberSpace.md),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: EmberColors.accentText, size: 22),
                  const SizedBox(width: EmberSpace.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: text.titleSmall),
                        const SizedBox(height: EmberSpace.xs),
                        Text(details.join('\n'), style: text.bodySmall),
                      ],
                    ),
                  ),
                  const SizedBox(width: EmberSpace.sm),
                  Icon(Icons.edit_outlined, size: 18, color: EmberColors.textMuted),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.value);
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: EmberSpace.xl, bottom: EmberSpace.sm),
        child: Text(value, style: Theme.of(context).textTheme.titleSmall),
      );
}

class _NumberSetting extends StatelessWidget {
  const _NumberSetting({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });
  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;
  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              onPressed: value > min ? () => onChanged(value - 1) : null,
              icon: const Icon(Icons.remove_circle_outline),
            ),
            Text('$value'),
            IconButton(
              onPressed: value < max ? () => onChanged(value + 1) : null,
              icon: const Icon(Icons.add_circle_outline),
            ),
          ],
        ),
      );
}

enum _GoalChange { cancel, fromToday, allDays }

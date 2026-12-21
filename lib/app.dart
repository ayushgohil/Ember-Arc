import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/day.dart';
import 'l10n/language.dart';
import 'l10n/strings.dart';
import 'notifications/habit_notification_service.dart';
import 'data/database.dart';
import 'data/providers.dart';
import 'data/reminder_data.dart';
import 'core/streak.dart';
import 'health/health_sync.dart';
import 'security/app_lock.dart';
import 'theme/ember_theme.dart';
import 'theme/interaction_controller.dart';
import 'theme/theme_controller.dart';
import 'ui/common/ember_motion.dart';
import 'ui/common/ember_navigation.dart';
import 'ui/welcome/welcome_screen.dart';
import 'ui/timer/timer_screen.dart';
import 'widgets/home_screen_widget.dart';
import 'widgets/widget_cards.dart';
import 'widgets/launcher_shortcuts.dart';

final _navigatorKey = GlobalKey<NavigatorState>();
final _messengerKey = GlobalKey<ScaffoldMessengerState>();

class EmberApp extends ConsumerStatefulWidget {
  const EmberApp({super.key});

  @override
  ConsumerState<EmberApp> createState() => _EmberAppState();
}

class _EmberAppState extends ConsumerState<EmberApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    useLanguage(ref.read(effectiveLanguageProvider));
    ref.listenManual<AppLanguage>(effectiveLanguageProvider, (_, next) {
      useLanguage(next);
      _repaintEverything();
      _onTodayChanged(ref.read(liveTodayViewsProvider));
      _translateTimers();
    });
    LauncherShortcuts.instance.initialize(_onShortcut);
    _syncHealth();
    HomeScreenWidget.instance.registerTaps();
    ref.listenManual<EmberPalette>(activePaletteProvider, (_, __) => _repaintEverything());
    ref.listenManual<InteractionPreferences>(interactionPreferencesProvider, (previous, next) {
      if (previous?.highContrast != next.highContrast) _repaintEverything();
    });
    ref.listenManual<AsyncValue<List<HabitView>>>(
      liveTodayViewsProvider,
      (_, next) => _onTodayChanged(next),
      fireImmediately: true,
    );
  }

  @override
  void didChangeLocales(List<Locale>? locales) {
    ref.read(systemLanguageProvider.notifier).state =
        deviceLanguage(locales ?? WidgetsBinding.instance.platformDispatcher.locales);
  }

  Future<void> _translateTimers() async {
    final db = ref.read(databaseProvider);
    final active = ref.read(habitsProvider).valueOrNull ?? const <Habit>[];
    for (final timer in await db.select(db.activeTimers).get()) {
      final habit = active.where((h) => h.id == timer.habitId).firstOrNull;
      if (habit == null || !mounted) continue;
      await HabitNotificationService.instance.showTimer(
        habit, AppDatabase.stateOf(timer), alerts: await db.timerAlerts(habit.id, DateTime.now()),
      );
    }
  }

  @override
  void didChangePlatformBrightness() {
    ref.read(systemBrightnessProvider.notifier).state = WidgetsBinding.instance.platformDispatcher.platformBrightness;
  }

  @override
  void didChangeAccessibilityFeatures() {
    // The Android contrast preference can change while a route stays open.
    if (!mounted) return;
    setState(() {});
    _repaintEverything();
  }

  /// Colours are read as widgets build, so after the look changes every widget
  /// is asked to build again (the same trick Flutter uses for hot reload).
  void _repaintEverything() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      void visit(Element element) {
        element.markNeedsBuild();
        element.visitChildren(visit);
      }

      (context as Element).visitChildren(visit);
    });
  }

  /// A shortcut tapped before the habits have loaded waits here.
  int? _pendingShortcut;

  void _onShortcut(int habitId) {
    final views = ref.read(liveTodayViewsProvider).valueOrNull;
    if (views == null) {
      _pendingShortcut = habitId;
      return;
    }
    _pendingShortcut = null;
    final view = views.where((v) => v.habit.id == habitId).firstOrNull;
    if (view == null) return;
    if (view.habit.taskType == HabitTaskType.timed.index) {
      _navigatorKey.currentState?.push(MaterialPageRoute<void>(builder: (_) => TimerScreen(habitId: habitId)));
      return;
    }
    if (view.isDone) return;
    ref.read(habitActionsProvider).tap(view, currentDay());
    _messengerKey.currentState?.showSnackBar(SnackBar(content: Text(strings.loggedHabit(view.habit.name))));
  }

  /// Keeps the home-screen widget and launcher shortcuts in step with today.
  void _onTodayChanged(AsyncValue<List<HabitView>> next) {
    final views = next.valueOrNull;
    if (views == null) return;
    final today = currentDay();
    HomeScreenWidget.instance.sync(views, today);
    WidgetCards.instance.sync(ref.read(databaseProvider), today, views: views);
    _resyncRemindersIfChanged();
    LauncherShortcuts.instance.sync(views, today);
    final pending = _pendingShortcut;
    if (pending != null) _onShortcut(pending);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The calendar day the app last saw as "today".
  DateTime _lastToday = currentDay();

  /// Rolls "today" over when the app is reopened after midnight.
  ///
  /// Only a selection that was showing the old "today" moves forward. If the
  /// person was reviewing or logging a past day, resuming the app must not
  /// bounce them back to today.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _reminderFingerprint = null;
    _refreshTimers();
    _syncHealth();
    // The day may have changed while the app was away.
    ref.invalidate(liveTodayViewsProvider);
    final today = currentDay();
    if (today == _lastToday) return;
    if (ref.read(todayProvider) == _lastToday) {
      ref.read(todayProvider.notifier).state = today;
    }
    _lastToday = today;
  }

  /// Notification buttons (Pause / Save) change the database from another
  /// isolate, which the open app can't see, so re-read the timers on resume.
  void _refreshTimers() {
    try {
      final db = ref.read(databaseProvider);
      db.markTablesUpdated([db.activeTimers, db.completions]);
    } catch (_) {}
  }

  /// Pulls steps, workouts and sleep for habits linked to Health Connect.
  void _syncHealth() {
    ref.read(healthSyncProvider).syncNow();
  }

  String? _reminderFingerprint;

  /// Reminders depend on which habits are finished today and on each habit's
  /// reminder and schedule settings, so schedule them again when those change.
  void _resyncRemindersIfChanged() {
    // Include future starts too. They need alarms even before they appear on Home.
    final habits = ref.read(habitsProvider).valueOrNull;
    final protections = ref.read(protectionsProvider).valueOrNull;
    final logs = ref.read(completionsProvider).valueOrNull;
    if (habits == null || protections == null || logs == null) return;
    final now = DateTime.now();
    final enabledIds = {for (final habit in habits) if (habit.reminderEnabled) habit.id};
    // In particular, a reminder-free app does not need another full history
    // pass when a habit is logged. Still sync the complete habit list so a
    // reminder that was just disabled is cancelled.
    final progress = enabledIds.isEmpty
        ? const <int, ReminderData>{}
        : ReminderData.group(logs.where((log) => enabledIds.contains(log.habitId)), now);
    final fingerprint = [
      strings.name, currentDayKey(now), dayStartOffsetMinutes,
      for (final p in protections) '${p.habitId}:${p.startsOn}:${p.endsOn}',
      for (final h in habits)
        if (h.reminderEnabled) ...[
          h.id, h.hashCode,
          if (h.smartReminders) ...[progress[h.id]?.amount, progress[h.id]?.checkIns]
          else (progress[h.id] ?? const ReminderData()).done(h),
        ],
    ].join('|');
    if (fingerprint == _reminderFingerprint) return;
    _reminderFingerprint = fingerprint;
    ref.read(reminderRefreshProvider).syncAll(habits, protections: protections, progress: progress);
  }

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(activePaletteProvider);
    final interaction = ref.watch(interactionPreferencesProvider);
    final highContrast = interaction.highContrast ||
        WidgetsBinding.instance.platformDispatcher.accessibilityFeatures.highContrast;
    EmberColors.use(palette, highContrast: highContrast);
    final reduceNavigation = interaction.reduceMotion || EmberMotion.reduced(context);
    return MaterialApp(
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      title: 'Ember Arc',
      locale: Locale(ref.watch(effectiveLanguageProvider).name),
      supportedLocales: supportedLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: emberTheme(palette).copyWith(
        pageTransitionsTheme: emberPageTransitionsTheme(reduceMotion: reduceNavigation),
      ),
      themeAnimationDuration: reduceNavigation || highContrast ? Duration.zero : EmberMotion.standard,
      themeAnimationCurve: EmberMotion.curve,
      builder: (context, child) => EmberInteractionScope(
        preferences: interaction,
        child: LockGate(child: child ?? const SizedBox.shrink()),
      ),
      home: const WelcomeGate(),
    );
  }
}

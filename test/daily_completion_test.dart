import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/ui/common/ember_motion.dart';
import 'package:ember/ui/home/daily_completion_banner.dart';
import 'package:ember/ui/home/habit_log_feedback.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

typedef _BannerModel = ({
  bool visible, bool requested, bool reduced, bool ticking, String day,
});

_BannerModel _model({
  bool visible = false,
  bool requested = false,
  bool reduced = false,
  bool ticking = true,
  String day = 'today',
}) => (
  visible: visible, requested: requested, reduced: reduced, ticking: ticking, day: day,
);

Future<ValueNotifier<_BannerModel>> _mount(
  WidgetTester tester, _BannerModel initial,
) async {
  final model = ValueNotifier(initial);
  addTearDown(model.dispose);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: ValueListenableBuilder<_BannerModel>(
        valueListenable: model,
        builder: (context, value, _) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: value.reduced),
          child: TickerMode(
            enabled: value.ticking,
            child: DailyCompletionBanner(
              key: ValueKey(value.day),
              visible: value.visible,
              requested: value.requested,
            ),
          ),
        ),
      ),
    ),
  ));
  return model;
}

DailySparkPainter _spark(WidgetTester tester) =>
    tester.widget<CustomPaint>(find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.foregroundPainter is DailySparkPainter,
    )).foregroundPainter! as DailySparkPainter;

void main() {
  testWidgets('explicit completion plays one bounded burst and leaves the static summary', (tester) async {
    final model = await _mount(tester, _model());
    expect(find.text('All sparks lit'), findsNothing);
    model.value = _model(visible: true, requested: true);
    await tester.pump();
    expect(find.text('All sparks lit'), findsOneWidget);
    expect(_spark(tester).animation.value, 0);
    await tester.pump(const Duration(milliseconds: 320));
    expect(_spark(tester).strength, greaterThan(0));
    await tester.pump(EmberMotion.dailyCompletion);
    expect(_spark(tester).strength, 0);
    expect(_spark(tester).animation.isCompleted, isTrue);

    // Rebuilding or restoring the same completion is never another request.
    model.value = _model(visible: true, requested: true);
    await tester.pumpAndSettle();
    expect(_spark(tester).animation.isCompleted, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved stream and explicit reward may arrive in either order', (tester) async {
    final model = await _mount(tester, _model());
    // First the request; the database stream is still showing the old state.
    model.value = _model(requested: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('All sparks lit'), findsNothing);
    model.value = _model(visible: true, requested: true);
    await tester.pump();
    expect(_spark(tester).strength, greaterThan(0));
    await tester.pumpAndSettle();

    // A different day starts quiet. If its saved state arrives first, wait
    // for the explicit request rather than treating it as a celebration.
    model.value = _model(day: 'next-day', visible: true);
    await tester.pumpAndSettle();
    expect(_spark(tester).strength, 0);
    model.value = _model(day: 'next-day', visible: true, requested: true);
    await tester.pump();
    expect(_spark(tester).animation.value, 0);
    await tester.pump(const Duration(milliseconds: 320));
    expect(_spark(tester).strength, greaterThan(0));
    await tester.pumpAndSettle();
  });

  testWidgets('undo interrupts the effect, redo and historic dates stay quiet', (tester) async {
    final model = await _mount(tester, _model());
    model.value = _model(visible: true, requested: true);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(_spark(tester).strength, greaterThan(0));

    model.value = _model(requested: true);
    await tester.pumpAndSettle();
    expect(find.text('All sparks lit'), findsNothing);
    model.value = _model(visible: true, requested: true);
    await tester.pump();
    expect(_spark(tester).strength, 0);

    model.value = _model(visible: true, day: 'yesterday');
    await tester.pump();
    expect(_spark(tester).strength, 0);
    model.value = _model(visible: true, requested: true);
    await tester.pump();
    expect(_spark(tester).strength, 0);
  });

  testWidgets('reduced motion, hidden routes and preference changes settle the effect', (tester) async {
    final model = await _mount(tester, _model(reduced: true));
    model.value = _model(visible: true, requested: true, reduced: true);
    await tester.pump();
    expect(_spark(tester).animation.isCompleted, isTrue);
    model.value = _model(visible: true, requested: true);
    await tester.pump();
    expect(_spark(tester).strength, 0);

    model.value = _model(day: 'next-day');
    await tester.pump();
    model.value = _model(visible: true, requested: true, day: 'next-day');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(_spark(tester).strength, greaterThan(0));
    model.value = _model(visible: true, requested: true, day: 'next-day', ticking: false);
    await tester.pump();
    expect(_spark(tester).strength, 0);
    model.value = _model(visible: true, requested: true, day: 'next-day');
    await tester.pumpAndSettle();
    expect(_spark(tester).strength, 0);

    model.value = _model(day: 'another-day');
    await tester.pump();
    model.value = _model(visible: true, requested: true, day: 'another-day');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 320));
    expect(_spark(tester).strength, greaterThan(0));
    model.value = _model(visible: true, requested: true, day: 'another-day', reduced: true);
    await tester.pump();
    expect(_spark(tester).strength, 0);
  });

  testWidgets('Home rewards the last due goal, not off days or past logs, once per day',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    final today = currentDay();
    final yesterday = addDays(today, -1);
    final db = await startApp(tester, seed: (db) async {
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Read', iconKey: 'book', colorValue: 0xFFFF7848,
        createdAt: Value(addDays(yesterday, -1)),
      ));
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Water', iconKey: 'water', colorValue: 0xFF3DA5FF,
        dailyTarget: const Value(2), createdAt: Value(addDays(yesterday, -1)),
      ));
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Swim', iconKey: 'water', colorValue: 0xFF3DA5FF,
        scheduleType: Value(ScheduleType.weekdays.index),
        weekdayMask: Value(1 << (today.weekday % 7)),
        createdAt: Value(addDays(yesterday, -1)),
      ));
    });
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    String? rewardDay() => container.read(dailyCelebrationDayProvider);
    Finder tile(String name) => find.byWidgetPredicate(
      (widget) => widget is HabitTile && widget.name == name,
    );
    Future<void> tap(String name) async {
      await tester.ensureVisible(tile(name));
      await tester.pumpAndSettle();
      await tester.tap(tile(name));
      await settle(tester);
    }

    container.read(todayProvider.notifier).state = yesterday;
    await settle(tester);
    await tap('Read');
    await tap('Water');
    await tap('Water');
    expect(find.text('All sparks lit'), findsOneWidget);
    expect(rewardDay(), isNull);
    expect(_spark(tester).strength, 0);

    container.read(todayProvider.notifier).state = today;
    await settle(tester);
    await tap('Read');
    await tap('Water');
    expect(rewardDay(), isNull);
    expect(find.text('All sparks lit'), findsNothing);
    await tap('Water');
    expect(rewardDay(), dayKey(today));
    expect(find.text('All sparks lit'), findsOneWidget);
    expect(find.text(strings.dailyGoalsComplete), findsOneWidget);
    expect(_spark(tester).strength, 0);

    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(find.text('All sparks lit'), findsNothing);
    await tap('Water');
    expect(find.text('All sparks lit'), findsOneWidget);
    expect(find.text(strings.dailyGoalsComplete), findsNothing);
    expect(_spark(tester).strength, 0);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('already completed days and a passive saved update never request a burst',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    final today = currentDay();
    late int id;
    final db = await startApp(tester, seed: (db) async {
      id = await db.insertHabit(HabitsCompanion.insert(
        name: 'Read', iconKey: 'book', colorValue: 0xFFFF7848,
        createdAt: Value(addDays(today, -1)),
      ));
      await db.setCompletion(habitId: id, day: dayKey(today), amount: 1);
    });
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    expect(find.text('All sparks lit'), findsOneWidget);
    expect(_spark(tester).strength, 0);
    expect(container.read(dailyCelebrationDayProvider), isNull);
    await tester.runAsync(() => db.setCompletion(habitId: id, day: dayKey(today), amount: 0));
    await settle(tester);
    expect(find.text('All sparks lit'), findsNothing);
    await tester.runAsync(() => db.setCompletion(habitId: id, day: dayKey(today), amount: 1));
    await settle(tester);
    expect(find.text('All sparks lit'), findsOneWidget);
    expect(_spark(tester).strength, 0);
    expect(container.read(dailyCelebrationDayProvider), isNull);
    expect(find.text(strings.dailyGoalsComplete), findsNothing);
    await shutDown(tester, db);
  });
}

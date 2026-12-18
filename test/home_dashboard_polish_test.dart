import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/l10n/language.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/theme/ember_theme.dart';
import 'package:ember/theme/theme_controller.dart';
import 'package:ember/ui/common/ember_motion.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:ember/ui/home/home_day_overview.dart';
import 'package:ember/ui/home/ring_painter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

typedef _DayModel = ({int done, int total, String day, bool reduced});

double _dayProgress(WidgetTester tester) => tester.widget<LinearProgressIndicator>(
  find.byKey(const Key('day-progress')),
).value!;

void main() {
  testWidgets('day progress starts saved, retargets, and switches dates without replay', (tester) async {
    final state = ValueNotifier<_DayModel>(
      (done: 1, total: 4, day: 'today', reduced: false),
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<_DayModel>(
          valueListenable: state,
          builder: (context, model, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: model.reduced),
            child: HomeDayOverview(
              key: ValueKey(model.day),
              done: model.done,
              total: model.total,
            ),
          ),
        ),
      ),
    ));
    expect(_dayProgress(tester), .25);
    expect(find.text('1 of 4 due habits done'), findsOneWidget);
    state.value = (done: 3, total: 4, day: 'today', reduced: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final visible = _dayProgress(tester);
    expect(visible, greaterThan(.25));
    expect(visible, lessThan(.75));
    expect(tester.widget<LinearProgressIndicator>(
      find.byKey(const Key('day-progress')),
    ).semanticsValue, '75%');

    state.value = (done: 2, total: 4, day: 'today', reduced: false);
    await tester.pump();
    expect(_dayProgress(tester), closeTo(visible, .001));
    await tester.pump(EmberMotion.progress);
    expect(_dayProgress(tester), .5);

    state.value = (done: 4, total: 4, day: 'yesterday', reduced: false);
    await tester.pump();
    expect(_dayProgress(tester), 1);
    state.value = (done: 0, total: 4, day: 'yesterday', reduced: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(_dayProgress(tester), greaterThan(0));
    state.value = (done: 0, total: 4, day: 'yesterday', reduced: true);
    await tester.pump();
    expect(_dayProgress(tester), 0);
  });

  testWidgets('a day with no due habits is not a completed or empty progress bar', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: HomeDayOverview(done: 0, total: 0)),
    ));
    expect(find.text('No habits due on this day'), findsOneWidget);
    expect(find.byKey(const Key('day-progress')), findsNothing);
    expect(find.text('100%'), findsNothing);
  });

  testWidgets('card status is accessible and pale habit colors remain visible on light theme', (tester) async {
    final previous = EmberColors.palette;
    final palette = paletteById('cream');
    EmberColors.use(palette);
    addTearDown(() => EmberColors.use(previous));
    var taps = 0;
    var holds = 0;
    await tester.pumpWidget(MaterialApp(
      theme: emberTheme(palette),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 120,
            child: HabitTile(
              name: 'Drink enough water',
              icon: Icons.water_drop_rounded,
              color: const Color(0xFFF4F1EA),
              progress: .5,
              streakLabel: '3d',
              streakActive: true,
              statusLabel: '2 / 4',
              onTap: () => taps++,
              onLongPress: () => holds++,
            ),
          ),
        ),
      ),
    ));
    expect(find.text('2 / 4'), findsOneWidget);
    final semantic = tester.widgetList<Semantics>(find.descendant(
      of: find.byType(HabitTile), matching: find.byType(Semantics),
    )).firstWhere((widget) => widget.properties.label == 'Drink enough water');
    expect(semantic.properties.value, '50% · Streak 3d · 2 / 4');
    final painter = tester.widget<CustomPaint>(find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is RingPainter,
    )).painter! as RingPainter;
    final foreground = painter.color.computeLuminance();
    final background = palette.surface.computeLuminance();
    expect((background + .05) / (foreground + .05), greaterThanOrEqualTo(3));
    await tester.tap(find.byType(HabitTile));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(HabitTile));
    await tester.pumpAndSettle();
    expect(taps, 1);
    expect(holds, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Home cards show saved count and off-day status on a compact accessible layout',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    final day = currentDay();
    final db = await startApp(tester, seed: (db) async {
      final water = await db.insertHabit(HabitsCompanion.insert(
        name: 'Water', iconKey: 'water', colorValue: 0xFF3DA5FF,
        category: const Value('Health'),
        dailyTarget: const Value(4), createdAt: Value(addDays(day, -1)),
      ));
      await db.setCompletion(habitId: water, day: dayKey(day), amount: 2);
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Read a chapter of a long book', iconKey: 'book', colorValue: 0xFFF4F1EA,
        category: const Value('Learning'),
        createdAt: Value(addDays(day, -1)),
        scheduleType: Value(ScheduleType.weekdays.index),
        weekdayMask: Value(1 << (day.weekday % 7)),
      ));
    });
    final water = find.byWidgetPredicate(
      (widget) => widget is HabitTile && widget.name == 'Water',
    );
    final read = find.byWidgetPredicate(
      (widget) => widget is HabitTile && widget.name == 'Read a chapter of a long book',
    );
    expect(tester.widget<HabitTile>(water).statusLabel, '2 / 4');
    expect(tester.widget<HabitTile>(read).statusLabel, 'Off day');
    expect(find.text('0 of 1 due habits done'), findsOneWidget);

    tester.view.physicalSize = const Size(320, 800);
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => useLanguage(AppLanguage.en));
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    await tester.runAsync(() => container.read(themeIdProvider.notifier).select('cream'));
    await tester.runAsync(() => container.read(languageProvider.notifier).select(AppLanguage.gu));
    await settle(tester);
    expect(find.byKey(const Key('home-date-picker')), findsOneWidget);
    expect(find.text(AppLanguage.gu.dueSummary(0, 1)), findsOneWidget);
    expect(tester.takeException(), isNull);

    // The compact grid drops to one card per row rather than squeezing text.
    await tester.scrollUntilVisible(
      water,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tester.getSize(water).width, greaterThan(200));
    await tester.scrollUntilVisible(
      read,
      180,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<HabitTile>(read).statusLabel, AppLanguage.gu.offDay);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

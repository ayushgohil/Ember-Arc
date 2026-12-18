import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/ui/common/ember_motion.dart';
import 'package:ember/ui/home/habit_completion_painter.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:ember/ui/home/ring_painter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

typedef _TileModel = ({
  double progress,
  bool reduced,
  bool celebrate,
  bool ticking,
  String identity,
});

_TileModel _model(
  double progress, {
  bool reduced = false,
  bool celebrate = true,
  bool ticking = true,
  String identity = 'today',
}) => (
  progress: progress,
  reduced: reduced,
  celebrate: celebrate,
  ticking: ticking,
  identity: identity,
);

Future<ValueNotifier<_TileModel>> _mount(WidgetTester tester, _TileModel initial) async {
  final model = ValueNotifier(initial);
  addTearDown(model.dispose);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: ValueListenableBuilder<_TileModel>(
        valueListenable: model,
        builder: (context, state, _) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: state.reduced),
          child: TickerMode(
            enabled: state.ticking,
            child: Center(
              child: SizedBox(
                width: 120,
                child: HabitTile(
                  key: ValueKey(state.identity),
                  name: 'Read',
                  icon: Icons.book_rounded,
                  color: Colors.orange,
                  progress: state.progress,
                  celebrateCompletion: state.celebrate,
                  streakLabel: '2d',
                  streakActive: true,
                  onTap: () {},
                  onLongPress: () {},
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  ));
  return model;
}

HabitCheckPainter _mark(WidgetTester tester, {Finder? tile}) {
  final finder = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is HabitCheckPainter,
  );
  return tester.widget<CustomPaint>(
    tile == null ? finder : find.descendant(of: tile, matching: finder),
  ).painter! as HabitCheckPainter;
}

HabitCompletionHaloPainter _halo(WidgetTester tester, {Finder? tile}) {
  final finder = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.foregroundPainter is HabitCompletionHaloPainter,
  );
  return tester.widget<CustomPaint>(
    tile == null ? finder : find.descendant(of: tile, matching: finder),
  ).foregroundPainter! as HabitCompletionHaloPainter;
}

double _ring(WidgetTester tester) => (tester.widget<CustomPaint>(
  find.byWidgetPredicate((widget) => widget is CustomPaint && widget.painter is RingPainter),
).painter! as RingPainter).progress;

void main() {
  testWidgets('partial progress is quiet and a positive goal draws the check and fades the halo once', (tester) async {
    final model = await _mount(tester, _model(.25));
    model.value = _model(.5);
    await tester.pumpAndSettle();
    expect(_ring(tester), closeTo(.5, .001));
    expect(_halo(tester).strength, 0);
    expect(_mark(tester).animation.value, 1);

    model.value = _model(1);
    await tester.pump();
    expect(_mark(tester).drawProgress, 0);
    await tester.pump(const Duration(milliseconds: 300));
    expect(_mark(tester).drawProgress, greaterThan(0));
    expect(_mark(tester).drawProgress, lessThan(1));
    expect(_halo(tester).strength, greaterThan(0));
    expect(_ring(tester), greaterThan(.5));
    expect(_ring(tester), lessThan(1));

    await tester.pump(EmberMotion.habitCompletion);
    expect(_ring(tester), 1);
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
    // An unchanged completion never restarts the ticker.
    model.value = _model(1);
    await tester.pump();
    expect(_mark(tester).animation.isCompleted, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('undo interrupts a completion and the next real goal can celebrate again', (tester) async {
    final model = await _mount(tester, _model(.5));
    model.value = _model(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    final mid = _ring(tester);
    final partialCheck = _mark(tester).drawProgress;
    expect(_halo(tester).strength, greaterThan(0));

    model.value = _model(.5);
    await tester.pump();
    expect(_halo(tester).strength, 0);
    expect(_mark(tester).drawProgress, closeTo(partialCheck, .001));
    expect(_ring(tester), closeTo(mid, .001));
    expect(tester.widget<AnimatedOpacity>(find.byKey(const Key('habit-completion-check-opacity'))).opacity, 0);
    await tester.pumpAndSettle();
    expect(_ring(tester), closeTo(.5, .001));
    expect(_halo(tester).strength, 0);

    model.value = _model(1);
    await tester.pump();
    expect(_mark(tester).drawProgress, 0);
    await tester.pumpAndSettle();
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
  });

  testWidgets('already completed and replaced tiles never replay a goal animation', (tester) async {
    final model = await _mount(tester, _model(1));
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
    // Browsing a different day or changing the target replaces the ring key.
    model.value = _model(.3, identity: 'other-day');
    await tester.pump();
    model.value = _model(1, identity: 'today');
    await tester.pump();
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
    expect(_ring(tester), 1);
  });

  testWidgets('reduced motion and limit goals show the check without the pulse', (tester) async {
    final model = await _mount(tester, _model(.3, reduced: true));
    model.value = _model(1, reduced: true);
    await tester.pump();
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
    expect(_ring(tester), 1);

    model.value = _model(0, celebrate: false, identity: 'limit');
    await tester.pump();
    model.value = _model(1, celebrate: false, identity: 'limit');
    await tester.pump();
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
    await tester.pumpAndSettle();
    expect(_ring(tester), 1);
  });

  testWidgets('turning reduced motion on or hiding the route settles an in-flight effect', (tester) async {
    final model = await _mount(tester, _model(.4));
    model.value = _model(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_halo(tester).strength, greaterThan(0));

    model.value = _model(1, reduced: true);
    await tester.pump();
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
    expect(_ring(tester), 1);
    model.value = _model(1);
    await tester.pump();
    expect(_mark(tester).drawProgress, 1);

    model.value = _model(.4);
    await tester.pumpAndSettle();
    model.value = _model(1);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(_halo(tester).strength, greaterThan(0));
    model.value = _model(1, ticking: false);
    await tester.pump();
    expect(_mark(tester).drawProgress, 1);
    expect(_halo(tester).strength, 0);
    model.value = _model(1);
    await tester.pumpAndSettle();
    expect(_halo(tester).strength, 0);
  });

  testWidgets('Home logs use one haptic per action and browsing history does not replay it', (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final calls = <String?>[];
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments as String?);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final yesterday = addDays(currentDay(), -1);
    final db = await startApp(tester, seed: (db) async {
      final water = await db.insertHabit(HabitsCompanion.insert(
        name: 'Water',
        iconKey: 'water',
        colorValue: 0xFF3DA5FF,
        dailyTarget: const Value(2),
        createdAt: Value(addDays(yesterday, -1)),
      ));
      final read = await db.insertHabit(HabitsCompanion.insert(
        name: 'Read',
        iconKey: 'book',
        colorValue: 0xFFFF7848,
        createdAt: Value(addDays(yesterday, -1)),
      ));
      await db.setCompletion(habitId: water, day: dayKey(yesterday), amount: 2);
      await db.setCompletion(habitId: read, day: dayKey(yesterday), amount: 1);
    });
    calls.clear();
    Finder tile(String name) => find.byWidgetPredicate(
      (widget) => widget is HabitTile && widget.name == name,
    );

    Future<void> tap(String name) async {
      await tester.ensureVisible(tile(name));
      await tester.tap(tile(name));
      await settle(tester);
    }

    await tap('Water');
    expect(calls, ['HapticFeedbackType.selectionClick']);
    await tap('Water');
    expect(calls, ['HapticFeedbackType.selectionClick', 'HapticFeedbackType.mediumImpact']);
    await tap('Read');
    expect(calls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.heavyImpact',
    ]);

    // The last goal's snackbar undo reverses it and does not celebrate again.
    await tester.tap(find.text('Undo'));
    await settle(tester);
    expect(calls.last, 'HapticFeedbackType.selectionClick');
    expect(calls, hasLength(4));
    expect(tester.widget<HabitTile>(tile('Read')).progress, 0);

    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    container.read(todayProvider.notifier).state = yesterday;
    await tester.pump();
    expect(tester.widget<HabitTile>(tile('Read')).progress, 1);
    expect(_mark(tester, tile: tile('Read')).drawProgress, 1);
    expect(_halo(tester, tile: tile('Read')).strength, 0);
    expect(calls, hasLength(4));
    await settle(tester);
    await shutDown(tester, db);
  });
}

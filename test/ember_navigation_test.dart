import 'package:ember/theme/interaction_controller.dart';
import 'package:ember/ui/common/ember_motion.dart';
import 'package:ember/ui/common/ember_navigation.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:ember/ui/stats/habit_stats_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show startApp, settle, shutDown;

const grid = (habitId: 1, day: '2026-01-01', origin: HabitHeroOrigin.grid);
const upNext = (habitId: 1, day: '2026-01-01', origin: HabitHeroOrigin.upNext);
const flightKey = Key('habit-shared-flight');

Widget _icon(HabitHeroTag tag, {double size = 32}) => HabitSharedIcon(
  tag: tag,
  icon: Icons.book_rounded,
  color: Colors.orange,
  size: size,
);

void main() {
  test('Android uses the native predictive-back builder and shared timings', () {
    final normal = emberPageTransitionsTheme().builders[TargetPlatform.android]!;
    expect(normal, isA<PredictiveBackPageTransitionsBuilder>());
    expect(normal.transitionDuration, EmberMotion.pageEnter);
    expect(normal.reverseTransitionDuration, EmberMotion.pageExit);
    final reduced = emberPageTransitionsTheme(reduceMotion: true).builders[TargetPlatform.android]!;
    expect(reduced.transitionDuration, Duration.zero);
    expect(reduced.reverseTransitionDuration, Duration.zero);
    expect(grid, isNot(upNext));
    expect(grid, isNot((habitId: 1, day: '2026-01-02', origin: HabitHeroOrigin.grid)));
  });

  for (final reduced in [false, true]) {
    testWidgets('route round trip and source-specific Hero (reduced: $reduced)', (tester) async {
      late MaterialPageRoute<void> route;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData(
          platform: TargetPlatform.android,
          pageTransitionsTheme: emberPageTransitionsTheme(reduceMotion: reduced),
        ),
        builder: (context, child) => EmberInteractionScope(
          preferences: InteractionPreferences(reduceMotion: reduced),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                _icon(grid),
                _icon(upNext),
                const TextField(key: Key('source-field')),
                TextButton(
                  onPressed: () {
                    route = MaterialPageRoute<void>(
                      builder: (_) => Scaffold(
                        appBar: AppBar(title: _icon(grid, size: 22)),
                        body: const Text('Habit history'),
                      ),
                    );
                    Navigator.of(context).push(route);
                  },
                  child: const Text('Open'),
                ),
              ],
            ),
          ),
        ),
      ));
      await tester.enterText(find.byKey(const Key('source-field')), 'Retain me');
      await tester.tap(find.text('Open'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(route.transitionDuration, reduced ? Duration.zero : EmberMotion.pageEnter);
      expect(route.reverseTransitionDuration, reduced ? Duration.zero : EmberMotion.pageExit);
      expect(find.byKey(flightKey), reduced ? findsNothing : findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Habit history'), findsOneWidget);
      expect(find.byKey(flightKey), findsNothing);
      await tester.pageBack();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.byKey(flightKey), reduced ? findsNothing : findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('Retain me'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('Home gives repeated icons unique tags and closes sheet before history',
      (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': true});
    final db = await startApp(tester, withHabit: true);
    final tags = tester.widgetList<Hero>(find.byType(Hero))
        .map((hero) => hero.tag).whereType<HabitHeroTag>().toList();
    expect(tags.map((tag) => tag.origin), containsAll([HabitHeroOrigin.grid, HabitHeroOrigin.upNext]));
    expect(tags.toSet(), hasLength(tags.length));
    await tester.ensureVisible(find.byType(HabitTile));
    await tester.longPress(find.byType(HabitTile));
    await tester.pumpAndSettle();
    final history = find.text('Stats & history');
    await tester.ensureVisible(history);
    await tester.tap(history);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    expect(find.byType(HabitStatsScreen), findsNothing);
    await settle(tester);
    expect(tester.widget<HabitStatsScreen>(find.byType(HabitStatsScreen)).heroTag?.origin,
        HabitHeroOrigin.grid);
    await tester.pageBack();
    await settle(tester);
    expect(find.byType(HabitTile), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

import 'package:ember/ui/common/loading_state.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('load error explains retry and invokes the retry action', (tester) async {
    var retries = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: LoadErrorState(onRetry: () => retries++)),
    ));
    expect(find.text('Could not load your habits.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('retry-habits')));
    expect(retries, 1);
  });

  testWidgets('loading supplies a readable status', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: LoadingState())));
    expect(find.text('Loading your habits…'), findsOneWidget);
    expect(tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    ).semanticsLabel, 'Loading your habits…');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('ring exposes progress and both actions, and respects reduced motion', (tester) async {
    var taps = 0;
    var holds = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Center(
            child: SizedBox(
              width: 130,
              child: HabitTile(
                name: 'Read',
                icon: Icons.book_rounded,
                color: const Color(0xFFFF6B2C),
                progress: .5,
                streakLabel: '3d',
                streakActive: true,
                onTap: () => taps++,
                onLongPress: () => holds++,
              ),
            ),
          ),
        ),
      ),
    ));
    final semantic = tester.widgetList<Semantics>(find.descendant(
      of: find.byType(HabitTile),
      matching: find.byType(Semantics),
    )).firstWhere((widget) => widget.properties.label == 'Read');
    expect(semantic.properties.button, isTrue);
    expect(semantic.properties.value, '50% · Streak 3d');
    semantic.properties.onTap!();
    semantic.properties.onLongPress!();
    expect(taps, 1);
    expect(holds, 1);
    expect(tester.widget<TweenAnimationBuilder<double>>(
      find.descendant(of: find.byType(HabitTile), matching: find.byType(TweenAnimationBuilder<double>)),
    ).duration, Duration.zero);
  });
}

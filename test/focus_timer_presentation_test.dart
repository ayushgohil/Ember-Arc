import 'package:ember/core/timer.dart';
import 'package:ember/theme/ember_theme.dart';
import 'package:ember/ui/timer/focus_sessions.dart';
import 'package:ember/ui/timer/focus_timer_dial.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget dial({
  required int elapsed,
  required double progress,
  bool reduced = false,
  bool reached = false,
  bool limit = false,
  int completed = 0,
  int session = 1,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
    child: child!,
  ),
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 280,
        child: FocusTimerDial(
          elapsed: elapsed,
          progress: progress,
          color: Colors.orange,
          running: true,
          completedSessions: completed,
          reached: reached,
          limit: limit,
          window: 'habit-day',
          session: session,
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('dial animates geometry without interpolating the elapsed clock',
      (tester) async {
    await tester.pumpWidget(dial(elapsed: 60, progress: .25));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    expect(find.text('1:00'), findsOneWidget);
    await tester.pumpAndSettle();

    await tester.pumpWidget(dial(elapsed: 61, progress: .26));
    expect(find.text('1:01'), findsOneWidget);
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();

    // A new session resets the arc, not the elapsed clock.
    await tester.pumpWidget(dial(elapsed: 62, progress: 0, completed: 1, session: 2));
    expect(find.text('1:02'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion immediately presents completed goals and limit states',
      (tester) async {
    await tester.pumpWidget(dial(elapsed: 119, progress: .99, reduced: true));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(dial(elapsed: 120, progress: 1, reached: true, reduced: true));
    await tester.pump();
    expect(find.text('2:00'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
    await tester.pumpWidget(dial(elapsed: 121, progress: 1, reached: true, limit: true, reduced: true));
    await tester.pump();
    expect(find.text('2:01'), findsOneWidget);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('short final sessions are accurately represented in both light and dark themes',
      (tester) async {
    const plan = SessionPlan(goalSeconds: 1500, sessionSeconds: 600);
    final previous = EmberColors.palette;
    addTearDown(() => EmberColors.use(previous));
    for (final palette in ['ember', 'paper']) {
      EmberColors.use(paletteById(palette));
      await tester.pumpWidget(MaterialApp(
        theme: emberTheme(EmberColors.palette),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Scaffold(
          body: FocusSessions(plan: plan, total: 1350, color: Colors.orange),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.text('2 of 3 sessions completed'), findsOneWidget);
      final last = find.byKey(const ValueKey('timer-session-segment-2'));
      expect(tester.widget<FractionallySizedBox>(
        find.descendant(of: last, matching: find.byType(FractionallySizedBox)),
      ).widthFactor, .5);
      expect(tester.takeException(), isNull);
    }
  });
}

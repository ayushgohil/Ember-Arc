import 'package:ember/core/insights.dart';
import 'package:ember/theme/ember_theme.dart';
import 'package:ember/ui/stats/activity_heatmap.dart';
import 'package:ember/ui/stats/bar_chart.dart';
import 'package:ember/ui/stats/insight_progress.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget chart({
  List<double> values = const [0, .5, 1],
  Object series = 'week',
  bool reduced = false,
  double scale = 1,
}) => MaterialApp(
  builder: (context, child) => MediaQuery(
    data: MediaQuery.of(context).copyWith(
      disableAnimations: reduced,
      textScaler: TextScaler.linear(scale),
    ),
    child: child!,
  ),
  home: Scaffold(
    body: Padding(
      padding: const EdgeInsets.all(16),
      child: EmberBarChart(
        values: values,
        labels: const ['Mon', 'Tue', 'Wed'],
        maxValue: 1,
        color: Colors.orange,
        available: const [false, true, true],
        seriesId: series,
        axisTop: '100%',
        axisMid: '50%',
        emptyLabel: 'Choose a bar',
        tooltips: [
          'Monday · No periods',
          'Tuesday · ${(values[1] * 100).round()}%',
          'Wednesday · 100%',
        ],
      ),
    ),
  ),
);

void main() {
  testWidgets('chart selection follows taps and preserves the exact current values',
      (tester) async {
    await tester.pumpWidget(chart());
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();

    final first = find.byKey(const ValueKey('chart-bar-0'));
    final second = find.byKey(const ValueKey('chart-bar-1'));
    final third = find.byKey(const ValueKey('chart-bar-2'));
    expect(tester.widget<Semantics>(first).properties.label, 'Monday · No periods');
    await tester.tapAt(tester.getCenter(second));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday · 50%'), findsOneWidget);
    expect(tester.widget<Semantics>(second).properties.selected, isTrue);

    // The same window retargets geometry and keeps the selected date.
    await tester.pumpWidget(chart(values: const [0, .75, 1]));
    await tester.pumpAndSettle();
    expect(find.text('Tuesday · 75%'), findsOneWidget);

    final drag = await tester.startGesture(tester.getCenter(second));
    await drag.moveTo(tester.getCenter(third) - const Offset(5, 0));
    await drag.moveTo(tester.getCenter(third));
    await drag.up();
    await tester.pumpAndSettle();
    expect(find.text('Wednesday · 100%'), findsOneWidget);

    await tester.tapAt(tester.getCenter(third));
    await tester.pumpAndSettle();
    expect(find.text('Choose a bar'), findsOneWidget);

    await tester.tapAt(tester.getCenter(second));
    await tester.pumpAndSettle();
    await tester.pumpWidget(chart(series: 'another week'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a bar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('reduced motion and enlarged text keep chart selection usable',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 640);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(chart(reduced: true, scale: 2));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    await tester.tapAt(tester.getCenter(find.byKey(const ValueKey('chart-bar-0'))));
    await tester.pumpAndSettle();
    expect(find.text('Monday · No periods'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('partial progress is separate from completion and honors reduced motion',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const Scaffold(
        body: InsightProgress(value: .25, partial: .5, semanticLabel: 'Consistency'),
      ),
    ));
    final bars = tester.widgetList<FractionallySizedBox>(
      find.descendant(of: find.byType(InsightProgress), matching: find.byType(FractionallySizedBox)),
    ).toList();
    expect(bars.map((bar) => bar.widthFactor), [.75, .25]);
    final semantics = tester.widget<Semantics>(
      find.descendant(of: find.byType(InsightProgress), matching: find.byType(Semantics)).first,
    );
    expect(semantics.properties.value, '25%');
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('heatmap retains empty dates and no-progress dates as distinct cells',
      (tester) async {
    final previous = EmberColors.palette;
    addTearDown(() => EmberColors.use(previous));
    final today = DateTime(2026, 12, 21);
    final report = InsightReport(
      through: today,
      goalsOn: (day) => day == today
          ? {1: const DailyGoal(amount: 0, target: 1, limit: false)}
          : {},
    );
    for (final id in ['ember', 'paper']) {
      EmberColors.use(paletteById(id));
      await tester.pumpWidget(MaterialApp(
        theme: emberTheme(EmberColors.palette),
        home: Scaffold(body: ActivityHeatmap(report: report, habits: const [])),
      ));
      await tester.pumpAndSettle();
      expect(find.text('No goal'), findsOneWidget);
      expect(find.text('No progress'), findsOneWidget);
      expect(find.byKey(const Key('heat-2026-12-21')), findsOneWidget);
      expect(find.byKey(const Key('heat-2026-12-22')), findsNothing);
      BoxDecoration cell(String day) => tester.widget<AnimatedContainer>(
        find.descendant(
          of: find.byKey(Key('heat-$day')),
          matching: find.byType(AnimatedContainer),
        ),
      ).decoration! as BoxDecoration;
      expect(cell('2026-12-21').color, EmberColors.track);
      expect(cell('2026-12-20').color, isNull);
      expect(cell('2026-12-20').border, isNotNull);
      expect(tester.takeException(), isNull);
    }
  });
}

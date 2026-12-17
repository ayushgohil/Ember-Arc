import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/l10n/language.dart';
import 'package:ember/l10n/strings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ember/data/database.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

void main() {
  testWidgets('Analytics range, custom dates and scope drill-down preserve logs',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final today = currentDay();
    final db = await startApp(tester, seed: (db) async {
      final id = await db.insertHabit(HabitsCompanion.insert(
        name: 'Walk', category: const Value('Health'), iconKey: 'walk', colorValue: 0xFFFF6B2C,
        createdAt: Value(addDays(today, -100)),
      ));
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Read', category: const Value('Learning'), iconKey: 'book', colorValue: 0xFFFF6B2C,
        createdAt: Value(addDays(today, -100)),
      ));
      for (var offset = 1; offset <= 6; offset++) {
        await db.setCompletion(habitId: id, day: dayKey(addDays(today, -offset)), amount: 1);
      }
    });
    await tester.tap(find.byTooltip('Insights'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('analytics-tab')));
    await settle(tester);
    expect(find.text('Consistency score'), findsOneWidget);
    final scroll = find.descendant(
      of: find.byKey(const PageStorageKey('analytics-scroll')),
      matching: find.byType(Scrollable),
    );
    Future<void> visible(Finder finder) async {
      await tester.scrollUntilVisible(finder, 200, scrollable: scroll);
      await tester.pumpAndSettle();
    }
    final seven = find.byKey(const Key('analytics-range-7'));
    await visible(seven);
    await tester.tap(seven);
    await settle(tester);
    expect(tester.widget<ChoiceChip>(seven).selected, isTrue);
    expect(tester.widget<Text>(find.byKey(const Key('analytics-score'))).data, '50%');

    final custom = find.byKey(const Key('analytics-custom'));
    await visible(custom);
    await tester.tap(custom);
    await settle(tester);
    final dialog = find.byType(DateRangePickerDialog);
    expect(dialog, findsOneWidget);
    Navigator.of(tester.element(dialog)).pop(DateTimeRange(start: addDays(today, -3), end: addDays(today, -1)));
    await settle(tester);
    expect(tester.widget<ChoiceChip>(custom).selected, isTrue);

    final category = find.byKey(const Key('analytics-category-health'));
    await visible(category);
    await tester.tap(category);
    await settle(tester);
    expect(tester.widget<Text>(find.byKey(const Key('analytics-score'))).data, '100%');
    expect(find.descendant(of: find.byKey(const Key('analytics-scope')), matching: find.text('Health')), findsOneWidget);
    expect(await tester.runAsync(() => db.select(db.completions).get()), hasLength(6));
    // The same scope and custom range remain selected on returning to the tab.
    await tester.tap(find.text('Overview'));
    await settle(tester);
    await tester.tap(find.byKey(const Key('analytics-tab')));
    await settle(tester);
    expect(tester.widget<ChoiceChip>(custom).selected, isTrue);
    expect(tester.widget<Text>(find.byKey(const Key('analytics-score'))).data, '100%');

    // Localized analytics should also fit a small phone with enlarged text.
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    tester.view.physicalSize = const Size(320, 780);
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => useLanguage(AppLanguage.en));
    await tester.runAsync(() => container.read(languageProvider.notifier).select(AppLanguage.gu));
    await settle(tester);
    expect(find.text(AppLanguage.gu.analysisRange), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/ui/home/dashboard_preferences.dart';
import 'package:ember/ui/home/habit_row_card.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:ember/ui/home/home_day_overview.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

const timeout = Timeout(Duration(seconds: 45));

Future<int> _seed(AppDatabase db, String name, {String category = '', int target = 1}) =>
    db.insertHabit(HabitsCompanion.insert(
      name: name,
      category: Value(category),
      iconKey: 'book',
      colorValue: 0xFFFF6B2C,
      dailyTarget: Value(target),
      createdAt: Value(addDays(currentDay(), -1)),
    ));

Finder _key(String key) => find.byKey(Key(key));
Finder _row(String name) => find.byWidgetPredicate(
      (widget) => widget is HabitRowCard && widget.view.habit.name == name,
    );
Finder _ring(String name) => find.byWidgetPredicate(
      (widget) => widget is HabitTile && widget.name == name,
    );

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _customize(WidgetTester tester) => _tap(tester, _key('dashboard-customize'));
Future<void> _close(WidgetTester tester) => _tap(tester, _key('dashboard-customize-close'));

void main() {
  test('preferences tolerate malformed data, persist choices and keep pins across display reset', () async {
    SharedPreferences.setMockInitialValues({});
    expect(DashboardPreferences.decode('invalid').layout, DashboardLayout.grid);
    expect(DashboardPreferences.decode('{"layout":"unknown","pinnedIds":[1,0,"2"]}').pinnedIds, {1});
    final controller = DashboardPreferencesController(const DashboardPreferences());
    expect(controller.state.showUpNext, isTrue);
    await controller.selectLayout(DashboardLayout.compact);
    expect(controller.state.showUpNext, isFalse);
    await Future.wait([
      controller.setUpNext(true),
      controller.selectDensity(DashboardDensity.compact),
      controller.setSummary(false),
      controller.setCollapseCompleted(true),
      controller.togglePin(7),
    ]);
    final saved = await loadDashboardPreferences();
    expect(saved.layout, DashboardLayout.compact);
    expect(saved.density, DashboardDensity.compact);
    expect(saved.showUpNext, isTrue);
    expect(saved.showSummary, isFalse);
    expect(saved.collapseCompleted, isTrue);
    expect(saved.pinnedIds, {7});
    await controller.resetDisplay();
    expect(controller.state.layout, DashboardLayout.grid);
    expect(controller.state.upNextOverride, isNull);
    expect(controller.state.pinnedIds, {7});
    await controller.clearPins();
    expect((await loadDashboardPreferences()).pinnedIds, isEmpty);
    controller.dispose();
  });

  testWidgets('layout selection preserves logging, undo, and saved progress', timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    final db = await startApp(tester, seed: (db) async {
      await _seed(db, 'Water', target: 4);
      await _seed(db, 'Read');
    });
    expect(_ring('Water'), findsOneWidget);
    await _customize(tester);
    await _tap(tester, _key('dashboard-layout-compact'));
    await _tap(tester, _key('dashboard-density-compact'));
    await _close(tester);
    expect(find.byType(HabitTile), findsNothing);
    expect(tester.widget<HabitRowCard>(_row('Water')).dense, isTrue);
    await _tap(tester, _row('Water'));
    expect(tester.widget<HabitRowCard>(_row('Water')).view.countToday, 1);
    await _tap(tester, find.text('Undo'));
    expect(tester.widget<HabitRowCard>(_row('Water')).view.countToday, 0);
    await _tap(tester, _row('Water'));
    await _customize(tester);
    await _tap(tester, _key('dashboard-layout-detailed'));
    await _close(tester);
    expect(tester.widget<HabitRowCard>(_row('Water')).detailed, isTrue);
    final progress = find.descendant(of: _row('Water'), matching: _key('dashboard-habit-progress'));
    expect(tester.widget<LinearProgressIndicator>(progress).value, .25);
    expect(find.text('1 / 4'), findsOneWidget);
    final saved = await tester.runAsync(loadDashboardPreferences);
    expect(saved!.layout, DashboardLayout.detailed);
    expect(saved.density, DashboardDensity.compact);
    expect(saved.showUpNext, isFalse);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('pinning moves a habit without duplicating it or changing its saved order', timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    late int second;
    final db = await startApp(tester, seed: (db) async {
      await _seed(db, 'First');
      second = await _seed(db, 'Second');
    });
    await tester.ensureVisible(_ring('Second'));
    await tester.longPress(_ring('Second'));
    await settle(tester);
    await _tap(tester, _key('dashboard-pin-$second'));
    expect(find.text('Pinned'), findsOneWidget);
    expect(_ring('Second'), findsOneWidget);
    expect(tester.getTopLeft(_ring('Second')).dy, lessThan(tester.getTopLeft(_ring('First')).dy));
    expect((await tester.runAsync(db.activeHabitsNow))!.map((h) => h.name), ['First', 'Second']);
    await tester.ensureVisible(_ring('Second'));
    await tester.longPress(_ring('Second'));
    await settle(tester);
    await _tap(tester, _key('dashboard-pin-$second'));
    expect(find.text('Pinned'), findsNothing);
    expect((await tester.runAsync(loadDashboardPreferences))!.pinnedIds, isEmpty);
    await shutDown(tester, db);
  });

  testWidgets('completed fold respects Done filter and the whole-day summary', timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false, 'group_rings': false});
    final db = await startApp(tester, seed: (db) async {
      final id = await _seed(db, 'Finished');
      await db.setCompletion(habitId: id, day: currentDayKey(), amount: 1);
      await _seed(db, 'Pending');
    });
    await _customize(tester);
    await _tap(tester, _key('dashboard-completed-switch'));
    await _close(tester);
    expect(_ring('Finished'), findsNothing);
    expect(_ring('Pending'), findsOneWidget);
    expect(find.text('1 of 2 due habits done'), findsOneWidget);
    await _tap(tester, _key('dashboard-completed-toggle'));
    expect(_ring('Finished'), findsOneWidget);
    await _tap(tester, _key('dashboard-completed-toggle'));
    await _tap(tester, _key('filter-done'));
    expect(_ring('Finished'), findsOneWidget);
    expect(_ring('Pending'), findsNothing);
    expect(_key('dashboard-completed-toggle'), findsNothing);
    await _customize(tester);
    await _tap(tester, _key('dashboard-summary-switch'));
    await _close(tester);
    expect(find.byType(HomeDayOverview), findsNothing);
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    expect(container.read(habitViewsProvider).valueOrNull!.length, 2);
    await shutDown(tester, db);
  });
}

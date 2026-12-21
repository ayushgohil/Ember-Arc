import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/theme/ember_design.dart';
import 'package:ember/theme/ember_theme.dart';
import 'package:ember/theme/interaction_controller.dart';
import 'package:ember/ui/home/dashboard_preferences.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:ember/ui/settings/settings_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;
import 'stats_flow_test.dart' as stats;

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  final target = _key(key);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await settle(tester);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const timeout = Timeout(Duration(seconds: 60));

  test('accessibility choices persist independently with safe defaults', () async {
    SharedPreferences.setMockInitialValues({});
    final defaults = await loadInteractionPreferences();
    expect(defaults.highContrast, isFalse);
    expect(defaults.visibleHabitMenus, isFalse);
    expect(defaults.reachableActions, ReachableActions.standard);
    final controller = InteractionController(defaults);
    addTearDown(controller.dispose);
    await controller.setReachableActions(ReachableActions.left);
    await controller.setHighContrast(true);
    await controller.setVisibleHabitMenus(true);
    await controller.setReduceMotion(true);
    final saved = await loadInteractionPreferences();
    expect(saved.reachableActions, ReachableActions.left);
    expect(saved.highContrast, isTrue);
    expect(saved.visibleHabitMenus, isTrue);
    expect(saved.reduceMotion, isTrue);
    expect(saved.hapticsEnabled, isTrue);
    SharedPreferences.setMockInitialValues({'reachable_actions': 'invalid'});
    expect((await loadInteractionPreferences()).reachableActions, ReachableActions.standard);
  });

  test('higher contrast improves foregrounds across every saved palette', () {
    for (final palette in emberPalettes) {
      final roles = palette.colorRoles(highContrast: true);
      for (final surface in [palette.background, palette.surface, palette.surfaceHigh]) {
        for (final foreground in [roles.foreground, roles.secondaryText, roles.primary, roles.highlight]) {
          expect(emberContrast(foreground, surface), greaterThanOrEqualTo(7),
              reason: palette.id);
        }
        expect(emberContrast(roles.outline, surface), greaterThanOrEqualTo(4.5),
            reason: palette.id);
      }
      expect(roles.divider, roles.outline);
      expect(emberContrast(roles.onBrand, palette.accent), greaterThanOrEqualTo(4.5));
    }
    for (final language in AppLanguage.values) {
      expect(searchSettings(language, language.higherContrast).first.id, 'accessibility');
      expect(searchSettings(language, language.reachableActions).first.id, 'accessibility');
    }
  });

  testWidgets('searchable controls place quick check-in within reach of either hand',
      timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    addTearDown(() => EmberColors.use(emberPalettes.first));
    final db = await startApp(tester, withHabit: true);
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    await _tap(tester, 'main-nav-settings');
    await tester.enterText(_key('settings-search'), 'high contrast');
    await settle(tester);
    await _tap(tester, 'settings-result-accessibility');
    await _tap(tester, 'accessibility-contrast');
    await _tap(tester, 'reach-left');
    expect(EmberColors.highContrast, isTrue);
    expect(container.read(interactionPreferencesProvider).reachableActions, ReachableActions.left);
    await tester.pageBack();
    await settle(tester);
    await _tap(tester, 'main-nav-today');
    final quick = _key('home-quick-check');
    final add = _key('main-add-habit');
    expect(quick, findsOneWidget);
    expect(tester.widget(quick), isA<FloatingActionButton>());
    expect(tester.getCenter(quick).dx, lessThan(tester.getCenter(add).dx));
    expect(tester.getCenter(quick).dx, lessThan(100));
    expect(tester.getSize(quick).width, greaterThanOrEqualTo(48));
    await _tap(tester, 'home-quick-check');
    await _tap(tester, 'quick-complete-${habit.id}');
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, currentDayKey())), 1);
    await _tap(tester, 'quick-check-done');

    await tester.runAsync(() => container.read(interactionPreferencesProvider.notifier)
        .setReachableActions(ReachableActions.right));
    await settle(tester);
    expect(tester.getCenter(quick).dx, greaterThan(tester.getCenter(add).dx));
    expect(tester.getCenter(quick).dx, greaterThan(300));
    await tester.runAsync(() => container.read(interactionPreferencesProvider.notifier)
        .setReachableActions(ReachableActions.standard));
    await settle(tester);
    expect(tester.widget(quick), isA<IconButton>());
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('visible details buttons do not check in on any dashboard layout',
      timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    final db = await startApp(tester, withHabit: true);
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    await tester.runAsync(() => container.read(interactionPreferencesProvider.notifier)
        .setVisibleHabitMenus(true));
    await settle(tester);
    for (final layout in DashboardLayout.values) {
      await tester.runAsync(() => container.read(dashboardPreferencesProvider.notifier).selectLayout(layout));
      await settle(tester);
      final menu = _key('habit-visible-menu');
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      expect(tester.getSize(menu).height, greaterThanOrEqualTo(48));
      expect(tester.getSize(menu).width, greaterThanOrEqualTo(48));
      await tester.tap(menu);
      await settle(tester);
      expect(find.text('Stats & history'), findsOneWidget);
      expect(await tester.runAsync(() => db.loggedAmount(habit.id, currentDayKey())), 0);
      await tester.binding.handlePopRoute();
      await settle(tester);
    }
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('limit and off-day cards announce status instead of meaningless completion percent',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: HabitTile(
          name: 'Screen time',
          icon: Icons.timer_outlined,
          color: Colors.orange,
          progress: 1,
          streakLabel: '3d',
          streakActive: true,
          announceProgress: false,
          statusLabel: '10:00 of 30:00',
          onTap: () {},
          onLongPress: () {},
        ),
      ),
    ));
    final semantic = tester.widgetList<Semantics>(find.byType(Semantics))
        .firstWhere((widget) => widget.properties.label == 'Screen time');
    expect(semantic.properties.value, contains('10:00 of 30:00'));
    expect(semantic.properties.value, isNot(contains('100%')));
  });

  testWidgets('full-width dates support quick log and non-mutating review with enlarged text',
      timeout: timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    final db = await stats.startApp(tester, quantity: true);
    final habit = (await tester.runAsync(() => db.select(db.habits).getSingle()))!;
    await stats.openStats(tester);
    tester.view.physicalSize = const Size(320, 780);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await settle(tester);
    await _tap(tester, 'calendar-list-mode');
    final key = 'day-${currentDayKey()}';
    final cell = _key(key);
    expect(tester.widget(cell), isA<ListTile>());
    expect(tester.getSize(cell).height, greaterThanOrEqualTo(56));
    expect(tester.getSize(cell).width, greaterThan(200));
    await _tap(tester, key);
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, currentDayKey())), 250);
    await _tap(tester, 'calendar-review-mode');
    await _tap(tester, key);
    expect(_key('calendar-detail-date'), findsOneWidget);
    expect(await tester.runAsync(() => db.loggedAmount(habit.id, currentDayKey())), 250);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

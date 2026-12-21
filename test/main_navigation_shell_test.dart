import 'package:drift/drift.dart' show Value;
import 'package:ember/app.dart';
import 'package:ember/core/day.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/l10n/language.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/theme/interaction_controller.dart';
import 'package:ember/theme/theme_controller.dart';
import 'package:ember/ui/add_habit/add_habit_screen.dart';
import 'package:ember/ui/backup/backup_screen.dart';
import 'package:ember/ui/home/home_screen.dart';
import 'package:ember/ui/library/habit_library_screen.dart';
import 'package:ember/ui/milestones/milestones_screen.dart';
import 'package:ember/ui/settings/settings_screen.dart';
import 'package:ember/ui/stats/insights_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

Finder _nav(String name) => find.byKey(Key('main-nav-$name'));

int _selection(WidgetTester tester) =>
    tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;

Future<void> _switch(WidgetTester tester, String tab) async {
  await tester.tap(_nav(tab));
  await settle(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({
    'up_next_open': false,
    'group_rings': false,
  }));

  testWidgets('primary destinations retain scroll position, selected date and report tabs',
      timeout: const Timeout(Duration(seconds: 90)), (tester) async {
    final today = currentDay();
    final yesterday = addDays(today, -1);
    final db = await startApp(tester, seed: (db) async {
      for (var i = 0; i < 24; i++) {
        await db.insertHabit(HabitsCompanion.insert(
          name: 'Habit $i',
          iconKey: 'book',
          colorValue: 0xFFFF6B2C,
          sortOrder: Value(i),
          createdAt: Value(addDays(today, -10)),
        ));
      }
    });
    expect(_selection(tester), 0);
    // Destinations are lazy; no hidden report or settings screen is created.
    expect(find.byType(InsightsScreen, skipOffstage: false), findsNothing);
    expect(find.byType(SettingsScreen, skipOffstage: false), findsNothing);
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    container.read(todayProvider.notifier).state = yesterday;
    await settle(tester);
    final homeScroll = find.byKey(const PageStorageKey('today-dashboard'));
    await tester.drag(homeScroll, const Offset(0, -500));
    await tester.pumpAndSettle();
    final position = tester.state<ScrollableState>(find.descendant(
      of: homeScroll, matching: find.byType(Scrollable),
    ).first).position;
    expect(position.pixels, greaterThan(100));
    final offset = position.pixels;

    await _switch(tester, 'habits');
    expect(_selection(tester), 1);
    expect(find.byType(HomeScreen), findsNothing);
    expect(find.byType(HabitLibraryScreen), findsOneWidget);
    await tester.tap(find.text(strings.paused));
    await settle(tester);
    expect(find.text(strings.noPausedHabits), findsOneWidget);

    await _switch(tester, 'progress');
    expect(_selection(tester), 2);
    expect(tester.widget<InsightsScreen>(find.byType(InsightsScreen)).through, today);
    await tester.tap(find.byKey(const Key('analytics-tab')));
    await settle(tester);
    expect(DefaultTabController.of(tester.element(find.byKey(const Key('analytics-tab')))).index, 1);

    await _switch(tester, 'habits');
    expect(find.text(strings.noPausedHabits), findsOneWidget);
    await _switch(tester, 'progress');
    expect(DefaultTabController.of(tester.element(find.byKey(const Key('analytics-tab')))).index, 1);

    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(_selection(tester), 0);
    expect(container.read(todayProvider), yesterday);
    expect(position.pixels, closeTo(offset, .01));
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('full-screen tools pop back to their originating tab and Back returns to Today',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final db = await startApp(tester, withHabit: true);
    await _switch(tester, 'habits');
    await tester.tap(find.text('DSA learning'));
    await settle(tester);
    expect(find.byType(AddHabitScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
    await tester.pageBack();
    await settle(tester);
    expect(_selection(tester), 1);
    await tester.tap(find.byKey(const Key('main-add-habit')));
    await settle(tester);
    expect(find.byType(AddHabitScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(_selection(tester), 1);

    await _switch(tester, 'progress');
    await tester.tap(find.byKey(const Key('progress-milestones')));
    await settle(tester);
    expect(find.byType(MilestonesScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(_selection(tester), 2);

    await _switch(tester, 'settings');
    expect(find.byType(SettingsScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('settings-backup')));
    await settle(tester);
    expect(find.byType(BackupScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(_selection(tester), 3);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(_selection(tester), 0);
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('navigation remains accessible with compact screens, language, theme and reduced motion',
      timeout: const Timeout(Duration(seconds: 60)), (tester) async {
    final db = await startApp(tester);
    tester.view.physicalSize = const Size(320, 760);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(() => useLanguage(AppLanguage.en));
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    await tester.runAsync(() => container.read(languageProvider.notifier).select(AppLanguage.gu));
    await tester.runAsync(() => container.read(themeIdProvider.notifier).select('cream'));
    await tester.runAsync(() => container.read(interactionPreferencesProvider.notifier).setReduceMotion(true));
    await settle(tester);
    expect(find.text(AppLanguage.gu.navigationProgress), findsOneWidget);
    expect(find.text(AppLanguage.gu.navigationSettings), findsOneWidget);
    await _switch(tester, 'settings');
    final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
    expect(bar.animationDuration, Duration.zero);
    expect(bar.selectedIndex, 3);
    expect(find.byKey(const Key('appearance-button')), findsOneWidget);
    expect(_nav('today').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

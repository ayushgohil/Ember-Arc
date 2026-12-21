import 'package:ember/app.dart';
import 'package:ember/l10n/language.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/theme/ember_theme.dart';
import 'package:ember/theme/interaction_controller.dart';
import 'package:ember/ui/backup/backup_screen.dart';
import 'package:ember/ui/home/dashboard_preferences.dart';
import 'package:ember/ui/privacy/privacy_screen.dart';
import 'package:ember/ui/settings/settings_search.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

const _timeout = Timeout(Duration(seconds: 60));

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  final finder = _key(key);
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settle(tester);
}

Future<void> _search(WidgetTester tester, String query) async {
  await tester.enterText(_key('settings-search'), query);
  await settle(tester);
}

void main() {
  test('search ranks title matches, accepts localized labels and familiar aliases', () {
    expect(searchSettings(AppLanguage.en, '  OCEAN  ').first.id, 'palette-ocean');
    expect(searchSettings(AppLanguage.en, 'reduce   motion').first.id, 'motion');
    expect(searchSettings(AppLanguage.en, 'CSV import').map((i) => i.id), contains('csv-import'));
    expect(searchSettings(AppLanguage.hi, AppLanguage.hi.reduceMotion).first.id, 'motion');
    expect(searchSettings(AppLanguage.gu, AppLanguage.gu.appLock).first.id, 'lock');
    expect(searchSettings(AppLanguage.gu, 'fingerprint').first.id, 'lock');
    expect(searchSettings(AppLanguage.en, 'not-a-setting'), isEmpty);
    expect(searchSettings(AppLanguage.en, '   '), isEmpty);
    final ids = settingsSearchCatalog(AppLanguage.en).map((i) => i.id).toList();
    expect(ids.toSet().length, ids.length);
  });

  testWidgets('settings search opens the matching preference and preserves the saved choice', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = await startApp(tester);
    await _tap(tester, 'main-nav-settings');
    await _search(tester, 'reduce motion');
    await _tap(tester, 'settings-result-motion');
    expect(_key('reduce-motion-switch'), findsOneWidget);
    expect(_key('theme-ocean'), findsNothing);
    await _tap(tester, 'reduce-motion-switch');
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    expect(container.read(interactionPreferencesProvider).reduceMotion, isTrue);
    expect((await tester.runAsync(SharedPreferences.getInstance))!.getBool('reduce_motion'), isTrue);
    await _tap(tester, 'appearance-done');
    expect(_key('settings-result-motion'), findsOneWidget);
    await _tap(tester, 'settings-search-clear');
    expect(_key('appearance-button'), findsOneWidget);
    await shutDown(tester, db);
  });

  testWidgets('palette search opens filtered visual previews and selection stays local', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'theme_id': 'ember'});
    final db = await startApp(tester);
    addTearDown(() => EmberColors.use(emberPalettes.first));
    await _tap(tester, 'main-nav-settings');
    await _search(tester, 'ocean');
    await _tap(tester, 'settings-result-palette-ocean');
    expect(_key('theme-ocean'), findsOneWidget);
    expect(_key('theme-blush'), findsNothing);
    await _tap(tester, 'theme-ocean');
    expect(EmberColors.palette.id, 'ocean');
    expect((await tester.runAsync(SharedPreferences.getInstance))!.getString('theme_id'), 'ocean');
    await _tap(tester, 'theme-search-clear');
    expect(_key('theme-blush'), findsOneWidget);
    await _tap(tester, 'appearance-done');
    await _tap(tester, 'settings-search-clear');
    expect(find.textContaining('Ocean'), findsWidgets);
    await shutDown(tester, db);
  });

  testWidgets('backup and app-lock search results navigate without running an action', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = await startApp(tester);
    await _tap(tester, 'main-nav-settings');
    await _search(tester, 'restore from a backup');
    await _tap(tester, 'settings-result-backup-restore');
    expect(tester.widget<BackupScreen>(find.byType(BackupScreen)).focus, BackupFocus.restore);
    expect(_key('backup-restore'), findsOneWidget);
    expect(_key('backup-export'), findsNothing);
    await tester.pageBack();
    await settle(tester);
    await _search(tester, 'app lock');
    await _tap(tester, 'settings-result-lock');
    expect(tester.widget<PrivacyScreen>(find.byType(PrivacyScreen)).focus, PrivacyFocus.lock);
    expect(tester.widget<SwitchListTile>(_key('app-lock-switch')).value, isFalse);
    expect(_key('automation-section'), findsNothing);
    await tester.pageBack();
    await settle(tester);
    await _search(tester, 'automation');
    await _tap(tester, 'settings-result-automation');
    expect(_key('action-LOG'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    await shutDown(tester, db);
  });

  testWidgets('dashboard customization is available from settings and reflected on Home', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({'up_next_open': false});
    final db = await startApp(tester, withHabit: true);
    await _tap(tester, 'main-nav-settings');
    await _tap(tester, 'settings-dashboard');
    await _tap(tester, 'dashboard-layout-compact');
    await _tap(tester, 'dashboard-customize-close');
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    expect(container.read(dashboardPreferencesProvider).layout, DashboardLayout.compact);
    expect(find.textContaining(strings.dashboardCompactList), findsWidgets);
    await _tap(tester, 'main-nav-today');
    expect(find.text('DSA learning'), findsWidgets);
    await shutDown(tester, db);
  });

  testWidgets('localized search and results remain usable with larger text on a small screen', timeout: _timeout, (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = await startApp(tester);
    addTearDown(() => useLanguage(AppLanguage.en));
    tester.view.physicalSize = const Size(320, 760);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = ProviderScope.containerOf(tester.element(find.byType(EmberApp)));
    await tester.runAsync(() => container.read(languageProvider.notifier).select(AppLanguage.gu));
    await settle(tester);
    await _tap(tester, 'main-nav-settings');
    await _search(tester, AppLanguage.gu.language);
    expect(_key('settings-result-language'), findsOneWidget);
    await _tap(tester, 'settings-result-language');
    expect(_key('language-gu'), findsOneWidget);
    await _tap(tester, 'appearance-done');
    await _search(tester, 'zzzzzz');
    expect(find.text(AppLanguage.gu.settingsNoResults), findsOneWidget);
    await _tap(tester, 'settings-search-clear');
    expect(_key('appearance-button'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

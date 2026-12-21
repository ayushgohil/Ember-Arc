import 'package:ember/core/day.dart';
import 'package:ember/core/habit_icons.dart';
import 'package:ember/core/widget_summary.dart';
import 'package:ember/l10n/language.dart';
import 'package:ember/l10n/strings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => useLanguage(AppLanguage.en));

  test('branding keeps the Latin app name in all three languages', () {
    expect(AppLanguage.en.welcomeToEmber, 'Welcome to Ember Arc');
    expect(AppLanguage.hi.welcomeToEmber, 'Ember Arc में आपका स्वागत है');
    expect(AppLanguage.gu.welcomeToEmber, 'Ember Arcમાં આપનું સ્વાગત છે');
    expect(AppLanguage.gu.wrongBackupFormat, 'આ Ember Arcની બૅકઅપ ફાઇલ નથી.');
  });

  test('regional locales use the phone language with English fallback', () {
    expect(deviceLanguage(const [Locale('gu', 'IN')]), AppLanguage.gu);
    expect(deviceLanguage(const [Locale('hi', 'IN')]), AppLanguage.hi);
    expect(deviceLanguage(const [Locale('fr')]), AppLanguage.en);
    expect(deviceLanguage(const []), AppLanguage.en);
    expect(AppLanguage.fromCode('unknown'), isNull);
  });

  test('background engines load the override and keep data keys stable', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(languageKey, 'hi');
    expect(await loadLanguage(), AppLanguage.hi);
    expect(buildWidgetSummary([]).summary, AppLanguage.hi.noHabitsToday);
    final date = DateTime(2026, 1, 5);
    expect(DateFormat.EEEE().format(date), 'सोमवार');
    expect(dayKey(date), '2026-01-05');
    await prefs.setString(languageKey, 'gu');
    expect(await loadLanguage(), AppLanguage.gu);
    expect(DateFormat.EEEE().format(date), 'સોમવાર');
    expect(dayKey(date), '2026-01-05');
    await prefs.setString(languageKey, 'unknown');
    expect(await loadLanguage(), isNull);
  });

  test('translated icon labels and English keywords use the same stored key', () {
    for (final query in ['पानी', 'પાણી', 'hydrate']) {
      expect(searchHabitIcons(query).map((e) => e.key), contains('water'));
    }
    final water = habitIconEntries.firstWhere((e) => e.key == 'water');
    useLanguage(AppLanguage.hi);
    expect(water.label, 'पानी');
    useLanguage(AppLanguage.gu);
    expect(water.label, 'પાણી');
  });

  testWidgets('switch languages in place and return to the phone default', (tester) async {
    final db = await startApp(tester, withHabit: true);
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    final appearance = find.byKey(const Key('appearance-button'));
    await tester.tap(find.byKey(const Key('main-nav-settings')));
    await settle(tester);
    await tester.tap(appearance);
    await settle(tester);

    Future<void> select(String code) async {
      final chip = find.byKey(Key('language-$code'));
      await tester.ensureVisible(chip);
      await tester.tap(chip);
      await settle(tester);
      expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
      expect(prefs.getString(languageKey), code == 'system' ? isNull : code);
      if (code != 'system') {
        expect(Localizations.localeOf(tester.element(chip)).languageCode, code);
      }
    }

    await select('hi');
    expect(find.text('भाषा'), findsOneWidget);
    await select('gu');
    expect(find.text('ભાષા'), findsOneWidget);
    Navigator.of(tester.element(find.byKey(const Key('language-gu')))).pop();
    await settle(tester);
    expect(find.text(AppLanguage.gu.navigationSettings), findsWidgets);
    await tester.tap(find.byKey(const Key('main-nav-today')));
    await settle(tester);
    expect(find.text('DSA learning'), findsWidgets);
    expect(find.text(AppLanguage.gu.habits), findsOneWidget);

    await tester.tap(find.byKey(const Key('main-nav-settings')));
    await settle(tester);
    await tester.tap(appearance);
    await settle(tester);
    await select('en');
    expect(find.text('Language'), findsOneWidget);
    final dispatcher = tester.platformDispatcher;
    addTearDown(dispatcher.clearLocalesTestValue);
    dispatcher.localesTestValue = const [Locale('hi', 'IN')];
    await settle(tester);
    expect(find.text('Language'), findsOneWidget);
    await select('system');
    expect(find.text('भाषा'), findsOneWidget);
    dispatcher.localesTestValue = const [Locale('gu', 'IN')];
    await settle(tester);
    expect(find.text('ભાષા'), findsOneWidget);
    dispatcher.localesTestValue = const [Locale('fr')];
    await settle(tester);
    expect(find.text('Language'), findsOneWidget);
    await shutDown(tester, db);
  });
}

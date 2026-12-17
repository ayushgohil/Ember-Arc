import 'package:drift/drift.dart' show Value;
import 'package:ember/data/database.dart';
import 'package:ember/l10n/language.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/ui/about/about_screen.dart';
import 'package:ember/ui/about/privacy_policy_screen.dart';
import 'package:ember/ui/add_habit/add_habit_screen.dart';
import 'package:ember/ui/backup/backup_screen.dart';
import 'package:ember/ui/common/open_link.dart';
import 'package:ember/ui/welcome/welcome_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

class _RecordingLinkOpener implements LinkOpener {
  final opened = <String>[];

  @override
  Future<bool> open(String url) async {
    opened.add(url);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => useLanguage(AppLanguage.en));

  test('welcome is offered only until dismissed', () async {
    expect(await loadWelcomePending(), isTrue);
    final controller = WelcomeController(true);
    addTearDown(controller.dispose);
    await controller.dismiss();
    expect(await loadWelcomePending(), isFalse);
  });

  testWidgets('a fresh install can choose a language and skip on a narrow screen', (tester) async {
    final db = await startApp(tester, welcomePending: true);
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 1.4;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsOneWidget);
    expect(find.byKey(const Key('welcome-logo')), findsOneWidget);
    final chip = find.byKey(const Key('language-gu'));
    await tester.scrollUntilVisible(chip, 160);
    await tester.pumpAndSettle();
    expect(chip.hitTestable(), findsOneWidget);
    await tester.tap(chip);
    await settle(tester);
    expect(tester.widget<ChoiceChip>(chip).selected, isTrue);
    expect(Localizations.localeOf(tester.element(chip)).languageCode, 'gu');
    expect(find.text(AppLanguage.gu.language), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('welcome-skip')), 180);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('welcome-skip')));
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    expect(find.text(AppLanguage.gu.lightYourFirstEmber), findsOneWidget);
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(prefs.getBool(welcomeKey), isTrue);
    expect(prefs.getString(languageKey), 'gu');
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('create takes the user directly to the habit editor', (tester) async {
    final db = await startApp(tester, welcomePending: true);
    await tester.scrollUntilVisible(find.byKey(const Key('welcome-create')), 160);
    await tester.tap(find.byKey(const Key('welcome-create')));
    await settle(tester);
    expect(find.byType(AddHabitScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    await shutDown(tester, db);
  });

  testWidgets('restore is available from welcome without creating a habit', (tester) async {
    final db = await startApp(tester, welcomePending: true);
    await tester.scrollUntilVisible(find.byKey(const Key('welcome-restore')), 160);
    await tester.tap(find.byKey(const Key('welcome-restore')));
    await settle(tester);
    expect(find.byType(BackupScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    await shutDown(tester, db);
  });

  testWidgets('an update with an archived habit skips welcome and keeps its data', (tester) async {
    final db = await startApp(tester, welcomePending: true, seed: (db) async {
      await db.insertHabit(HabitsCompanion.insert(
        name: 'Archived habit',
        iconKey: 'book',
        colorValue: 0xFFFF6B2C,
        archivedAt: Value(DateTime(2026, 1, 1)),
      ));
    });
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    final habits = await tester.runAsync(() => db.select(db.habits).get());
    expect(habits!.single.name, 'Archived habit');
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(prefs.getBool(welcomeKey), isTrue);
    await shutDown(tester, db);
  });

  testWidgets('a note-only existing installation also skips welcome', (tester) async {
    final db = await startApp(tester, welcomePending: true, seed: (db) async {
      await db.setDayNote(day: '2026-01-01', note: 'Keep me');
    });
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    expect(await tester.runAsync(() => db.getDayNote(day: '2026-01-01')), 'Keep me');
    await shutDown(tester, db);
  });

  testWidgets('About displays the installed build and links to the offline policy', (tester) async {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(appInfoChannel, (call) async {
      expect(call.method, 'version');
      return '0.2.0 (103)';
    });
    addTearDown(() => messenger.setMockMethodCallHandler(appInfoChannel, null));
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AboutScreen())));
    await tester.pumpAndSettle();
    expect(find.text('Version 0.2.0 (103)'), findsOneWidget);
    expect(find.text('Ember Arc'), findsOneWidget);
    expect(find.byKey(const Key('about-logo')), findsOneWidget);
    await tester.tap(find.byKey(const Key('about-privacy')));
    await tester.pumpAndSettle();
    expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
    expect(find.text('Optional Health Connect'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('About opens the renamed source and issue tracker URLs', (tester) async {
    final originalOpener = linkOpener;
    final recorder = _RecordingLinkOpener();
    linkOpener = recorder;
    addTearDown(() => linkOpener = originalOpener);
    await tester.pumpWidget(const ProviderScope(child: MaterialApp(home: AboutScreen())));
    await tester.pumpAndSettle();
    final source = find.byKey(const Key('about-source'));
    await tester.scrollUntilVisible(source, 120);
    await tester.tap(source);
    await tester.pumpAndSettle();
    final issues = find.byKey(const Key('about-issues'));
    await tester.scrollUntilVisible(issues, 120);
    await tester.tap(issues);
    await tester.pumpAndSettle();
    expect(recorder.opened, [
      'https://github.com/ayushgohil/Ember-Arc',
      'https://github.com/ayushgohil/Ember-Arc/issues',
    ]);
  });

  testWidgets('public permission rationale shows policy without any providers', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PrivacyPolicyScreen(standalone: true)));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('privacy-policy-content')), findsOneWidget);
    expect(find.byTooltip('Close'), findsOneWidget);
    final contact = find.byWidgetPredicate((widget) =>
        widget is SelectableText &&
        widget.data == 'github.com/ayushgohil/Ember-Arc/issues');
    await tester.scrollUntilVisible(contact, 200, scrollable: find.byType(Scrollable).first);
    expect(contact, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

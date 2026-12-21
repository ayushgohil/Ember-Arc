import 'package:drift/drift.dart' show Value;
import 'package:ember/data/database.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/ui/home/ring_painter.dart';
import 'package:ember/ui/welcome/welcome_demo.dart';
import 'package:ember/ui/add_habit/habit_created_screen.dart';
import 'package:ember/theme/ember_theme.dart';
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
import 'add_habit_helpers.dart' show createHabit;

class _RecordingLinkOpener implements LinkOpener {
  final opened = <String>[];

  @override
  Future<bool> open(String url) async {
    opened.add(url);
    return true;
  }
}

Future<void> tapWelcome(WidgetTester tester, String key, {double delta = 160}) async {
  final target = find.byKey(Key(key));
  await tester.scrollUntilVisible(target, delta);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await settle(tester);
}

double demoProgress(WidgetTester tester) =>
    (tester.widget<CustomPaint>(find.byKey(const Key('welcome-demo-ring'))).painter! as RingPainter).progress;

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

  test('onboarding copy is localized with consistent step counts', () {
    expect(AppLanguage.en.welcomeStep(2, 3), 'Step 2 of 3');
    for (final language in [AppLanguage.hi, AppLanguage.gu]) {
      expect(language.welcomeStep(2, 3), contains('2'));
      expect(language.welcomeStep(2, 3), contains('3'));
      expect(language.welcomeDemoTitle, isNot(AppLanguage.en.welcomeDemoTitle));
      expect(language.welcomeStarterInfo, isNot(AppLanguage.en.welcomeStarterInfo));
      expect(language.welcomePrivateInfo, isNot(AppLanguage.en.welcomePrivateInfo));
    }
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
    await tapWelcome(tester, 'welcome-next');
    expect(find.text(AppLanguage.gu.welcomeDemoTitle), findsOneWidget);
    await tapWelcome(tester, 'welcome-skip', delta: -180);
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

  testWidgets('practice check-in animates, stays in memory and survives back navigation', (tester) async {
    final db = await startApp(tester, welcomePending: true);
    await tapWelcome(tester, 'welcome-next');
    expect(find.byKey(const ValueKey('welcome-step-1')), findsOneWidget);
    final demo = find.byKey(const Key('welcome-demo'));
    await tester.ensureVisible(demo);
    await tester.tap(demo);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));
    expect(demoProgress(tester), greaterThan(0));
    expect(demoProgress(tester), lessThan(1));
    await tester.pumpAndSettle();
    expect(demoProgress(tester), 1);
    expect(tester.widget<Semantics>(demo).properties.toggled, isTrue);
    expect((await tester.runAsync(() => db.select(db.habits).get()))!, isEmpty);
    expect((await tester.runAsync(() => db.select(db.completions).get()))!, isEmpty);

    await tapWelcome(tester, 'welcome-next');
    expect(find.text(strings.welcomeStarterTitle), findsOneWidget);
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text(strings.welcomeDemoTitle), findsOneWidget);
    await tester.ensureVisible(demo);
    expect(demoProgress(tester), 1);
    await tester.tap(demo);
    await tester.pumpAndSettle();
    expect(demoProgress(tester), 0);
    expect(tester.widget<Semantics>(demo).properties.toggled, isFalse);
    await tapWelcome(tester, 'welcome-back', delta: -160);
    expect(find.byKey(const Key('welcome-logo')), findsOneWidget);
    expect(await tester.runAsync(loadWelcomePending), isTrue);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('starter opens an editable draft and only explicit creation saves it', (tester) async {
    final db = await startApp(tester, welcomePending: true);
    await tapWelcome(tester, 'welcome-next');
    // The demo is optional; no sample is written or required to proceed.
    await tapWelcome(tester, 'welcome-next');
    await tapWelcome(tester, 'welcome-starter-read');
    expect(find.byType(AddHabitScreen), findsOneWidget);
    final name = find.byType(TextField).first;
    expect(tester.widget<TextField>(name).controller!.text, strings.read);
    expect(tester.widget<TextField>(name).autofocus, isFalse);
    expect((await tester.runAsync(() => db.select(db.habits).get()))!, isEmpty);
    await tester.enterText(name, 'Read a chapter');
    await createHabit(tester);
    final saved = (await tester.runAsync(() => db.select(db.habits).get()))!.single;
    expect(saved.name, 'Read a chapter');
    expect(saved.taskType, HabitTaskType.timed.index);
    expect(saved.targetDurationSeconds, 20 * 60);
    expect(saved.iconKey, 'book');
    expect(saved.reminderEnabled, isFalse);
    expect(saved.healthMetric, 0);
    expect(await tester.runAsync(loadWelcomePending), isFalse);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('a cancelled starter creates no data and does not reopen welcome', (tester) async {
    final db = await startApp(tester, welcomePending: true);
    await tapWelcome(tester, 'welcome-next');
    await tapWelcome(tester, 'welcome-next');
    await tapWelcome(tester, 'welcome-starter-journal');
    expect(find.byType(AddHabitScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    expect((await tester.runAsync(() => db.select(db.habits).get()))!, isEmpty);
    expect(await tester.runAsync(loadWelcomePending), isFalse);
    await shutDown(tester, db);
  });

  testWidgets('restore is reachable from the last onboarding page at large text size', (tester) async {
    final db = await startApp(tester, welcomePending: true);
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await settle(tester);
    await tapWelcome(tester, 'welcome-next');
    await tapWelcome(tester, 'welcome-next');
    expect(find.text(strings.welcomeStarterTitle), findsOneWidget);
    await tapWelcome(tester, 'welcome-restore');
    expect(find.byType(BackupScreen), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.byKey(const Key('welcome-screen')), findsNothing);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });

  testWidgets('demo reduced motion draws the final state immediately', (tester) async {
    var done = false;
    await tester.pumpWidget(MaterialApp(
      theme: emberTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: Scaffold(
        body: StatefulBuilder(builder: (context, setState) => WelcomeDemo(
          done: done,
          onTap: () => setState(() => done = !done),
        )),
      ),
    ));
    final demo = find.byKey(const Key('welcome-demo'));
    await tester.tap(demo);
    await tester.pump();
    expect(demoProgress(tester), 1);
    await tester.tap(demo);
    await tester.pump();
    expect(demoProgress(tester), 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('creation celebration remains scrollable on a short phone at 200% text', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: emberTheme(paletteById('paper')),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: const TextScaler.linear(2),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: HabitCreatedScreen(
        name: 'A little reading every evening',
        iconKey: 'book',
        color: const Color(0xFFFFB347),
        scheduleText: strings.everyDay,
        startDate: DateTime(2026, 1, 1),
        startsToday: true,
      ),
    ));
    await tester.pumpAndSettle();
    final done = find.byKey(const Key('celebration-done'));
    await tester.ensureVisible(done);
    await tester.pumpAndSettle();
    expect(done.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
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

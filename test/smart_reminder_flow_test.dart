import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'add_habit_helpers.dart' show openStep;
import 'home_flow_test.dart' show openMenu, settle, shutDown, startApp;

void main() {
  testWidgets('smart reminders are opt-in and keep the fallback time through edits', (tester) async {
    final db = await startApp(tester, withHabit: true);
    tester.view.physicalSize = const Size(411, 3000);
    await settle(tester);

    Future<void> edit() async {
      await openMenu(tester);
      await tester.tap(find.text('Edit habit'));
      await settle(tester);
      await openStep(tester, 2);
    }

    Future<void> saveAndReturnHome() async {
      await tester.tap(find.text('Save changes'));
      // Permission handling, Drift reads and navigation finish on separate
      // turns. Wait for the actual route change before opening the menu again.
      await tester.pump();
      for (var i = 0; i < 12; i++) {
        await settle(tester);
        if (find.text('Save changes').evaluate().isEmpty &&
            find.text('DSA learning').evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.text('Save changes'), findsNothing);
      expect(find.text('DSA learning'), findsWidgets);
      // The test has no Android permission plugin. Let its snackbar close.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }

    await edit();
    final smart = find.byKey(const Key('smart-reminders'));
    expect(smart, findsNothing);
    await tester.tap(find.text('Daily reminder'));
    await settle(tester);
    expect(tester.widget<SwitchListTile>(smart).value, isFalse);
    await tester.tap(smart);
    await settle(tester);
    expect(find.text('Fallback time'), findsOneWidget);
    expect(find.textContaining('until 3 days'), findsOneWidget);
    await saveAndReturnHome();
    final saved = (await tester.runAsync(db.activeHabitsNow))!.single;
    expect(saved.smartReminders, isTrue);
    expect(saved.reminderHour, 20);

    await edit();
    expect(tester.widget<SwitchListTile>(smart).value, isTrue);
    await tester.tap(smart);
    await settle(tester);
    expect(find.text('Reminder time'), findsOneWidget);
    await saveAndReturnHome();
    final manual = (await tester.runAsync(db.activeHabitsNow))!.single;
    expect(manual.smartReminders, isFalse);
    expect(manual.reminderEnabled, isTrue);
    expect(manual.reminderHour, 20);
    await shutDown(tester, db);
  });
}

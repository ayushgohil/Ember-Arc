import 'dart:async';

import 'package:ember/core/day.dart';
import 'package:ember/notifications/habit_notification_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

void main() {
  const timeout = Timeout(Duration(seconds: 45));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await settle(tester);
  }

  testWidgets('a new reminder refresh waits for the previous schedule to finish', (tester) async {
    final release = Completer<void>();
    final messenger = tester.binding.defaultBinaryMessenger;
    var calls = 0;
    messenger.setMockMethodCallHandler(reminderRefreshChannel, (call) async {
      if (++calls == 1) await release.future;
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(reminderRefreshChannel, null));

    final queue = ReminderRefreshQueue();
    final first = queue.syncAll(const [], protections: const []);
    final second = queue.syncAll(const [], protections: const []);
    await tester.pump();
    expect(calls, 1);
    release.complete();
    await tester.pump();
    await Future.wait([first, second]);
    expect(calls, 2);
  });

  testWidgets('start and cancel a challenge without changing the habit log', timeout: timeout, (tester) async {
    final db = await startApp(tester, withHabit: true);
    await tap(tester, find.text('DSA learning').last);
    await tap(tester, find.byKey(const Key('main-nav-progress')));
    await tap(tester, find.byTooltip('Milestones'));
    expect(find.text('1 of 6 badges earned'), findsOneWidget);
    await tap(tester, find.text('Challenges'));
    await tap(tester, find.text('New challenge'));
    await tap(tester, find.text('DSA learning').last);
    await tap(tester, find.text('3 days'));
    await tap(tester, find.text('Start challenge'));
    expect(find.text('1 of 3 days met'), findsOneWidget);
    await tap(tester, find.byTooltip('Cancel challenge'));
    await tap(tester, find.widgetWithText(FilledButton, 'Cancel challenge'));
    expect(find.text('New challenge'), findsOneWidget);
    expect(await tester.runAsync(() => db.select(db.completions).get()), hasLength(1));
    await shutDown(tester, db);
  });

  testWidgets('freeze today, verify the dashboard and remove the freeze', timeout: timeout, (tester) async {
    final db = await startApp(tester, withHabit: true);
    await tap(tester, find.byKey(const Key('main-nav-progress')));
    await tap(tester, find.byTooltip('Milestones'));
    await tap(tester, find.text('Time off'));
    await tap(tester, find.text('Freeze a day'));
    await tap(tester, find.text('DSA learning').last);
    await tap(tester, find.text('Today'));
    final freezes = (await tester.runAsync(db.protectionsNow))!;
    expect(freezes.single.startsOn, currentDayKey());
    await tester.pageBack();
    await settle(tester);
    await tap(tester, find.byKey(const Key('main-nav-today')));
    expect(find.text('No habits due on this day'), findsOneWidget);
    expect(find.text('All sparks lit'), findsNothing);
    await tap(tester, find.byKey(const Key('main-nav-progress')));
    await tap(tester, find.byTooltip('Milestones'));
    await tap(tester, find.text('Time off'));
    await tap(tester, find.byTooltip('Remove freeze'));
    await tap(tester, find.text('Remove'));
    expect(await tester.runAsync(db.protectionsNow), isEmpty);
    await shutDown(tester, db);
  });

  testWidgets('schedule vacation and return early from the Home banner', timeout: timeout, (tester) async {
    final db = await startApp(tester, withHabit: true);
    await tap(tester, find.byKey(const Key('main-nav-progress')));
    await tap(tester, find.byTooltip('Milestones'));
    await tap(tester, find.text('Time off'));
    await tap(tester, find.text('Plan vacation'));
    await tap(tester, find.text('7 days from today'));
    await tap(tester, find.text('Schedule'));
    expect(find.text('Vacation active'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    await tap(tester, find.byKey(const Key('main-nav-today')));
    await tap(tester, find.text('Vacation active'));
    await tap(tester, find.text('End vacation'));
    await tap(tester, find.text('Confirm'));
    expect(find.text('Plan vacation'), findsOneWidget);
    await tester.pageBack();
    await settle(tester);
    expect(find.text('0 of 1 due habits done'), findsOneWidget);
    expect(await tester.runAsync(() => db.select(db.completions).get()), isEmpty);
    await shutDown(tester, db);
  });
}

import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:ember/core/analytics.dart';
import 'package:ember/core/day.dart';
import 'package:ember/core/goals.dart';
import 'package:ember/core/protected_days.dart';
import 'package:ember/core/review.dart';
import 'package:ember/core/streak.dart';
import 'package:ember/data/database.dart';
import 'package:ember/data/milestones.dart';
import 'package:ember/data/providers.dart';
import 'package:ember/l10n/strings.dart';
import 'package:ember/ui/share/progress_card_data.dart';
import 'package:ember/ui/share/progress_card_screen.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'home_flow_test.dart' show settle, shutDown, startApp;

const _timeout = Timeout(Duration(seconds: 60));

AnalyticsHabit _input({
  required int id, required DateTime start, required Map<String, int> amounts,
  Schedule schedule = const Schedule(), ProtectedDays protected = const ProtectedDays(),
}) => AnalyticsHabit(
  id: id, start: start, end: null, limit: false,
  timeline: GoalTimeline.single(target: 1, schedule: schedule), amounts: amounts,
  protectedDays: protected,
);

Finder _key(String key) => find.byKey(Key(key));

Future<void> _tap(WidgetTester tester, String key) async {
  await tester.ensureVisible(_key(key));
  await tester.pumpAndSettle();
  await tester.tap(_key(key));
  await settle(tester);
}

void main() {
  final monday = DateTime(2026, 12, 21);
  final wednesday = addDays(monday, 2);

  test('daily cards reuse fixed daily scores and exclude flexible and protected goals', () {
    final snapshot = ReviewSnapshot(window: ReviewWindow(wednesday, wednesday, ReviewMode.daily), habits: [
      _input(id: 1, start: monday, amounts: {dayKey(wednesday): 1}),
      _input(id: 2, start: monday, amounts: {}),
      _input(id: 3, start: monday, amounts: {},
          protected: ProtectedDays(freezes: {dayKey(wednesday)})),
      _input(id: 4, start: monday, amounts: {dayKey(wednesday): 1},
          schedule: const Schedule(type: ScheduleType.timesPerWeek, timesPerWeek: 3)),
    ]);
    final card = ProgressCardData.review(snapshot);
    expect(card.value, '1/2');
    expect(card.rate, .5);
    expect(card.status, strings.reviewOpenDay);
    expect(card.detail, strings.reviewLogs(2));
    expect(card.habitName, isNull);
    expect(card.start, wednesday);
  });

  test('weekly cards use closed periods and omit future and open dates from scoring', () {
    final snapshot = ReviewSnapshot(window: ReviewWindow(wednesday, wednesday, ReviewMode.weekly), habits: [
      _input(id: 1, start: monday, amounts: {dayKey(monday): 1, dayKey(wednesday): 1}),
    ]);
    final card = ProgressCardData.review(snapshot);
    expect(card.value, '50%');
    expect(card.rate, .5);
    expect(card.detail, strings.analysisCompleted(1, 2));
    expect(card.start, monday);
    expect(card.end, wednesday);
    expect(card.status, strings.reviewOpenWeek);
    final empty = ProgressCardData.review(ReviewSnapshot(
      window: ReviewWindow(monday, monday, ReviewMode.weekly), habits: [
        _input(id: 1, start: monday, amounts: {dayKey(monday): 1}),
      ],
    ));
    expect(empty.value, '—');
    expect(empty.rate, isNull);
    expect(empty.detail, strings.analysisNoPeriods);
    final noDaily = ProgressCardData.review(ReviewSnapshot(
      window: ReviewWindow(monday, monday, ReviewMode.daily), habits: const [],
    ));
    expect(noDaily.value, '—');
    expect(noDaily.rate, isNull);
  });

  test('streak units and achievements match stored progress, only earned awards share', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    final id = await db.insertHabit(HabitsCompanion.insert(
      name: 'Private routine', iconKey: 'code', colorValue: 0xFFFF7848, createdAt: Value(monday),
    ));
    final habit = await (db.select(db.habits)..where((h) => h.id.equals(id))).getSingle();
    final timeline = GoalTimeline.single(target: 1, schedule: const Schedule(type: ScheduleType.weekly));
    final history = buildHistory(habit, timeline, {dayKey(monday): 1}, wednesday);
    final streak = ProgressCardData.streak(history);
    expect(streak.value, history.stats.currentStreak.longLabel);
    expect(streak.detail, contains(history.stats.bestStreak.longLabel));
    expect(streak.habitName, habit.name);
    expect(ProgressCardData.badge(const Achievement('Badge', 'Description', 1, 2)), isNull);
    expect(ProgressCardData.badge(const Achievement('Badge', 'Description', 2, 2))!.value, 'Badge');
    final challenge = HabitChallenge(habitId: id, startsOn: dayKey(monday), targetDays: 2);
    expect(ProgressCardData.challenge(ChallengeProgress(habit, challenge, [dayKey(monday)])), isNull);
    final win = ProgressCardData.challenge(ChallengeProgress(habit, challenge, [
      dayKey(monday), dayKey(addDays(monday, 1)), dayKey(wednesday),
    ]))!;
    expect(win.value, strings.daysValue(2));
    expect(win.start, addDays(monday, 1));
    expect(win.habitName, habit.name);
  });

  // The real renderer is exercised separately from the Android share backend.
  for (final format in ProgressCardFormat.values) {
    testWidgets('renders a 1080px PNG in ${format.name} format', (tester) async {
      final key = GlobalKey();
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
        child: FittedBox(child: RepaintBoundary(
          key: key,
          child: ProgressCardArtwork(
            data: const ProgressCardData(
              kind: ProgressCardKind.daily, title: 'Daily review', value: '3/4',
              label: 'Daily goals met', detail: '4 habit logs', rate: .75,
            ),
            format: format, style: ProgressCardStyle.ember, includeName: false, includeDate: false,
          ),
        )),
      ))));
      await settle(tester);
      final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final png = (await tester.runAsync(() => captureProgressCard(boundary)))!;
      expect(png.take(8), [137, 80, 78, 71, 13, 10, 26, 10]);
      final header = ByteData.sublistView(png);
      expect(header.getUint32(16), 1080);
      expect(header.getUint32(20), (format.height * 3).round());
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('card artwork fits long localized text with optional name and dates',
      (tester) async {
    for (final language in AppLanguage.values) {
      for (final format in ProgressCardFormat.values) {
        for (final style in ProgressCardStyle.values) {
          await tester.pumpWidget(MaterialApp(home: Scaffold(body: Center(
            child: FittedBox(child: ProgressCardArtwork(
              data: ProgressCardData(
                kind: ProgressCardKind.weekly,
                title: '${language.reviewWeekly} ${language.reviewClosedGoals}',
                value: '100%',
                label: language.reviewClosedGoals,
                detail: '${language.reviewOpenWeek} ${language.reviewOpenWeek}',
                status: language.reviewOpenWeek,
                habitName: List.filled(5, language.reviewWeekly).join(' '),
                start: monday, end: wednesday, rate: 1,
              ),
              format: format, style: style, includeName: true, includeDate: true,
            )),
          ))));
          await tester.pumpAndSettle();
          expect(find.byKey(const Key('share-card-exported-name')), findsOneWidget);
          expect(tester.takeException(), isNull, reason: '$language / $format / $style');
        }
      }
    }
  });

  testWidgets('composer requires explicit sharing, previews the chosen style and hides names by default',
      timeout: _timeout, (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 780);
    tester.platformDispatcher.textScaleFactorTestValue = 1.8;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    var shares = 0;
    Size? captured;
    final fakeBytes = Uint8List.fromList([1, 2, 3]);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        progressCardCaptureProvider.overrideWithValue((boundary) async {
          captured = boundary.size;
          return fakeBytes;
        }),
        progressCardSharerProvider.overrideWithValue((png) async {
          expect(png, fakeBytes);
          shares++;
        }),
      ],
      child: MaterialApp(home: ProgressCardScreen(data: ProgressCardData(
        kind: ProgressCardKind.challenge, title: 'Challenge won', value: '30 days',
        label: 'Completed', detail: '30 of 30 completed',
        start: monday, end: monday, habitName: 'Private routine',
      ))),
    ));
    await settle(tester);
    expect(find.text('Private routine'), findsNothing);
    expect(shares, 0);
    await _tap(tester, 'share-card-name');
    expect(find.text('Private routine'), findsOneWidget);
    await _tap(tester, 'share-card-name');
    expect(find.text('Private routine'), findsNothing);
    await _tap(tester, 'share-card-date');
    await _tap(tester, 'share-card-story');
    await _tap(tester, 'share-card-style-ocean');
    final artwork = tester.widget<ProgressCardArtwork>(find.byType(ProgressCardArtwork));
    expect(artwork.format, ProgressCardFormat.story);
    expect(artwork.style, ProgressCardStyle.ocean);
    expect(artwork.includeDate, isFalse);
    expect(artwork.includeName, isFalse);
    expect(shares, 0);
    await _tap(tester, 'share-card-export');
    for (var i = 0; i < 5 && shares == 0; i++) {
      await settle(tester);
    }
    expect(shares, 1);
    expect(captured, const Size(360, 640));
    expect(tester.takeException(), isNull);
  });

  testWidgets('review, habit detail and earned badges open the matching card without leaking journal text',
      timeout: _timeout, (tester) async {
    late int id;
    final db = await startApp(tester, seed: (db) async {
      final today = currentDay();
      id = await db.insertHabit(HabitsCompanion.insert(
        name: 'Private habit', iconKey: 'book', colorValue: 0xFFFF7848,
        createdAt: Value(addDays(today, -1)),
      ));
      await db.setCompletion(habitId: id, day: dayKey(today), amount: 1);
      await db.setDayNote(day: dayKey(today), note: 'Private journal entry');
    });
    await _tap(tester, 'home-review');
    await _tap(tester, 'review-share-card');
    ProgressCardData data() => tester.widget<ProgressCardScreen>(find.byType(ProgressCardScreen)).data;
    expect(data().kind, ProgressCardKind.daily);
    expect(data().habitName, isNull);
    expect(find.text('Private journal entry'), findsNothing);
    await tester.pageBack();
    await settle(tester);
    await _tap(tester, 'review-weekly');
    await _tap(tester, 'review-share-card');
    expect(data().kind, ProgressCardKind.weekly);
    await tester.pageBack();
    await settle(tester);
    await tester.pageBack();
    await settle(tester);
    await _tap(tester, 'main-nav-habits');
    await _tap(tester, 'library-primary-$id');
    await _tap(tester, 'habit-share-card');
    expect(data().kind, ProgressCardKind.streak);
    expect(find.text('Private habit'), findsNothing);
    await tester.pageBack();
    await settle(tester);
    await tester.pageBack();
    await settle(tester);
    await _tap(tester, 'main-nav-progress');
    await tester.tap(find.byTooltip('Milestones'));
    await settle(tester);
    expect(_key('share-badge-0'), findsOneWidget);
    expect(_key('share-badge-1'), findsNothing);
    await _tap(tester, 'share-badge-0');
    expect(data().kind, ProgressCardKind.badge);
    expect(tester.takeException(), isNull);
    await shutDown(tester, db);
  });
}

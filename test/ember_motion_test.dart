import 'package:ember/theme/interaction_controller.dart';
import 'package:ember/ui/common/ember_motion.dart';
import 'package:ember/ui/common/ember_pressable.dart';
import 'package:ember/ui/home/habit_tile.dart';
import 'package:ember/ui/home/ring_painter.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('interaction preferences default sensibly and survive reload independently', () async {
    SharedPreferences.setMockInitialValues({});
    final defaults = await loadInteractionPreferences();
    expect(defaults.reduceMotion, isFalse);
    expect(defaults.hapticsEnabled, isTrue);

    final controller = InteractionController(defaults);
    addTearDown(controller.dispose);
    await controller.setReduceMotion(true);
    expect(controller.state.reduceMotion, isTrue);
    expect(controller.state.hapticsEnabled, isTrue);
    await controller.setHapticsEnabled(false);
    expect(controller.state.reduceMotion, isTrue);
    expect(controller.state.hapticsEnabled, isFalse);

    final restored = await loadInteractionPreferences();
    expect(restored.reduceMotion, isTrue);
    expect(restored.hapticsEnabled, isFalse);
    await controller.setReduceMotion(false);
    final changed = await loadInteractionPreferences();
    expect(changed.reduceMotion, isFalse);
    expect(changed.hapticsEnabled, isFalse);
  });

  testWidgets('local motion setting honors the system and preserves child state', (tester) async {
    final local = ValueNotifier(const InteractionPreferences());
    final system = ValueNotifier(false);
    addTearDown(local.dispose);
    addTearDown(system.dispose);
    const field = Key('stateful-child');

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<bool>(
          valueListenable: system,
          builder: (context, systemReduced, _) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: systemReduced),
            child: ValueListenableBuilder<InteractionPreferences>(
              valueListenable: local,
              builder: (_, preferences, child) => EmberInteractionScope(
                preferences: preferences,
                child: child!,
              ),
              child: const TextField(key: field),
            ),
          ),
        ),
      ),
    ));

    BuildContext fieldContext() => tester.element(find.byKey(field));
    await tester.enterText(find.byKey(field), 'Keep me');
    expect(EmberMotion.duration(fieldContext(), EmberMotion.progress), EmberMotion.progress);
    expect(EmberMotion.sheetStyle(fieldContext()).duration, EmberMotion.pageEnter);
    expect(EmberMotion.sheetStyle(fieldContext()).reverseDuration, EmberMotion.pageExit);

    local.value = const InteractionPreferences(reduceMotion: true);
    await tester.pump();
    expect(EmberMotion.duration(fieldContext(), EmberMotion.progress), Duration.zero);
    expect(EmberMotion.sheetStyle(fieldContext()).duration, Duration.zero);
    expect(EmberMotion.sheetStyle(fieldContext()).reverseDuration, Duration.zero);
    expect(find.text('Keep me'), findsOneWidget);

    // The app may reduce motion further but cannot re-enable system-disabled motion.
    local.value = const InteractionPreferences();
    system.value = true;
    await tester.pump();
    expect(EmberMotion.reduced(fieldContext()), isTrue);
    expect(find.text('Keep me'), findsOneWidget);

    system.value = false;
    await tester.pump();
    expect(EmberMotion.reduced(fieldContext()), isFalse);
    expect(find.text('Keep me'), findsOneWidget);
  });

  testWidgets('haptic actions honor their own preference', (tester) async {
    final calls = <String?>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'HapticFeedback.vibrate') calls.add(call.arguments as String?);
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));

    final preferences = ValueNotifier(const InteractionPreferences(reduceMotion: true));
    addTearDown(preferences.dispose);
    const target = Key('haptic-context');
    await tester.pumpWidget(MaterialApp(
      home: ValueListenableBuilder<InteractionPreferences>(
        valueListenable: preferences,
        builder: (_, value, child) => EmberInteractionScope(
          preferences: value,
          child: child!,
        ),
        child: const SizedBox(key: target),
      ),
    ));
    BuildContext targetContext() => tester.element(find.byKey(target));

    await EmberHaptics.selection(targetContext());
    await EmberHaptics.confirmation(targetContext());
    await EmberHaptics.celebration(targetContext());
    expect(calls, [
      'HapticFeedbackType.selectionClick',
      'HapticFeedbackType.mediumImpact',
      'HapticFeedbackType.heavyImpact',
    ]);

    preferences.value = const InteractionPreferences(hapticsEnabled: false);
    await tester.pump();
    await EmberHaptics.selection(targetContext());
    await EmberHaptics.confirmation(targetContext());
    await EmberHaptics.celebration(targetContext());
    expect(calls, hasLength(3));
  });

  testWidgets('press feedback returns to rest after tap, drag cancellation and long press', (tester) async {
    var taps = 0;
    var holds = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: EmberPressable(
            onTap: () => taps++,
            onLongPress: () => holds++,
            child: const SizedBox(width: 120, height: 120),
          ),
        ),
      ),
    ));
    double scale() => tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;
    final press = find.byType(EmberPressable);
    final gesture = await tester.startGesture(tester.getCenter(press));
    await tester.pump();
    expect(scale(), .97);
    await gesture.up();
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(taps, 1);

    final drag = await tester.startGesture(tester.getCenter(press));
    await tester.pump(const Duration(milliseconds: 120));
    await drag.moveBy(const Offset(0, 100));
    await tester.pumpAndSettle();
    expect(scale(), 1);
    await drag.up();
    expect(taps, 1);

    await tester.longPress(press);
    await tester.pumpAndSettle();
    expect(scale(), 1);
    expect(holds, 1);
    expect(taps, 1);
  });

  testWidgets('reduced motion never scales a pressed surface but still accepts taps', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: EmberInteractionScope(
        preferences: const InteractionPreferences(reduceMotion: true),
        child: Center(
          child: EmberPressable(
            onTap: () => taps++,
            child: const SizedBox(width: 120, height: 120),
          ),
        ),
      ),
    ));
    final gesture = await tester.startGesture(tester.getCenter(find.byType(EmberPressable)));
    await tester.pump(const Duration(milliseconds: 120));
    final animation = tester.widget<AnimatedScale>(find.byType(AnimatedScale));
    expect(animation.scale, 1);
    expect(animation.duration, Duration.zero);
    await gesture.up();
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets('ring starts at saved progress and retargets smoothly during rapid updates', (tester) async {
    final progress = ValueNotifier(.4);
    addTearDown(progress.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 120,
            child: ValueListenableBuilder<double>(
              valueListenable: progress,
              builder: (_, value, __) => HabitTile(
                name: 'Read',
                icon: Icons.book_rounded,
                color: Colors.orange,
                progress: value,
                streakLabel: '2d',
                streakActive: true,
                onTap: () {},
                onLongPress: () {},
              ),
            ),
          ),
        ),
      ),
    ));
    double visibleProgress() {
      final paint = tester.widget<CustomPaint>(find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is RingPainter,
      ));
      return (paint.painter! as RingPainter).progress;
    }

    expect(visibleProgress(), closeTo(.4, .001));
    progress.value = 1;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final inFlight = visibleProgress();
    expect(inFlight, greaterThan(.4));
    expect(inFlight, lessThan(1));

    progress.value = .2;
    await tester.pump();
    expect(visibleProgress(), closeTo(inFlight, .001));
    await tester.pump(EmberMotion.progress);
    expect(visibleProgress(), closeTo(.2, .001));
  });
}

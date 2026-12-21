import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/day.dart';
import '../../data/providers.dart';
import '../common/ember_motion.dart';

/// The last explicitly celebrated Ember Arc day in this app session.
/// A saved day, filter change, restore, or background sync never sets it.
final dailyCelebrationDayProvider = StateProvider<String?>((ref) => null);

/// One tactile response for an explicit successful Home log. The strongest
/// feedback replaces the ordinary confirmation when that log finishes the day.
/// Returns true when this is the first visual daily reward in the session.
bool playHabitLogFeedback(
  BuildContext context,
  WidgetRef ref, {
  required HabitView view,
  required int savedAmount,
  required DateTime day,
  required List<HabitView>? before,
}) {
  final completed = !view.habit.limitMode && !view.isDone &&
      view.target > 0 && savedAmount >= view.target;
  if (!completed) {
    unawaited(EmberHaptics.selection(context));
    return false;
  }

  final lastDue = view.isDueOn(day) && before != null &&
      before.any((other) => other.habit.id == view.habit.id &&
          other.isDueOn(day) && !other.isDone) &&
      before.where((other) => other.isDueOn(day) && other.habit.id != view.habit.id)
          .every((other) => other.isDone);
  final key = dayKey(day);
  // Preserve explicit logging haptics for history, but reserve the visual
  // reward for the real day while it is being viewed.
  final reward = lastDue &&
      key == currentDayKey() &&
      key == dayKey(ref.read(todayProvider)) &&
      ref.read(dailyCelebrationDayProvider) != key;
  if (reward) ref.read(dailyCelebrationDayProvider.notifier).state = key;
  unawaited(lastDue
      ? EmberHaptics.celebration(context)
      : EmberHaptics.confirmation(context));
  return reward;
}

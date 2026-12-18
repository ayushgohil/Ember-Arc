import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../common/ember_motion.dart';

/// One tactile response for an explicit successful Home log. The strongest
/// feedback replaces the ordinary confirmation when that log finishes the day.
Future<void> playHabitLogFeedback(
  BuildContext context, {
  required HabitView view,
  required int savedAmount,
  required DateTime day,
  required List<HabitView>? before,
}) {
  final completed = !view.habit.limitMode && !view.isDone &&
      view.target > 0 && savedAmount >= view.target;
  if (!completed) return EmberHaptics.selection(context);

  final lastDue = view.isDueOn(day) && before != null &&
      before.any((other) => other.habit.id == view.habit.id &&
          other.isDueOn(day) && !other.isDone) &&
      before.where((other) => other.isDueOn(day) && other.habit.id != view.habit.id)
          .every((other) => other.isDone);
  return lastDue
      ? EmberHaptics.celebration(context)
      : EmberHaptics.confirmation(context);
}

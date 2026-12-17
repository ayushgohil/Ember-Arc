import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/providers.dart';

const welcomeKey = 'welcome_completed';

/// Read before the first app frame. If preferences cannot be read, keep the
/// normal home screen available.
Future<bool> loadWelcomePending() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return !(prefs.getBool(welcomeKey) ?? false);
  } catch (_) {
    return false;
  }
}

Future<void> _rememberWelcome() async {
  try {
    await (await SharedPreferences.getInstance()).setBool(welcomeKey, true);
  } catch (_) {
    // The current session can still continue.
  }
}

/// The app entry point provides the persisted initial value.
final initialWelcomePendingProvider = Provider<bool>((ref) => false);

final welcomePendingProvider = StateNotifierProvider<WelcomeController, bool>(
  (ref) => WelcomeController(ref.watch(initialWelcomePendingProvider)),
);

class WelcomeController extends StateNotifier<bool> {
  WelcomeController(super.initial);

  Future<void> dismiss() async {
    state = false;
    await _rememberWelcome();
  }
}

/// Before offering onboarding on upgrade, look for any habit (including
/// archived, paused and future ones) or a saved daily note.
final welcomeNeededProvider = FutureProvider.autoDispose<bool>((ref) async {
  final db = ref.watch(databaseProvider);
  final hasHabits = (await (db.select(db.habits)..limit(1)).get()).isNotEmpty;
  final hasNotes = (await (db.select(db.dayNotes)..limit(1)).get()).isNotEmpty;
  if (hasHabits || hasNotes) {
    await _rememberWelcome();
    return false;
  }
  return true;
});

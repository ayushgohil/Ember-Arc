import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _reduceMotionKey = 'reduce_motion';
const _hapticsKey = 'haptic_feedback';

/// Device-local interaction preferences, independent of habit data and backups.
class InteractionPreferences {
  const InteractionPreferences({
    this.reduceMotion = false,
    this.hapticsEnabled = true,
  });

  final bool reduceMotion;
  final bool hapticsEnabled;

  InteractionPreferences copyWith({bool? reduceMotion, bool? hapticsEnabled}) =>
      InteractionPreferences(
        reduceMotion: reduceMotion ?? this.reduceMotion,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
      );
}

/// Read before the first UI frame so a saved reduced-motion choice never flashes
/// the default animations on startup.
Future<InteractionPreferences> loadInteractionPreferences() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return InteractionPreferences(
      reduceMotion: prefs.getBool(_reduceMotionKey) ?? false,
      hapticsEnabled: prefs.getBool(_hapticsKey) ?? true,
    );
  } catch (_) {
    return const InteractionPreferences();
  }
}

final initialInteractionPreferencesProvider = Provider<InteractionPreferences>(
  (ref) => const InteractionPreferences(),
);

final interactionPreferencesProvider =
    StateNotifierProvider<InteractionController, InteractionPreferences>(
  (ref) => InteractionController(ref.watch(initialInteractionPreferencesProvider)),
);

class InteractionController extends StateNotifier<InteractionPreferences> {
  InteractionController(super.initial);

  Future<void> setReduceMotion(bool value) async {
    state = state.copyWith(reduceMotion: value);
    await _save(_reduceMotionKey, value);
  }

  Future<void> setHapticsEnabled(bool value) async {
    state = state.copyWith(hapticsEnabled: value);
    await _save(_hapticsKey, value);
  }

  Future<void> _save(String key, bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(key, value);
    } catch (_) {
      // The current session still uses the selected preference.
    }
  }
}

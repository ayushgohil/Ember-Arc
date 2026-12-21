import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _reduceMotionKey = 'reduce_motion';
const _hapticsKey = 'haptic_feedback';
const _contrastKey = 'high_contrast';
const _habitMenusKey = 'visible_habit_menus';
const _reachKey = 'reachable_actions';

/// Standard keeps the established Home header. Left/right bring check-in and
/// creation to the lower corner closest to the chosen hand.
enum ReachableActions { standard, left, right }

/// Device-local interaction preferences, independent of habit data and backups.
class InteractionPreferences {
  const InteractionPreferences({
    this.reduceMotion = false,
    this.hapticsEnabled = true,
    this.highContrast = false,
    this.visibleHabitMenus = false,
    this.reachableActions = ReachableActions.standard,
  });

  final bool reduceMotion;
  final bool hapticsEnabled;
  final bool highContrast;
  final bool visibleHabitMenus;
  final ReachableActions reachableActions;

  InteractionPreferences copyWith({
    bool? reduceMotion,
    bool? hapticsEnabled,
    bool? highContrast,
    bool? visibleHabitMenus,
    ReachableActions? reachableActions,
  }) =>
      InteractionPreferences(
        reduceMotion: reduceMotion ?? this.reduceMotion,
        hapticsEnabled: hapticsEnabled ?? this.hapticsEnabled,
        highContrast: highContrast ?? this.highContrast,
        visibleHabitMenus: visibleHabitMenus ?? this.visibleHabitMenus,
        reachableActions: reachableActions ?? this.reachableActions,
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
      highContrast: prefs.getBool(_contrastKey) ?? false,
      visibleHabitMenus: prefs.getBool(_habitMenusKey) ?? false,
      reachableActions: ReachableActions.values.where((mode) =>
          mode.name == prefs.getString(_reachKey)).firstOrNull ?? ReachableActions.standard,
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

  Future<void> setHighContrast(bool value) async {
    state = state.copyWith(highContrast: value);
    await _save(_contrastKey, value);
  }

  Future<void> setVisibleHabitMenus(bool value) async {
    state = state.copyWith(visibleHabitMenus: value);
    await _save(_habitMenusKey, value);
  }

  Future<void> setReachableActions(ReachableActions value) async {
    state = state.copyWith(reachableActions: value);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_reachKey, value.name);
    } catch (_) {
      // The current session still uses the selected preference.
    }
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

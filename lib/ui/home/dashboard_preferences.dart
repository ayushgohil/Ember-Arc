import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../data/providers.dart';

const dashboardPreferencesKey = 'dashboard_display';

enum DashboardLayout { grid, compact, detailed }
enum DashboardDensity { comfortable, compact }

/// Device-local presentation choices. Habit records and their persisted order
/// are deliberately independent of this state.
class DashboardPreferences {
  const DashboardPreferences({
    this.layout = DashboardLayout.grid,
    this.density = DashboardDensity.comfortable,
    this.showSummary = true,
    this.upNextOverride,
    this.collapseCompleted = false,
    this.pinnedIds = const {},
  });

  final DashboardLayout layout;
  final DashboardDensity density;
  final bool showSummary;

  /// A null choice shows Up Next only with rings, avoiding a duplicate
  /// checklist when first switching to either list layout.
  final bool? upNextOverride;
  final bool collapseCompleted;
  final Set<int> pinnedIds;

  bool get showUpNext => upNextOverride ?? layout == DashboardLayout.grid;

  DashboardPreferences copyWith({
    DashboardLayout? layout,
    DashboardDensity? density,
    bool? showSummary,
    bool? upNextOverride,
    bool? collapseCompleted,
    Set<int>? pinnedIds,
  }) => DashboardPreferences(
    layout: layout ?? this.layout,
    density: density ?? this.density,
    showSummary: showSummary ?? this.showSummary,
    upNextOverride: upNextOverride ?? this.upNextOverride,
    collapseCompleted: collapseCompleted ?? this.collapseCompleted,
    pinnedIds: pinnedIds == null ? this.pinnedIds : Set.unmodifiable(pinnedIds),
  );

  factory DashboardPreferences.decode(String? raw) {
    if (raw == null) return const DashboardPreferences();
    try {
      final value = jsonDecode(raw);
      if (value is! Map<String, dynamic>) return const DashboardPreferences();
      final ids = value['pinnedIds'];
      return DashboardPreferences(
        layout: DashboardLayout.values.where((v) => v.name == value['layout']).firstOrNull
            ?? DashboardLayout.grid,
        density: DashboardDensity.values.where((v) => v.name == value['density']).firstOrNull
            ?? DashboardDensity.comfortable,
        showSummary: value['showSummary'] != false,
        upNextOverride: value['showUpNext'] is bool ? value['showUpNext'] as bool : null,
        collapseCompleted: value['collapseCompleted'] == true,
        pinnedIds: ids is List
            ? Set.unmodifiable(ids.whereType<int>().where((id) => id > 0))
            : const {},
      );
    } catch (_) {
      return const DashboardPreferences();
    }
  }

  String encode() => jsonEncode({
    'layout': layout.name,
    'density': density.name,
    'showSummary': showSummary,
    'showUpNext': upNextOverride,
    'collapseCompleted': collapseCompleted,
    'pinnedIds': pinnedIds.toList(),
  });
}

Future<DashboardPreferences> loadDashboardPreferences() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    return DashboardPreferences.decode(prefs.getString(dashboardPreferencesKey));
  } catch (_) {
    return const DashboardPreferences();
  }
}

final initialDashboardPreferencesProvider = Provider<DashboardPreferences?>((ref) => null);

final dashboardPreferencesProvider =
    StateNotifierProvider<DashboardPreferencesController, DashboardPreferences>(
  (ref) => DashboardPreferencesController(ref.watch(initialDashboardPreferencesProvider)),
);

class DashboardPreferencesController extends StateNotifier<DashboardPreferences> {
  DashboardPreferencesController(DashboardPreferences? initial)
      : super(initial ?? const DashboardPreferences()) {
    // The real app loads before the first frame; independently mounted
    // screens and tests may load asynchronously instead.
    if (initial == null) _load();
  }

  bool _changed = false;
  Future<void> _writes = Future<void>.value();

  Future<void> _load() async {
    final saved = await loadDashboardPreferences();
    if (mounted && !_changed) state = saved;
  }

  Future<void> _set(DashboardPreferences next) {
    _changed = true;
    state = next;
    final encoded = next.encode();
    // Serialize writes so fast layout switches cannot persist an older state.
    _writes = _writes.then((_) async {
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(dashboardPreferencesKey, encoded);
      } catch (_) {
        // Keep the session usable when local preference storage fails.
      }
    });
    return _writes;
  }

  Future<void> selectLayout(DashboardLayout layout) => _set(state.copyWith(layout: layout));
  Future<void> selectDensity(DashboardDensity density) => _set(state.copyWith(density: density));
  Future<void> setSummary(bool show) => _set(state.copyWith(showSummary: show));
  Future<void> setUpNext(bool show) => _set(state.copyWith(upNextOverride: show));
  Future<void> setCollapseCompleted(bool collapse) => _set(state.copyWith(collapseCompleted: collapse));

  Future<void> togglePin(int id) {
    final pins = {...state.pinnedIds};
    if (!pins.remove(id)) pins.add(id);
    return _set(state.copyWith(pinnedIds: pins));
  }

  Future<void> removePin(int id) => state.pinnedIds.contains(id)
      ? _set(state.copyWith(pinnedIds: {...state.pinnedIds}..remove(id)))
      : Future<void>.value();

  /// Restore replaces the habit ID namespace, so old local pins must not
  /// become attached to unrelated imported habits.
  Future<void> clearPins() => _set(state.copyWith(pinnedIds: {}));

  Future<void> resetDisplay() => _set(DashboardPreferences(pinnedIds: state.pinnedIds));
}

/// Expansion belongs to the selected day, not saved preferences.
final completedDashboardExpandedProvider = StateProvider.autoDispose<bool>((ref) {
  ref.watch(todayProvider);
  ref.watch(dashboardPreferencesProvider.select((p) => p.collapseCompleted));
  return false;
});

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A saved Home display choice. Null means to use the default until the
/// person chooses a setting. Each toggle has its own preference key.
class HomeToggle extends StateNotifier<bool?> {
  final String _key;

  HomeToggle(this._key) : super(null) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final saved = prefs.getBool(_key);
      // A tap made while this was loading wins over the saved value.
      if (saved != null && mounted && state == null) state = saved;
    } catch (_) {}
  }

  Future<void> set(bool value) async {
    state = value;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_key, value);
    } catch (_) {}
  }
}

final upNextFoldProvider = StateNotifierProvider<HomeToggle, bool?>((ref) => HomeToggle('up_next_open'));
final groupRingsProvider = StateNotifierProvider<HomeToggle, bool?>((ref) => HomeToggle('group_rings'));

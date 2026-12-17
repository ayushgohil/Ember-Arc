import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart' show initializeDateFormatting;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'strings.dart';

const languageKey = 'app_language';
const supportedLocales = [Locale('en'), Locale('hi'), Locale('gu')];

AppLanguage deviceLanguage(List<Locale> locales) =>
    (locales.isEmpty ? null : AppLanguage.fromCode(locales.first.languageCode)) ?? AppLanguage.en;

void useLanguage(AppLanguage language) {
  // Headless engines do not load Flutter’s localization delegates.
  initializeDateFormatting();
  strings = language;
  Intl.defaultLocale = language.name;
}

/// Called at startup and in each headless Flutter engine. A missing or
/// unrecognized preference follows the device.
Future<AppLanguage?> loadLanguage() async {
  AppLanguage? choice;
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    choice = AppLanguage.fromCode(prefs.getString(languageKey));
  } catch (_) {
    // Locale selection also works when preferences are unavailable.
  }
  useLanguage(choice ?? deviceLanguage(PlatformDispatcher.instance.locales));
  return choice;
}

final initialLanguageProvider = Provider<AppLanguage?>((ref) => null);
final systemLanguageProvider = StateProvider<AppLanguage>(
  (ref) => deviceLanguage(PlatformDispatcher.instance.locales),
);
final languageProvider = StateNotifierProvider<LanguageController, AppLanguage?>(
  (ref) => LanguageController(ref.watch(initialLanguageProvider)),
);
final effectiveLanguageProvider = Provider<AppLanguage>(
  (ref) => ref.watch(languageProvider) ?? ref.watch(systemLanguageProvider),
);

class LanguageController extends StateNotifier<AppLanguage?> {
  LanguageController(AppLanguage? initial) : super(initial);

  Future<void> select(AppLanguage? language) async {
    state = language;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (language == null) {
        await prefs.remove(languageKey);
      } else {
        await prefs.setString(languageKey, language.name);
      }
    } catch (_) {
      // Keep the in-memory selection for this session.
    }
  }
}

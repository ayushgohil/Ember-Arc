import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'l10n/language.dart';
import 'data/database.dart';
import 'data/day_start.dart';
import 'data/reminder_data.dart';
import 'notifications/habit_notification_service.dart';
import 'security/app_lock.dart';
import 'theme/ember_theme.dart';
import 'theme/interaction_controller.dart';
import 'ui/about/privacy_policy_screen.dart';
import 'ui/home/dashboard_preferences.dart';
import 'ui/welcome/welcome_state.dart';
import 'l10n/strings.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadDayStart();
  final language = await loadLanguage();
  final locked = await loadAppLock();
  final welcomePending = await loadWelcomePending();
  final interactionPreferences = await loadInteractionPreferences();
  final dashboardPreferences = await loadDashboardPreferences();
  runApp(ProviderScope(
    overrides: [
      appLockInitialProvider.overrideWithValue(locked),
      initialLanguageProvider.overrideWithValue(language),
      initialWelcomePendingProvider.overrideWithValue(welcomePending),
      initialInteractionPreferencesProvider.overrideWithValue(interactionPreferences),
      initialDashboardPreferencesProvider.overrideWithValue(dashboardPreferences),
    ],
    child: const EmberApp(),
  ));
}

/// Android's periodic job runs this entry point without starting the UI.
@pragma('vm:entry-point')
Future<void> refreshEmberReminders() async {
  WidgetsFlutterBinding.ensureInitialized();
  var success = false;
  try {
    await loadDayStart();
    await loadLanguage();
    final db = AppDatabase();
    try {
      await HabitNotificationService.instance.renewReminders(
        await db.activeHabitsNow(), await db.protectionsNow(), await ReminderData.load(db, DateTime.now()),
      );
    } finally {
      await db.close();
    }
    success = true;
  } catch (error) {
    debugPrint('Ember reminder renewal: $error');
  } finally {
    await reminderRefreshChannel.invokeMethod<void>('finished', success);
  }
}

// Health Connect opens this public, read-only screen in a separate activity.
// No habit database or authenticated Home route is initialized here.
@pragma('vm:entry-point')
Future<void> showEmberPrivacyPolicy() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadLanguage();
  runApp(MaterialApp(
    title: 'Ember Arc',
    locale: Locale(strings.name),
    supportedLocales: supportedLocales,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    debugShowCheckedModeBanner: false,
    theme: emberTheme(),
    home: const PrivacyPolicyScreen(standalone: true),
  ));
}

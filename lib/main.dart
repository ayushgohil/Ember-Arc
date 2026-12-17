import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'l10n/language.dart';
import 'data/database.dart';
import 'data/day_start.dart';
import 'data/reminder_data.dart';
import 'notifications/habit_notification_service.dart';
import 'security/app_lock.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await loadDayStart();
  final language = await loadLanguage();
  final locked = await loadAppLock();
  runApp(ProviderScope(
    overrides: [
      appLockInitialProvider.overrideWithValue(locked),
      initialLanguageProvider.overrideWithValue(language),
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

import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';

enum SettingsTarget {
  appearance, themes, language, motion, day, dashboard, accessibility, reminders,
  backup, backupExport, backupRestore, csvExport, csvImport,
  privacy, lock, quickTile, automation, policy, about,
}

/// Stable keys identify the actual controls. Search only navigates; it never
/// toggles a preference, opens a file picker, or performs a destructive action.
class SettingsSearchItem {
  const SettingsSearchItem(
    this.id, this.target, this.title, this.subtitle, this.keywords, {this.paletteId}
  );
  final String id;
  final SettingsTarget target;
  final String title;
  final String subtitle;
  final String keywords;
  final String? paletteId;
}

List<SettingsSearchItem> settingsSearchCatalog(AppLanguage l) => [
  SettingsSearchItem('appearance', SettingsTarget.appearance, l.lookAndDay,
      l.settingsPersonalize, 'appearance look design personalization customise customize'),
  SettingsSearchItem('themes', SettingsTarget.themes, l.settingsThemes,
      l.lookAndDay, 'theme themes color colour palette dark light amoled mode ${l.matchMyPhone} ${l.dark} ${l.light}'),
  SettingsSearchItem('language', SettingsTarget.language, l.language,
      l.lookAndDay, 'language locale English Hindi Gujarati हिंदी हिन्दी ગુજરાતી ${l.followPhone}'),
  SettingsSearchItem('motion', SettingsTarget.motion, l.motionAndFeedback,
      l.lookAndDay, 'motion animation animations accessibility reduce motion haptic haptics vibration feedback ${l.reduceMotion} ${l.hapticFeedback}'),
  SettingsSearchItem('accessibility', SettingsTarget.accessibility, l.accessibilityControls,
      l.settingsPersonalize, 'accessibility high contrast text touch target talkback one handed left right menu details gesture '
          '${l.higherContrast} ${l.reachableActions} ${l.reachLeft} ${l.reachRight} ${l.visibleHabitMenus}'),
  SettingsSearchItem('day', SettingsTarget.day, l.dayStartsAt,
      l.lookAndDay, 'day start morning midnight schedule reset time ${l.midnight}'),
  SettingsSearchItem('dashboard', SettingsTarget.dashboard, l.dashboardCustomize,
      l.settingsPersonalize, 'dashboard home ring grid layout checklist cards dense density pin completed collapse up next summary '
          '${l.dashboardRingGrid} ${l.dashboardCompactList} ${l.dashboardDetailedCards} ${l.dashboardDensity} '
          '${l.dashboardShowSummary} ${l.dashboardShowUpNext} ${l.dashboardCollapseCompleted} ${l.dashboardPinned}'),
  SettingsSearchItem('reminders', SettingsTarget.reminders, l.reminderCenter,
      l.settingsDataPrivacy, 'reminder reminders notification notifications alarm schedule ${l.reminders}'),
  SettingsSearchItem('backup', SettingsTarget.backup, l.backUpRestore,
      l.settingsDataPrivacy, 'backup back up restore data files'),
  SettingsSearchItem('backup-export', SettingsTarget.backupExport, l.backUpNow,
      l.backUpRestore, 'backup back up export json save local file data'),
  SettingsSearchItem('backup-restore', SettingsTarget.backupRestore, l.restoreFromABackup,
      l.backUpRestore, 'backup restore import json recover local file'),
  SettingsSearchItem('csv-export', SettingsTarget.csvExport, l.exportHistoryAsCsv,
      l.backUpRestore, 'csv export history spreadsheet'),
  SettingsSearchItem('csv-import', SettingsTarget.csvImport, l.importHistoryFromCsv,
      l.backUpRestore, 'csv import history spreadsheet'),
  SettingsSearchItem('privacy', SettingsTarget.privacy, l.privacyAutomation,
      l.settingsDataPrivacy, 'privacy security automation permissions'),
  SettingsSearchItem('lock', SettingsTarget.lock, l.appLock,
      l.privacyAutomation, 'app lock biometric fingerprint pin password authenticate security ${l.askBeforeOpeningEmber}'),
  SettingsSearchItem('quick-tile', SettingsTarget.quickTile, l.quickSettingsTile,
      l.privacyAutomation, 'quick settings tile notification shade android shortcut'),
  SettingsSearchItem('automation', SettingsTarget.automation, l.automationAdvanced,
      l.privacyAutomation, 'automation tasker macrodroid intent log complete start stop'),
  SettingsSearchItem('policy', SettingsTarget.policy, l.privacyPolicy,
      l.settingsDataPrivacy, 'privacy policy data health connect permissions'),
  SettingsSearchItem('about', SettingsTarget.about, l.aboutEmber,
      l.settingsHelp, 'about version installed app info'),
  SettingsSearchItem('source', SettingsTarget.about, l.sourceCode,
      l.aboutEmber, 'source github repository GPL open source'),
  SettingsSearchItem('report', SettingsTarget.about, l.reportProblem,
      l.aboutEmber, 'bug report help issue feedback'),
  SettingsSearchItem('licenses', SettingsTarget.about, l.openSourceLicenses,
      l.aboutEmber, 'licenses licence legal GPL open source'),
  for (final p in emberPalettes)
    SettingsSearchItem('palette-${p.id}', SettingsTarget.themes,
        l.paletteName(p.id, p.name), l.settingsThemes,
        '${p.name} ${p.id} ${p.dark ? l.dark : l.light}',
        paletteId: p.id),
];

/// Every token must match, ignoring case and extra whitespace. Titles rank
/// before aliases; localized titles and familiar English terms both work.
List<SettingsSearchItem> searchSettings(AppLanguage language, String query) {
  final normalized = query.trim().toLowerCase();
  if (normalized.isEmpty) return const [];
  final words = normalized.split(RegExp(r'\s+'));
  final matches = settingsSearchCatalog(language).where((item) {
    final haystack = '${item.title} ${item.keywords}'.toLowerCase();
    return words.every(haystack.contains);
  }).toList();
  int rank(SettingsSearchItem item) {
    final title = item.title.toLowerCase();
    if (title == normalized) return 0;
    if (title.startsWith(normalized)) return 1;
    if (words.every(title.contains)) return 2;
    return 3;
  }
  // Preserve catalogue order for equal relevance.
  final ranked = matches.indexed.toList()
    ..sort((a, b) {
      final comparison = rank(a.$2).compareTo(rank(b.$2));
      return comparison != 0 ? comparison : a.$1.compareTo(b.$1);
    });
  return ranked.map((pair) => pair.$2).toList();
}

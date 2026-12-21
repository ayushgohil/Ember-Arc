import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../l10n/strings.dart';
import '../../security/app_lock.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../../theme/theme_controller.dart';
import '../about/about_screen.dart';
import '../about/privacy_policy_screen.dart';
import '../appearance/appearance_sheet.dart';
import '../backup/backup_screen.dart';
import '../common/ember_surface.dart';
import '../home/dashboard_customize_sheet.dart';
import '../home/dashboard_preferences.dart';
import '../privacy/privacy_screen.dart';
import '../reminders/reminder_center_screen.dart';
import 'settings_search.dart';
import 'accessibility_screen.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _clear() {
    _search.clear();
    setState(() => _query = '');
  }

  void _open(SettingsTarget target, {String? paletteId}) {
    FocusScope.of(context).unfocus();
    void push(Widget screen) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );
    switch (target) {
      case SettingsTarget.appearance:
        showAppearanceSheet(context);
      case SettingsTarget.themes:
        showAppearanceSheet(context, section: AppearanceSection.themes, initialPaletteId: paletteId);
      case SettingsTarget.language:
        showAppearanceSheet(context, section: AppearanceSection.language);
      case SettingsTarget.motion:
        showAppearanceSheet(context, section: AppearanceSection.motion);
      case SettingsTarget.day:
        showAppearanceSheet(context, section: AppearanceSection.day);
      case SettingsTarget.dashboard:
        showDashboardCustomizeSheet(context);
      case SettingsTarget.accessibility:
        push(const AccessibilityScreen());
      case SettingsTarget.reminders:
        push(const ReminderCenterScreen());
      case SettingsTarget.backup:
        push(const BackupScreen());
      case SettingsTarget.backupExport:
        push(const BackupScreen(focus: BackupFocus.exportBackup));
      case SettingsTarget.backupRestore:
        push(const BackupScreen(focus: BackupFocus.restore));
      case SettingsTarget.csvExport:
        push(const BackupScreen(focus: BackupFocus.exportCsv));
      case SettingsTarget.csvImport:
        push(const BackupScreen(focus: BackupFocus.importCsv));
      case SettingsTarget.privacy:
        push(const PrivacyScreen());
      case SettingsTarget.lock:
        push(const PrivacyScreen(focus: PrivacyFocus.lock));
      case SettingsTarget.quickTile:
        push(const PrivacyScreen(focus: PrivacyFocus.tile));
      case SettingsTarget.automation:
        push(const PrivacyScreen(focus: PrivacyFocus.automation));
      case SettingsTarget.policy:
        push(const PrivacyPolicyScreen());
      case SettingsTarget.about:
        push(const AboutScreen());
    }
  }

  IconData _icon(SettingsTarget target) => switch (target) {
    SettingsTarget.appearance || SettingsTarget.themes => Icons.palette_outlined,
    SettingsTarget.language => Icons.translate_rounded,
    SettingsTarget.motion => Icons.vibration_rounded,
    SettingsTarget.day => Icons.schedule_rounded,
    SettingsTarget.dashboard => Icons.dashboard_outlined,
    SettingsTarget.reminders => Icons.notifications_outlined,
    SettingsTarget.accessibility => Icons.accessibility_new_rounded,
    SettingsTarget.backup || SettingsTarget.backupExport => Icons.save_alt_rounded,
    SettingsTarget.backupRestore => Icons.restore_rounded,
    SettingsTarget.csvExport || SettingsTarget.csvImport => Icons.table_chart_outlined,
    SettingsTarget.privacy || SettingsTarget.lock => Icons.lock_outline_rounded,
    SettingsTarget.quickTile => Icons.flash_on_rounded,
    SettingsTarget.automation => Icons.bolt_rounded,
    SettingsTarget.policy => Icons.privacy_tip_outlined,
    SettingsTarget.about => Icons.info_outline_rounded,
  };

  Widget _tile({
    required String id, required SettingsTarget target,
    required String title, required String subtitle, String? paletteId,
  }) => ListTile(
    key: Key(id),
    contentPadding: const EdgeInsets.symmetric(horizontal: EmberSpace.md, vertical: EmberSpace.xs),
    leading: Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: EmberColors.roles.primaryContainer,
        borderRadius: EmberRadius.controlBorder,
      ),
      child: Icon(_icon(target), size: 22, color: EmberColors.accentText),
    ),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
    subtitle: Text(subtitle, style: TextStyle(color: EmberColors.textMuted)),
    trailing: const Icon(Icons.chevron_right_rounded),
    onTap: () => _open(target, paletteId: paletteId),
  );

  Widget _group(BuildContext context, String title, List<Widget> children) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(left: EmberSpace.xs, bottom: EmberSpace.sm),
        child: Text(title, style: Theme.of(context).textTheme.titleSmall?.copyWith(
          color: EmberColors.textMuted, fontWeight: FontWeight.w700,
        )),
      ),
      EmberSurface(
        padding: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) Divider(height: 1, indent: 64, color: EmberColors.roles.divider),
            children[i],
          ],
        ]),
      ),
      const SizedBox(height: EmberSpace.lg),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final palette = ref.watch(activePaletteProvider);
    final auto = ref.watch(autoThemeProvider);
    final layout = ref.watch(dashboardPreferencesProvider);
    final language = ref.watch(languageProvider);
    final lock = ref.watch(appLockProvider);
    final results = searchSettings(strings, _query);
    final searching = _query.trim().isNotEmpty;
    final themeName = strings.paletteName(palette.id, palette.name);
    final themeSummary = auto.enabled ? '${strings.matchMyPhone} · $themeName' : themeName;
    final languageSummary = language?.nativeName ?? strings.followPhone;
    final layoutName = switch (layout.layout) {
      DashboardLayout.grid => strings.dashboardRingGrid,
      DashboardLayout.compact => strings.dashboardCompactList,
      DashboardLayout.detailed => strings.dashboardDetailedCards,
    };
    final density = layout.density == DashboardDensity.compact
        ? strings.dashboardCompactDensity : strings.dashboardComfortable;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(strings.navigationSettings),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                EmberSpace.page, EmberSpace.xs, EmberSpace.page, EmberSpace.md,
              ),
              child: TextField(
                key: const Key('settings-search'),
                controller: _search,
                textInputAction: TextInputAction.search,
                onChanged: (value) => setState(() => _query = value),
                decoration: InputDecoration(
                  hintText: strings.settingsSearch,
                  prefixIcon: const Icon(Icons.search_rounded),
                  suffixIcon: searching ? IconButton(
                    key: const Key('settings-search-clear'),
                    tooltip: strings.settingsClearSearch,
                    onPressed: _clear,
                    icon: const Icon(Icons.close_rounded),
                  ) : null,
                ),
              ),
            ),
            Expanded(
              child: searching
                  ? results.isEmpty
                      ? Center(
                          child: Padding(
                            padding: EmberSpace.pagePadding,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.search_off_rounded, size: 40, color: EmberColors.textMuted),
                                const SizedBox(height: EmberSpace.md),
                                Text(strings.settingsNoResults, textAlign: TextAlign.center),
                                TextButton(onPressed: _clear, child: Text(strings.settingsClearSearch)),
                              ],
                            ),
                          ),
                        )
                      : ListView.separated(
                          key: const PageStorageKey('settings-results-scroll'),
                          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                          padding: EmberSpace.pagePadding,
                          itemCount: results.length,
                          separatorBuilder: (_, __) => const SizedBox(height: EmberSpace.sm),
                          itemBuilder: (_, i) {
                            final result = results[i];
                            return EmberSurface(
                              padding: EdgeInsets.zero,
                              clipBehavior: Clip.antiAlias,
                              child: _tile(
                                id: 'settings-result-${result.id}',
                                target: result.target,
                                title: result.title,
                                subtitle: result.subtitle,
                                paletteId: result.paletteId,
                              ),
                            );
                          },
                        )
                  : ListView(
                      key: const PageStorageKey('settings-scroll'),
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: EmberSpace.pagePadding,
                      children: [
                        _group(context, strings.settingsPersonalize, [
                          _tile(id: 'appearance-button', target: SettingsTarget.appearance,
                              title: strings.lookAndDay, subtitle: '$themeSummary · $languageSummary\n${strings.navigationAppearanceHint}'),
                          _tile(id: 'settings-dashboard', target: SettingsTarget.dashboard,
                              title: strings.dashboardCustomize, subtitle: '$layoutName · $density'),
                          _tile(id: 'settings-accessibility', target: SettingsTarget.accessibility,
                              title: strings.accessibilityControls, subtitle: strings.accessibilityControlsHint),
                        ]),
                        _group(context, strings.settingsDataPrivacy, [
                          _tile(id: 'settings-backup', target: SettingsTarget.backup,
                              title: strings.backUpRestore, subtitle: strings.navigationBackupHint),
                          _tile(id: 'settings-privacy', target: SettingsTarget.privacy,
                              title: strings.privacyAutomation, subtitle: lock
                                  ? '${strings.settingsLockEnabled}\n${strings.navigationPrivacyHint}'
                                  : strings.navigationPrivacyHint),
                          _tile(id: 'settings-reminders', target: SettingsTarget.reminders,
                              title: strings.reminderCenter, subtitle: strings.reminderCenterHint),
                        ]),
                        _group(context, strings.settingsHelp, [
                          _tile(id: 'settings-about', target: SettingsTarget.about,
                              title: strings.aboutEmber, subtitle: strings.navigationAboutHint),
                        ]),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

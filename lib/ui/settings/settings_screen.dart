import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../about/about_screen.dart';
import '../appearance/appearance_sheet.dart';
import '../backup/backup_screen.dart';
import '../common/ember_surface.dart';
import '../privacy/privacy_screen.dart';

/// A compact entry point to the existing settings flows. The controls remain
/// in their original screens until the dedicated settings redesign.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    void open(Widget screen) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => screen),
    );

    Widget item({
      required Key key,
      required IconData icon,
      required String title,
      required String subtitle,
      required VoidCallback onTap,
    }) => EmberSurface(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: key,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: EmberSpace.lg, vertical: EmberSpace.sm,
        ),
        leading: Icon(icon, color: EmberColors.accentText),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: Text(strings.navigationSettings),
      ),
      body: ListView(
        key: const PageStorageKey('settings-scroll'),
        padding: EmberSpace.pagePadding,
        children: [
          item(
            key: const Key('appearance-button'),
            icon: Icons.palette_outlined,
            title: strings.lookAndDay,
            subtitle: strings.navigationAppearanceHint,
            onTap: () => showAppearanceSheet(context),
          ),
          const SizedBox(height: EmberSpace.md),
          item(
            key: const Key('settings-backup'),
            icon: Icons.save_alt_rounded,
            title: strings.backUpRestore,
            subtitle: strings.navigationBackupHint,
            onTap: () => open(const BackupScreen()),
          ),
          const SizedBox(height: EmberSpace.md),
          item(
            key: const Key('settings-privacy'),
            icon: Icons.lock_outline_rounded,
            title: strings.privacyAutomation,
            subtitle: strings.navigationPrivacyHint,
            onTap: () => open(const PrivacyScreen()),
          ),
          const SizedBox(height: EmberSpace.md),
          item(
            key: const Key('settings-about'),
            icon: Icons.info_outline_rounded,
            title: strings.aboutEmber,
            subtitle: strings.navigationAboutHint,
            onTap: () => open(const AboutScreen()),
          ),
        ],
      ),
    );
  }
}

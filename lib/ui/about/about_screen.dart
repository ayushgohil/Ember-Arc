import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../common/open_link.dart';
import 'privacy_policy_screen.dart';

const emberRepository = 'https://github.com/ayushgohil/Habit-Tracker-APP';
const appInfoChannel = MethodChannel('com.nextlyr.ember/app_info');

/// Read the installed APK version so releases and CI build numbers stay in
/// sync with Android, including builds that override pubspec.yaml.
final installedVersionProvider = FutureProvider.autoDispose<String?>((ref) async {
  try {
    return await appInfoChannel.invokeMethod<String>('version');
  } catch (_) {
    return null;
  }
});

class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  Future<void> _open(BuildContext context, String url) async {
    if (!await linkOpener.open(url) && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(strings.couldNotOpenThatLink)),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final version = ref.watch(installedVersionProvider);
    return Scaffold(
      appBar: AppBar(title: Text(strings.aboutEmber)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          children: [
            Center(
              child: Image.asset(
                'assets/branding/ember_arc_basic_dark.png',
                key: const Key('about-logo'),
                width: 72,
                height: 72,
                excludeFromSemantics: true,
              ),
            ),
            const SizedBox(height: 8),
            Text('Ember Arc', textAlign: TextAlign.center, style: text.headlineSmall),
            Text(
              version.when(
                data: (value) => value == null ? strings.versionUnavailable : strings.installedVersion(value),
                loading: () => strings.loadingVersion,
                error: (_, __) => strings.versionUnavailable,
              ),
              key: const Key('installed-version'),
              textAlign: TextAlign.center,
              style: text.bodyMedium?.copyWith(color: EmberColors.textMuted),
            ),
            const SizedBox(height: 18),
            Text(strings.aboutDescription, textAlign: TextAlign.center, style: text.bodyLarge),
            const SizedBox(height: 24),
            ListTile(
              key: const Key('about-privacy'),
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(strings.privacyPolicy),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()),
              ),
            ),
            ListTile(
              key: const Key('about-source'),
              leading: const Icon(Icons.code_rounded),
              title: Text(strings.sourceCode),
              subtitle: const Text('GPL-3.0'),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => _open(context, emberRepository),
            ),
            ListTile(
              key: const Key('about-issues'),
              leading: const Icon(Icons.bug_report_outlined),
              title: Text(strings.reportProblem),
              subtitle: Text(strings.reportProblemHint),
              trailing: const Icon(Icons.open_in_new_rounded),
              onTap: () => _open(context, '$emberRepository/issues'),
            ),
            ListTile(
              leading: const Icon(Icons.description_outlined),
              title: Text(strings.openSourceLicenses),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => showLicensePage(context: context, applicationName: 'Ember Arc'),
            ),
          ],
        ),
      ),
    );
  }
}

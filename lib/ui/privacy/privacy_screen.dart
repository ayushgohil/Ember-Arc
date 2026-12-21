import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../security/app_lock.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_surface.dart';
import '../../theme/ember_design.dart';
import '../about/privacy_policy_screen.dart';

/// The Android package Ember's automation actions are named after.
const automationPackage = 'com.nextlyr.ember';

List<(String, String)> get automationActions => [
  ('LOG', strings.logActionHint),
  ('COMPLETE', strings.completeActionHint),
  ('START', strings.startActionHint),
  ('STOP', strings.stopActionHint),
];

enum PrivacyFocus { all, lock, tile, automation }

class PrivacyScreen extends ConsumerWidget {
  const PrivacyScreen({super.key, this.focus = PrivacyFocus.all});
  final PrivacyFocus focus;

  bool _show(PrivacyFocus section) => focus == PrivacyFocus.all || focus == section;

  Future<void> _toggleLock(BuildContext context, WidgetRef ref, bool on) async {
    final messenger = ScaffoldMessenger.of(context);
    final auth = ref.read(lockAuthenticatorProvider);
    if (on && !await auth.isAvailable()) {
      messenger.showSnackBar(SnackBar(
        content: Text(strings.screenLockRequired),
      ));
      return;
    }
    // Turning it on or off both need the owner, so nobody else can change it.
    if (!await auth.authenticate(on ? strings.turnOnTheEmberLock : strings.turnOffTheEmberLock)) return;
    await ref.read(appLockProvider.notifier).set(on);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final muted = text.bodyMedium?.copyWith(color: EmberColors.textMuted);
    final locked = ref.watch(appLockProvider);
    return Scaffold(
      appBar: AppBar(title: Text(strings.privacyAutomation)),
      body: ListView(
        padding: EmberSpace.pagePadding,
        children: [
          if (focus == PrivacyFocus.all) ...[
            ListTile(
              key: const Key('privacy-policy-open'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(strings.privacyPolicy),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_show(PrivacyFocus.lock)) ...[
            Text(strings.appLock, style: text.titleMedium),
            SwitchListTile(
              key: const Key('app-lock-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.askBeforeOpeningEmber),
              subtitle: Text(strings.unlockHint),
              value: locked,
              onChanged: (on) => _toggleLock(context, ref, on),
            ),
            const SizedBox(height: 20),
          ],
          if (_show(PrivacyFocus.tile)) ...[
            Text(strings.quickSettingsTile, style: text.titleMedium),
            const SizedBox(height: 4),
            Text(
              strings.tileInstructions,
              style: muted,
            ),
            const SizedBox(height: 20),
          ],
          if (_show(PrivacyFocus.automation))
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              key: const Key('automation-section'),
              initiallyExpanded: focus == PrivacyFocus.automation,
              tilePadding: EdgeInsets.zero,
              childrenPadding: EdgeInsets.zero,
              shape: const Border(),
              collapsedShape: const Border(),
              title: Text(strings.automationAdvanced, style: text.titleMedium),
              subtitle: Text(strings.automationHint, style: muted),
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    strings.automationInstructions,
                    style: muted,
                  ),
                ),
                const SizedBox(height: 8),
                for (final (name, what) in automationActions)
                  Padding(
                    padding: const EdgeInsets.only(bottom: EmberSpace.sm),
                    child: EmberSurface(
                      padding: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        key: Key('action-$name'),
                        title: Text('$automationPackage.action.$name', style: const TextStyle(fontSize: 13)),
                        subtitle: Text(what),
                        trailing: const Icon(Icons.copy_rounded, size: 18),
                        onTap: () async {
                          await Clipboard.setData(ClipboardData(text: '$automationPackage.action.$name'));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(strings.copied)));
                          }
                        },
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

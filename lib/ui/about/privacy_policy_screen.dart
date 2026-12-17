import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';

/// Also used by the Health Connect permission rationale activity. This is
/// public information and never reads the habit database or requests access.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key, this.standalone = false});
  final bool standalone;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.privacyPolicy),
        leading: standalone
            ? IconButton(
                tooltip: strings.close,
                icon: const Icon(Icons.close_rounded),
                onPressed: () => SystemNavigator.pop(),
              )
            : null,
      ),
      body: SafeArea(
        child: ListView(
          key: const Key('privacy-policy-content'),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(strings.policyIntro, style: text.titleMedium),
            const SizedBox(height: 12),
            for (final (title, description) in [
              (strings.policyLocalTitle, strings.policyLocal),
              (strings.policyHealthTitle, strings.policyHealth),
              (strings.policyExportTitle, strings.policyExport),
              (strings.policyDeviceTitle, strings.policyDevice),
              (strings.policyDeleteTitle, strings.policyDelete),
              (strings.policyContactTitle, strings.policyContact),
            ]) ...[
              const SizedBox(height: 16),
              Text(title, style: text.titleMedium),
              const SizedBox(height: 5),
              Text(description, style: text.bodyMedium?.copyWith(color: EmberColors.textMuted)),
            ],
            const SizedBox(height: 16),
            const SelectableText('github.com/ayushgohil/Habit-Tracker-APP/issues'),
          ],
        ),
      ),
    );
  }
}

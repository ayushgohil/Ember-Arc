import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../about/privacy_policy_screen.dart';
import '../add_habit/add_habit_screen.dart';
import '../appearance/language_choices.dart';
import '../backup/backup_screen.dart';
import '../common/loading_state.dart';
import '../home/home_screen.dart';
import 'welcome_state.dart';

/// Welcome replaces only the initial home route, so the usual navigator and
/// app lock continue to apply to every other screen.
class WelcomeGate extends ConsumerWidget {
  const WelcomeGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(welcomePendingProvider)) return const HomeScreen();
    return ref.watch(welcomeNeededProvider).when(
      loading: () => const Scaffold(body: LoadingState()),
      error: (_, __) => const HomeScreen(),
      data: (needed) => needed ? const WelcomeScreen() : const HomeScreen(),
    );
  }
}

class WelcomeScreen extends ConsumerWidget {
  const WelcomeScreen({super.key});

  void _finish(BuildContext context, WidgetRef ref, [Widget? destination]) {
    final navigator = Navigator.of(context);
    ref.read(welcomePendingProvider.notifier).dismiss();
    if (destination != null) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => destination));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      key: const Key('welcome-screen'),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              shrinkWrap: true,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: EmberColors.surface,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(Icons.local_fire_department_rounded, size: 36, color: EmberColors.ember),
                  ),
                ),
                const SizedBox(height: 16),
                Text(strings.welcomeToEmber, style: text.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
                const SizedBox(height: 18),
                const LanguageChoices(),
                const SizedBox(height: 14),
                Text(strings.welcomeIntro, style: text.bodyLarge?.copyWith(color: EmberColors.textMuted)),
                const SizedBox(height: 12),
                _Tip(icon: Icons.check_circle_outline_rounded, title: strings.welcomeLog, description: strings.welcomeLogInfo),
                _Tip(icon: Icons.local_fire_department_rounded, title: strings.welcomeStreaks, description: strings.welcomeStreaksInfo),
                _Tip(icon: Icons.notifications_none_rounded, title: strings.welcomeReminders, description: strings.welcomeRemindersInfo),
                const SizedBox(height: 18),
                FilledButton(
                  key: const Key('welcome-create'),
                  onPressed: () => _finish(context, ref, const AddHabitScreen()),
                  child: Text(strings.createFirstHabit, textAlign: TextAlign.center),
                ),
                OutlinedButton(
                  key: const Key('welcome-restore'),
                  onPressed: () => _finish(context, ref, const BackupScreen()),
                  child: Text(strings.restoreFromABackup, textAlign: TextAlign.center),
                ),
                TextButton(
                  key: const Key('welcome-skip'),
                  onPressed: () => _finish(context, ref),
                  child: Text(strings.skipWelcome),
                ),
                TextButton(
                  key: const Key('welcome-privacy'),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()),
                  ),
                  child: Text(strings.privacyPolicy),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tip extends StatelessWidget {
  const _Tip({required this.icon, required this.title, required this.description});
  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: EmberColors.glow, size: 25),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: text.titleSmall),
                const SizedBox(height: 3),
                Text(description, style: text.bodyMedium?.copyWith(color: EmberColors.textMuted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/habit_icons.dart';
import '../../core/habit_templates.dart';
import '../../core/streak.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import '../about/privacy_policy_screen.dart';
import '../add_habit/add_habit_screen.dart';
import '../appearance/language_choices.dart';
import '../backup/backup_screen.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../common/loading_state.dart';
import '../navigation/main_navigation_shell.dart';
import 'welcome_demo.dart';
import 'welcome_state.dart';

/// Welcome replaces only the initial home route, so the usual navigator and
/// app lock continue to apply to every other screen.
class WelcomeGate extends ConsumerWidget {
  const WelcomeGate({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(welcomePendingProvider)) return const MainNavigationShell();
    return ref.watch(welcomeNeededProvider).when(
      loading: () => const Scaffold(body: LoadingState()),
      error: (_, __) => const MainNavigationShell(),
      data: (needed) => needed ? const WelcomeScreen() : const MainNavigationShell(),
    );
  }
}

class WelcomeScreen extends ConsumerStatefulWidget {
  const WelcomeScreen({super.key});

  @override
  ConsumerState<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends ConsumerState<WelcomeScreen> {
  static const _steps = 3;
  int _step = 0;
  bool _forward = true;
  bool _demoDone = false;
  bool _leaving = false;

  void _goTo(int step) {
    if (_leaving || step < 0 || step >= _steps || step == _step) return;
    setState(() {
      _forward = step > _step;
      _step = step;
    });
  }

  void _finish([Widget? destination]) {
    if (_leaving) return;
    _leaving = true;
    final navigator = Navigator.of(context);
    // Dismiss the gate synchronously; persistence remains best-effort as
    // before. Capture the navigator before the welcome widget is removed.
    unawaited(ref.read(welcomePendingProvider.notifier).dismiss());
    if (destination != null) {
      navigator.push(MaterialPageRoute<void>(builder: (_) => destination));
    }
  }

  void _toggleDemo() {
    if (_leaving) return;
    setState(() => _demoDone = !_demoDone);
    unawaited(EmberHaptics.selection(context));
  }

  @override
  Widget build(BuildContext context) {
    final step = _step;
    final reduced = EmberMotion.reduced(context);
    return PopScope(
      canPop: step == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && step > 0) _goTo(step - 1);
      },
      child: Scaffold(
        key: const Key('welcome-screen'),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: AnimatedSwitcher(
                duration: reduced ? Duration.zero : EmberMotion.emphasis,
                switchInCurve: EmberMotion.curve,
                switchOutCurve: EmberMotion.curve,
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: Offset(_forward ? .045 : -.045, 0),
                      end: Offset.zero,
                    ).animate(animation),
                    child: child,
                  ),
                ),
                // Only the incoming page is interactive while fading the old
                // one out. This also prevents duplicate screen-reader actions.
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [
                    for (final child in previous)
                      IgnorePointer(child: ExcludeSemantics(child: child)),
                    if (current != null) current,
                  ],
                ),
                // A new page starts at the top; all controls remain reachable
                // through scrolling on short screens or at large text sizes.
                child: ListView(
                  key: ValueKey('welcome-step-$step'),
                  primary: false,
                  padding: const EdgeInsets.all(EmberSpace.xl),
                  children: [
                    _StepHeader(
                      step: step,
                      count: _steps,
                      onBack: step > 0 ? () => _goTo(step - 1) : null,
                      onSkip: () => _finish(),
                    ),
                    const SizedBox(height: EmberSpace.xl),
                    ...(switch (step) {
                      0 => _intro(context),
                      1 => _demo(),
                      _ => _starters(),
                    }),
                    const SizedBox(height: EmberSpace.xl),
                    if (step < _steps - 1)
                      FilledButton(
                        key: const Key('welcome-next'),
                        onPressed: () => _goTo(step + 1),
                        child: Text(strings.continueLabel, textAlign: TextAlign.center),
                      ),
                    if (step == 0)
                      TextButton(
                        key: const Key('welcome-create'),
                        onPressed: () => _finish(const AddHabitScreen()),
                        child: Text(strings.createFirstHabit, textAlign: TextAlign.center),
                      ),
                    const SizedBox(height: EmberSpace.sm),
                    OutlinedButton(
                      key: const Key('welcome-restore'),
                      onPressed: () => _finish(const BackupScreen()),
                      child: Text(strings.restoreFromABackup, textAlign: TextAlign.center),
                    ),
                    TextButton(
                      key: const Key('welcome-privacy'),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()),
                      ),
                      child: Text(strings.privacyPolicy, textAlign: TextAlign.center),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _intro(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return [
      Container(
        padding: const EdgeInsets.all(EmberSpace.xl),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.alphaBlend(colors.primary.withValues(alpha: .12), colors.surface),
              colors.surface,
            ],
          ),
          borderRadius: EmberRadius.cardBorder,
          border: Border.all(color: colors.outlineVariant),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Image.asset(
              'assets/branding/ember_arc_basic_dark.png',
              key: const Key('welcome-logo'),
              width: 84,
              height: 84,
              excludeFromSemantics: true,
            ),
            const SizedBox(height: EmberSpace.lg),
            Text(strings.welcomeToEmber, style: theme.textTheme.headlineMedium),
            const SizedBox(height: EmberSpace.sm),
            Text(strings.welcomeIntro, style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
      const SizedBox(height: EmberSpace.lg),
      const LanguageChoices(),
      const SizedBox(height: EmberSpace.lg),
      EmberSurface(
        child: _Tip(
          icon: Icons.lock_outline_rounded,
          title: strings.welcomePrivateTitle,
          description: strings.welcomePrivateInfo,
        ),
      ),
    ];
  }

  List<Widget> _demo() => [
    _Heading(title: strings.welcomeDemoTitle, description: strings.welcomeDemoInfo),
    const SizedBox(height: EmberSpace.lg),
    WelcomeDemo(done: _demoDone, onTap: _toggleDemo),
    const SizedBox(height: EmberSpace.lg),
    EmberSurface(
      child: Column(
        children: [
          _Tip(icon: Icons.touch_app_outlined, title: strings.welcomeLog, description: strings.welcomeLogInfo),
          const SizedBox(height: EmberSpace.md),
          _Tip(icon: Icons.local_fire_department_rounded, title: strings.welcomeStreaks, description: strings.welcomeStreaksInfo),
          const SizedBox(height: EmberSpace.md),
          _Tip(icon: Icons.notifications_none_rounded, title: strings.welcomeReminders, description: strings.welcomeRemindersInfo),
        ],
      ),
    ),
  ];

  List<Widget> _starters() {
    // Reuse the localized editor's catalog. These four are manual habits:
    // selecting one never requests Health Connect or other permissions.
    final catalog = habitTemplates;
    final templates = [
      for (final id in ['read', 'stretch', 'journal', 'tidy'])
        catalog.firstWhere((template) => template.id == id),
    ];
    return [
      _Heading(title: strings.welcomeStarterTitle, description: strings.welcomeStarterInfo),
      const SizedBox(height: EmberSpace.lg),
      for (final template in templates) ...[
        _StarterCard(
          template: template,
          onTap: () => _finish(AddHabitScreen(initialTemplate: template)),
        ),
        const SizedBox(height: EmberSpace.sm),
      ],
      const SizedBox(height: EmberSpace.md),
      FilledButton(
        key: const Key('welcome-create'),
        onPressed: () => _finish(const AddHabitScreen()),
        child: Text(strings.welcomeCustomHabit, textAlign: TextAlign.center),
      ),
    ];
  }
}

class _StepHeader extends StatelessWidget {
  const _StepHeader({
    required this.step,
    required this.count,
    required this.onBack,
    required this.onSkip,
  });

  final int step;
  final int count;
  final VoidCallback? onBack;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: EmberSpace.sm,
          runSpacing: EmberSpace.xs,
          children: [
            if (onBack != null)
              TextButton.icon(
                key: const Key('welcome-back'),
                onPressed: onBack,
                icon: const Icon(Icons.arrow_back_rounded),
                label: Text(strings.back),
              ),
            Text(
              strings.welcomeStep(step + 1, count),
              style: theme.textTheme.labelLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
            TextButton(
              key: const Key('welcome-skip'),
              onPressed: onSkip,
              child: Text(strings.skipWelcome),
            ),
          ],
        ),
        const SizedBox(height: EmberSpace.sm),
        TweenAnimationBuilder<double>(
          key: ValueKey(EmberMotion.reduced(context)),
          tween: Tween<double>(end: (step + 1) / count),
          duration: EmberMotion.duration(context, EmberMotion.standard),
          curve: EmberMotion.curve,
          builder: (_, value, __) => LinearProgressIndicator(
            key: const Key('welcome-progress'),
            value: value,
            minHeight: 5,
            borderRadius: BorderRadius.circular(EmberRadius.small),
            semanticsLabel: strings.welcomeStep(step + 1, count),
            backgroundColor: theme.colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.description});
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.headlineMedium),
        const SizedBox(height: EmberSpace.sm),
        Text(description, style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      ],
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
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: theme.colorScheme.secondary, size: 25),
        const SizedBox(width: EmberSpace.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.textTheme.titleSmall),
              const SizedBox(height: EmberSpace.xs),
              Text(description, style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      ],
    );
  }
}

class _StarterCard extends StatelessWidget {
  const _StarterCard({required this.template, required this.onTap});

  final HabitTemplate template;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final tint = Color.alphaBlend(template.color.withValues(alpha: .13), colors.surface);
    final iconColor = emberReadableForeground(template.color, [tint], minimum: 3);
    final goal = template.taskType == HabitTaskType.timed
        ? strings.minutesValue(template.target)
        : strings.once;
    return EmberSurface(
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        key: Key('welcome-starter-${template.id}'),
        leading: CircleAvatar(
          backgroundColor: tint,
          child: Icon(habitIconFor(template.iconKey), color: iconColor),
        ),
        title: Text(template.name),
        subtitle: Text('$goal · ${strings.everyDay}'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: onTap,
      ),
    );
  }
}

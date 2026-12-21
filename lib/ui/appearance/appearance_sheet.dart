import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../../theme/ember_design.dart';
import '../../theme/interaction_controller.dart';
import '../../theme/theme_controller.dart';
import '../common/ember_motion.dart';
import '../about/about_screen.dart';
import 'language_choices.dart';

Future<void> showAppearanceSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: EmberMotion.sheetStyle(context),
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _AppearanceSheet(),
  );
}

class _AppearanceSheet extends ConsumerWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(themeIdProvider);
    final auto = ref.watch(autoThemeProvider);
    final active = ref.watch(activePaletteProvider);
    final interaction = ref.watch(interactionPreferencesProvider);
    bool isSelected(EmberPalette p) =>
        auto.enabled ? (p.dark ? p.id == auto.darkId : p.id == auto.lightId) : p.id == selected;
    void choose(EmberPalette p) {
      if (auto.enabled) {
        ref.read(autoThemeProvider.notifier).select(p);
      } else {
        ref.read(themeIdProvider.notifier).select(p.id);
      }
    }

    Widget group(String title, bool dark) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 4),
              child: Text(title, style: TextStyle(color: EmberColors.textMuted, fontWeight: FontWeight.w600)),
            ),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final p in emberPalettes)
                  if (p.dark == dark) _Swatch(palette: p, selected: isSelected(p), onTap: () => choose(p)),
              ],
            ),
            const SizedBox(height: 12),
          ],
        );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(strings.lookAndDay, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            const LanguageChoices(),
            const SizedBox(height: 16),
            Text(strings.motionAndFeedback, style: Theme.of(context).textTheme.titleMedium),
            SwitchListTile(
              key: const Key('reduce-motion-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.reduceMotion),
              subtitle: Text(strings.reduceMotionHint),
              value: interaction.reduceMotion,
              onChanged: ref.read(interactionPreferencesProvider.notifier).setReduceMotion,
            ),
            SwitchListTile(
              key: const Key('haptic-feedback-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.hapticFeedback),
              subtitle: Text(strings.hapticFeedbackHint),
              value: interaction.hapticsEnabled,
              onChanged: ref.read(interactionPreferencesProvider.notifier).setHapticsEnabled,
            ),
            const SizedBox(height: 16),
            Text(strings.themeHint, style: TextStyle(color: EmberColors.textMuted)),
            SwitchListTile(
              key: const Key('auto-theme-switch'),
              contentPadding: EdgeInsets.zero,
              title: Text(strings.matchMyPhone),
              subtitle: Text(
                auto.enabled
                    ? strings.automaticThemeInfo
                    : strings.automaticThemeHint,
              ),
              value: auto.enabled,
              onChanged: (on) => ref.read(autoThemeProvider.notifier).setEnabled(on, current: active),
            ),
            const SizedBox(height: 8),
            group(auto.enabled ? strings.darkLook : strings.dark, true),
            group(auto.enabled ? strings.lightLook : strings.light, false),
            const SizedBox(height: 24),
            Text(strings.dayStartsAt, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              strings.dayStartInfo,
              style: TextStyle(color: EmberColors.textMuted),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final hour in const [0, 1, 2, 3, 4, 5, 6])
                  ChoiceChip(
                    key: Key('day-start-$hour'),
                    label: Text(hour == 0 ? strings.midnight : strings.morningTime(hour)),
                    selected: ref.watch(dayStartProvider) == hour * 60,
                    onSelected: (_) => ref.read(dayStartProvider.notifier).select(hour * 60),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            const Divider(),
            ListTile(
              key: const Key('about-open'),
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline_rounded),
              title: Text(strings.aboutEmber),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const AboutScreen()),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({required this.palette, required this.selected, required this.onTap});
  final EmberPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      key: Key('theme-${palette.id}'),
      borderRadius: EmberRadius.cardBorder,
      onTap: onTap,
      child: Container(
        width: 96,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: EmberRadius.cardBorder,
          border: Border.all(color: selected ? palette.accent : palette.track, width: selected ? 3 : 1.5),
        ),
        child: Column(
          children: [
            Container(
              height: 34,
              decoration: BoxDecoration(color: palette.surface, borderRadius: BorderRadius.circular(10)),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircleAvatar(radius: 8, backgroundColor: palette.accent),
                  const SizedBox(width: 6),
                  CircleAvatar(radius: 8, backgroundColor: palette.glow),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (selected) Icon(Icons.check_rounded, size: 14, color: palette.accent),
                Flexible(
                  child: Text(strings.paletteName(palette.id, palette.name), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: palette.text, fontSize: 12, fontWeight: FontWeight.w600)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

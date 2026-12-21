import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../data/providers.dart';
import '../../l10n/strings.dart';
import '../../theme/ember_theme.dart';
import '../../theme/ember_design.dart';
import '../../theme/interaction_controller.dart';
import '../../theme/theme_controller.dart';
import '../common/ember_motion.dart';
import '../common/ember_surface.dart';
import '../about/about_screen.dart';
import 'language_choices.dart';

enum AppearanceSection { all, themes, language, motion, day }

Future<void> showAppearanceSheet(
  BuildContext context, {
  AppearanceSection section = AppearanceSection.all,
  String? initialPaletteId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    sheetAnimationStyle: EmberMotion.sheetStyle(context),
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => _AppearanceSheet(section: section, initialPaletteId: initialPaletteId),
  );
}

class _AppearanceSheet extends ConsumerStatefulWidget {
  const _AppearanceSheet({required this.section, this.initialPaletteId});
  final AppearanceSection section;
  final String? initialPaletteId;

  @override
  ConsumerState<_AppearanceSheet> createState() => _AppearanceSheetState();
}

class _AppearanceSheetState extends ConsumerState<_AppearanceSheet> {
  late final _themeSearch = TextEditingController(text: widget.initialPaletteId == null
      ? '' : paletteById(widget.initialPaletteId).name);

  final _themeAnchor = GlobalKey();
  final _languageAnchor = GlobalKey();
  final _motionAnchor = GlobalKey();
  final _dayAnchor = GlobalKey();

  void _jump(GlobalKey key) {
    final target = key.currentContext;
    if (target == null) return;
    FocusScope.of(context).unfocus();
    Scrollable.ensureVisible(target,
      duration: EmberMotion.duration(context, EmberMotion.standard),
      curve: EmberMotion.curve,
    );
  }

  @override
  void dispose() {
    _themeSearch.dispose();
    super.dispose();
  }

  bool _show(AppearanceSection section) => widget.section == AppearanceSection.all || widget.section == section;

  @override
  Widget build(BuildContext context) {
    final selected = ref.watch(themeIdProvider);
    final auto = ref.watch(autoThemeProvider);
    final active = ref.watch(activePaletteProvider);
    final interaction = ref.watch(interactionPreferencesProvider);
    final dayStart = ref.watch(dayStartProvider);
    final text = Theme.of(context).textTheme;
    final query = _themeSearch.text.trim().toLowerCase();
    bool matches(EmberPalette p) => query.isEmpty ||
        '${p.name} ${p.id} ${strings.paletteName(p.id, p.name)}'.toLowerCase().contains(query);
    bool isSelected(EmberPalette p) =>
        auto.enabled ? (p.dark ? p.id == auto.darkId : p.id == auto.lightId) : p.id == selected;
    void choose(EmberPalette p) {
      if (auto.enabled) {
        ref.read(autoThemeProvider.notifier).select(p);
      } else {
        ref.read(themeIdProvider.notifier).select(p.id);
      }
      EmberHaptics.selection(context);
    }

    Widget group(String title, bool dark) {
      final palettes = emberPalettes.where((p) => p.dark == dark && matches(p)).toList();
      if (palettes.isEmpty) return const SizedBox.shrink();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: EmberSpace.sm, top: EmberSpace.xs),
            child: Text(title, style: text.titleSmall?.copyWith(
                color: EmberColors.textMuted, fontWeight: FontWeight.w700)),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final scale = MediaQuery.textScalerOf(context).scale(14) / 14;
              const gap = EmberSpace.sm;
              final minWidth = 105 * scale.clamp(1, 2).toDouble();
              final columns = ((constraints.maxWidth + gap) / (minWidth + gap)).floor().clamp(1, 5);
              final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final p in palettes)
                    SizedBox(width: width, child: _Swatch(
                      palette: p, selected: isSelected(p), onTap: () => choose(p),
                    )),
                ],
              );
            },
          ),
          const SizedBox(height: EmberSpace.md),
        ],
      );
    }

    Widget sectionCard(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: EmberSpace.lg),
      child: EmberSurface(child: child),
    );

    final title = switch (widget.section) {
      AppearanceSection.all => strings.lookAndDay,
      AppearanceSection.themes => strings.settingsThemes,
      AppearanceSection.language => strings.language,
      AppearanceSection.motion => strings.motionAndFeedback,
      AppearanceSection.day => strings.dayStartsAt,
    };

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(EmberSpace.page, 0, EmberSpace.page, EmberSpace.xl),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(child: Text(title, style: text.titleLarge)),
                  IconButton(
                    key: const Key('appearance-close'),
                    tooltip: strings.done,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: EmberSpace.md),
              if (widget.section == AppearanceSection.all) ...[
                Wrap(
                  spacing: EmberSpace.xs,
                  runSpacing: EmberSpace.xs,
                  children: [
                    for (final (key, label) in [
                      (_themeAnchor, strings.settingsThemes),
                      (_languageAnchor, strings.settingsChooseLanguage),
                      (_motionAnchor, strings.motionAndFeedback),
                      (_dayAnchor, strings.settingsDayStart),
                    ])
                      ActionChip(label: Text(label), onPressed: () => _jump(key)),
                  ],
                ),
                const SizedBox(height: EmberSpace.md),
              ],
              if (_show(AppearanceSection.themes)) ...[
                Text(strings.themeHint, key: _themeAnchor, style: text.bodyMedium?.copyWith(color: EmberColors.textMuted)),
                const SizedBox(height: EmberSpace.sm),
                EmberSurface(
                  padding: const EdgeInsets.symmetric(horizontal: EmberSpace.md),
                  child: SwitchListTile(
                    key: const Key('auto-theme-switch'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(strings.matchMyPhone),
                    subtitle: Text(auto.enabled ? strings.automaticThemeInfo : strings.automaticThemeHint),
                    value: auto.enabled,
                    onChanged: (on) => ref.read(autoThemeProvider.notifier).setEnabled(on, current: active),
                  ),
                ),
                const SizedBox(height: EmberSpace.md),
                TextField(
                  key: const Key('theme-search'),
                  controller: _themeSearch,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    hintText: strings.settingsSearchThemes,
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: query.isEmpty ? null : IconButton(
                      key: const Key('theme-search-clear'),
                      tooltip: strings.settingsClearSearch,
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () { _themeSearch.clear(); setState(() {}); },
                    ),
                  ),
                ),
                const SizedBox(height: EmberSpace.md),
                if (emberPalettes.any(matches)) ...[
                  group(auto.enabled ? strings.darkLook : strings.dark, true),
                  group(auto.enabled ? strings.lightLook : strings.light, false),
                ] else
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: EmberSpace.lg),
                    child: Text(strings.settingsNoThemes, style: text.bodyMedium),
                  ),
                const SizedBox(height: EmberSpace.md),
              ],
              if (_show(AppearanceSection.language))
                sectionCard(LanguageChoices(key: _languageAnchor, showTitle: widget.section == AppearanceSection.all)),
              if (_show(AppearanceSection.motion))
                sectionCard(Column(
                  key: _motionAnchor,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.section == AppearanceSection.all)
                      Text(strings.motionAndFeedback, style: text.titleMedium),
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
                  ],
                )),
              if (_show(AppearanceSection.day))
                sectionCard(Column(
                  key: _dayAnchor,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (widget.section == AppearanceSection.all)
                      Text(strings.dayStartsAt, style: text.titleMedium),
                    Text(strings.dayStartInfo, style: text.bodyMedium?.copyWith(color: EmberColors.textMuted)),
                    const SizedBox(height: EmberSpace.md),
                    Wrap(
                      spacing: EmberSpace.sm,
                      runSpacing: EmberSpace.sm,
                      children: [
                        for (final hour in const [0, 1, 2, 3, 4, 5, 6])
                          ChoiceChip(
                            key: Key('day-start-$hour'),
                            label: Text(hour == 0 ? strings.midnight : strings.morningTime(hour)),
                            selected: dayStart == hour * 60,
                            onSelected: (_) => ref.read(dayStartProvider.notifier).select(hour * 60),
                          ),
                      ],
                    ),
                  ],
                )),
              if (widget.section == AppearanceSection.all)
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
              const SizedBox(height: EmberSpace.sm),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('appearance-done'),
                  onPressed: () => Navigator.pop(context),
                  child: Text(strings.done),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// An actual miniature of the palette's surfaces, progress ring and accent,
/// rather than disconnected swatches. No animation or fake habit data.
class _Swatch extends StatelessWidget {
  const _Swatch({required this.palette, required this.selected, required this.onTap});
  final EmberPalette palette;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = strings.paletteName(palette.id, palette.name);
    final roles = palette.roles;
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      value: selected ? strings.settingsSelectedTheme : null,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: palette.background,
        shape: RoundedRectangleBorder(
          borderRadius: EmberRadius.cardBorder,
          side: BorderSide(color: selected ? roles.primary : roles.outline, width: selected ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: Key('theme-${palette.id}'),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(EmberSpace.sm),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: EmberRadius.controlBorder,
                  child: ColoredBox(
                    color: palette.surface,
                    child: Padding(
                      padding: const EdgeInsets.all(EmberSpace.sm),
                      child: Row(
                        children: [
                          SizedBox.square(
                            dimension: 25,
                            child: Stack(
                              fit: StackFit.expand,
                              children: [
                                CircularProgressIndicator(
                                  value: .72, strokeWidth: 3,
                                  color: palette.accent, backgroundColor: palette.track,
                                ),
                                Center(child: Icon(Icons.check_rounded, size: 12, color: roles.highlight)),
                              ],
                            ),
                          ),
                          const SizedBox(width: EmberSpace.xs),
                          Expanded(child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(height: 4, decoration: BoxDecoration(
                                color: roles.foreground, borderRadius: EmberRadius.controlBorder,
                              )),
                              const SizedBox(height: EmberSpace.xs),
                              LinearProgressIndicator(value: .6, minHeight: 4,
                                color: palette.glow, backgroundColor: palette.track,
                                borderRadius: EmberRadius.controlBorder),
                            ],
                          )),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: EmberSpace.sm),
                Row(
                  children: [
                    Expanded(child: Text(name, style: TextStyle(
                      color: roles.foreground, fontSize: 12, fontWeight: FontWeight.w700,
                    ))),
                    if (selected) Icon(Icons.check_circle_rounded, color: roles.primary, size: 15),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

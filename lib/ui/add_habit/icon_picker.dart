import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../core/habit_icons.dart';
import '../../theme/ember_design.dart';
import '../../theme/ember_theme.dart';
import '../common/ember_motion.dart';

/// Searchable icon grid for the habit form.
class IconPicker extends StatefulWidget {
  const IconPicker({super.key, required this.selected, required this.color, required this.onChanged});
  final String selected;
  final Color color;
  final ValueChanged<String> onChanged;

  @override
  State<IconPicker> createState() => _IconPickerState();
}

class _IconPickerState extends State<IconPicker> {
  static const _collapsed = 24;
  final _search = TextEditingController();
  String _query = '';
  bool _showAll = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final found = searchHabitIcons(_query);
    final searching = _query.trim().isNotEmpty;
    final visible = (_showAll || searching || found.length <= _collapsed) ? found : found.take(_collapsed).toList();
    // Keep the chosen icon visible even when the short list would hide it.
    final selectedHidden = !searching && !_showAll && !visible.any((e) => e.key == widget.selected);
    final shown = selectedHidden
        ? [habitIconEntries.firstWhere((e) => e.key == widget.selected, orElse: () => habitIconEntries.first), ...visible]
        : visible;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          key: const Key('icon-search'),
          controller: _search,
          decoration: InputDecoration(
            hintText: strings.iconSearchHint,
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty ? null : IconButton(
              key: const Key('icon-search-clear'),
              tooltip: strings.clearIconSearch,
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _search.clear();
                setState(() => _query = '');
              },
            ),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: EmberSpace.md),
        if (found.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: EmberSpace.sm),
            child: Text(strings.noIconMatchesThat, style: TextStyle(color: EmberColors.textMuted)),
          )
        else
          Wrap(
            spacing: EmberSpace.sm,
            runSpacing: EmberSpace.sm,
            children: [
              for (final entry in shown)
                _IconChoice(
                  key: Key('icon-${entry.key}'),
                  entry: entry,
                  selected: widget.selected == entry.key,
                  color: widget.color,
                  onTap: () {
                    if (widget.selected == entry.key) return;
                    EmberHaptics.selection(context);
                    widget.onChanged(entry.key);
                  },
                ),
            ],
          ),
        if (!searching && found.length > _collapsed)
          TextButton(
            key: const Key('icon-show-all'),
            onPressed: () => setState(() => _showAll = !_showAll),
            child: Text(_showAll ? strings.showFewerIcons : strings.allIcons(found.length)),
          ),
      ],
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    super.key, required this.entry, required this.selected, required this.color, required this.onTap,
  });

  final HabitIconEntry entry;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = selected
        ? Color.alphaBlend(color.withValues(alpha: .13), EmberColors.surface)
        : EmberColors.surface;
    final accent = emberReadableForeground(color, [fill], minimum: 3);
    return Semantics(
      label: entry.label,
      button: true,
      selected: selected,
      onTap: onTap,
      excludeSemantics: true,
      child: Tooltip(
        message: entry.label,
        child: InkWell(
          borderRadius: EmberRadius.controlBorder,
          onTap: onTap,
          child: AnimatedContainer(
            duration: EmberMotion.duration(context, EmberMotion.quick),
            curve: EmberMotion.curve,
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: fill,
              borderRadius: EmberRadius.controlBorder,
              border: Border.all(
                color: selected ? accent : EmberColors.roles.divider,
                width: selected ? 2 : 1,
              ),
            ),
            child: Icon(entry.icon, color: selected ? accent : EmberColors.textMuted),
          ),
        ),
      ),
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/language.dart';
import '../../l10n/strings.dart';

/// The same persisted language selection is used in Settings and Welcome.
class LanguageChoices extends ConsumerWidget {
  const LanguageChoices({super.key, this.showTitle = true});
  final bool showTitle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(languageProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showTitle) ...[
          Text(strings.language, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 4),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 4,
          children: [
            for (final choice in [null, ...AppLanguage.values])
              ChoiceChip(
                key: Key('language-${choice?.name ?? 'system'}'),
                label: Text(choice?.nativeName ?? strings.followPhone),
                selected: selected == choice,
                onSelected: (_) => ref.read(languageProvider.notifier).select(choice),
              ),
          ],
        ),
      ],
    );
  }
}

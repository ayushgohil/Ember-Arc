import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';

class LoadingState extends StatelessWidget {
  const LoadingState({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(semanticsLabel: strings.loadingHabits),
            const SizedBox(height: 14),
            Text(strings.loadingHabits, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class LoadErrorState extends StatelessWidget {
  const LoadErrorState({super.key, required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, size: 38),
            const SizedBox(height: 12),
            Text(strings.habitsLoadFailed, textAlign: TextAlign.center, style: text.titleMedium),
            const SizedBox(height: 6),
            Text(strings.retryLoadHint, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.tonal(
              key: const Key('retry-habits'),
              onPressed: onRetry,
              child: Text(strings.tryAgain),
            ),
          ],
        ),
      ),
    );
  }
}

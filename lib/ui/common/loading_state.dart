import 'package:material_ui/material_ui.dart';

import '../../l10n/strings.dart';
import '../../theme/ember_design.dart';
import 'ember_empty_state.dart';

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
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(EmberSpace.xl),
        child: EmberEmptyState(
          error: true,
          icon: Icons.error_outline_rounded,
          title: strings.habitsLoadFailed,
          message: strings.retryLoadHint,
          action: FilledButton.tonal(
            key: const Key('retry-habits'),
            onPressed: onRetry,
            child: Text(strings.tryAgain),
          ),
        ),
      ),
    );
  }
}

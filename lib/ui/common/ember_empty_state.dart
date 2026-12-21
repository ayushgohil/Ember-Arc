import 'package:material_ui/material_ui.dart';

import '../../theme/ember_design.dart';

/// Consistent, content-sized empty and error states. Callers own scrolling,
/// actions and localized text; this component does not add new navigation.
class EmberEmptyState extends StatelessWidget {
  const EmberEmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
    this.illustration,
    this.error = false,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;
  final Widget? illustration;
  final bool error;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final color = error ? colors.error : colors.primary;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            illustration ?? ExcludeSemantics(
              child: Container(
                width: compact ? 52 : 72,
                height: compact ? 52 : 72,
                decoration: BoxDecoration(
                  color: Color.alphaBlend(color.withValues(alpha: .10), colors.surface),
                  borderRadius: BorderRadius.circular(
                    compact ? EmberRadius.field : EmberRadius.card,
                  ),
                  border: Border.all(color: colors.outlineVariant),
                ),
                child: Icon(icon, color: color, size: compact ? 25 : 34),
              ),
            ),
            SizedBox(height: compact ? EmberSpace.md : EmberSpace.lg),
            Text(title, textAlign: TextAlign.center, style: compact
                ? theme.textTheme.titleMedium : theme.textTheme.titleLarge),
            if (message != null) ...[
              const SizedBox(height: EmberSpace.sm),
              Text(message!, textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: colors.onSurfaceVariant)),
            ],
            if (action != null) ...[
              SizedBox(height: compact ? EmberSpace.md : EmberSpace.xl),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

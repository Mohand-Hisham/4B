import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A full-screen message with an icon, for empty, waiting and error states.
///
/// It scrolls, so nothing is cut off with large text or on a small screen.
class StatusView extends StatelessWidget {
  const StatusView({
    required this.icon,
    required this.title,
    required this.message,
    this.actions = const [],
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;

  /// Buttons under the message, the main one first.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FourBSpacing.large),
        child: Column(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(FourBRadius.card),
              ),
              child: Padding(
                padding: const EdgeInsets.all(FourBSpacing.large),
                // Decorative: the title says the same thing.
                child: ExcludeSemantics(
                  child: Icon(icon, size: 56, color: colors.onPrimaryContainer),
                ),
              ),
            ),
            const SizedBox(height: FourBSpacing.large),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(height: FourBSpacing.small),
            Text(
              message,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
            if (actions.isNotEmpty) const SizedBox(height: FourBSpacing.large),
            for (final action in actions)
              Padding(
                padding: const EdgeInsets.only(bottom: FourBSpacing.small),
                child: action,
              ),
          ],
        ),
      ),
    );
  }
}

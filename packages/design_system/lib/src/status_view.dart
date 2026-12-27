import 'package:material_ui/material_ui.dart';

import 'page.dart';
import 'tokens.dart';

enum StatusTone { brand, success, danger }

/// A full-screen message with an icon, for empty, waiting and error states.
///
/// It scrolls, so nothing is cut off with large text or on a small screen.
class StatusView extends StatelessWidget {
  const StatusView({
    required this.icon,
    required this.title,
    required this.message,
    this.tone = StatusTone.brand,
    this.actions = const [],
    super.key,
  });

  final IconData icon;
  final String title;
  final String message;
  final StatusTone tone;

  /// Buttons at the bottom of the screen, the main one first.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final text = Theme.of(context).textTheme;
    final (background, foreground) = switch (tone) {
      StatusTone.brand => (colors.brandSubtle, colors.textBrand),
      StatusTone.success => (colors.successSubtle, colors.success),
      StatusTone.danger => (colors.dangerSubtle, colors.danger),
    };
    return FillScrollView(
      children: [
        const Spacer(),
        // Decorative: the title says the same thing.
        ExcludeSemantics(
          child: Center(
            child: Container(
              width: 96,
              height: 96,
              decoration: BoxDecoration(
                color: background,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 36, color: foreground),
            ),
          ),
        ),
        const SizedBox(height: FourBSpacing.s24),
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
        ),
        const SizedBox(height: FourBSpacing.s8),
        Text(
          message,
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(color: colors.textSecondary),
        ),
        const Spacer(),
        for (final (index, action) in actions.indexed) ...[
          SizedBox(height: index == 0 ? FourBSpacing.s24 : FourBSpacing.s8),
          action,
        ],
      ],
    );
  }
}

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A strip that marks builds that aren't for the public.
class EnvironmentBanner extends StatelessWidget {
  const EnvironmentBanner({required this.label, super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    return ColoredBox(
      color: colors.warningSubtle,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(FourBSpacing.s4),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall
                ?.copyWith(color: colors.warning),
          ),
        ),
      ),
    );
  }
}

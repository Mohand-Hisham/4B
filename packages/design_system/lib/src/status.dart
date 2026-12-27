import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// What a coloured label or box means.
enum Tone {
  neutral,
  success,
  info,
  warning,
  danger;

  (Color background, Color foreground) colors(FourBColors c) => switch (this) {
    neutral => (c.surfaceField, c.textPrimary),
    success => (c.successSubtle, c.success),
    info => (c.infoSubtle, c.info),
    warning => (c.warningSubtle, c.warning),
    danger => (c.dangerSubtle, c.danger),
  };
}

/// A short message in a coloured box.
class Notice extends StatelessWidget {
  const Notice(this.message, {required this.tone, this.icon, super.key});

  final String message;
  final Tone tone;

  /// Without one, the usual icon for [tone].
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = tone.colors(FourBColors.of(context));
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FourBSpacing.s16,
        vertical: FourBSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(FourBRadius.md),
      ),
      child: Row(
        spacing: FourBSpacing.s12,
        children: [
          ExcludeSemantics(
            child: Icon(
              icon ??
                  switch (tone) {
                    Tone.success => LucideIcons.circleCheck,
                    Tone.neutral || Tone.info => LucideIcons.info,
                    Tone.warning || Tone.danger => LucideIcons.circleAlert,
                  },
              size: 20,
              color: foreground,
            ),
          ),
          Expanded(
            child: Text(message, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

/// A coloured label at the end of a row, such as "Approved".
class StatusChip extends StatelessWidget {
  const StatusChip(this.label, {this.tone = Tone.neutral, super.key});

  final String label;
  final Tone tone;

  @override
  Widget build(BuildContext context) {
    final (background, foreground) = tone.colors(FourBColors.of(context));
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: background,
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: FourBSpacing.s12,
          vertical: FourBSpacing.s4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelMedium
              ?.copyWith(color: foreground),
        ),
      ),
    );
  }
}

/// One line of a [ProgressCard]. Without [onTap] it can't be opened yet.
typedef ProgressItem = ({String label, String value, VoidCallback? onTap});

/// Steps from top to bottom: the ones before [current] are done.
class ProgressCard extends StatelessWidget {
  const ProgressCard({required this.steps, required this.current, super.key});

  final List<ProgressItem> steps;
  final int current;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final text = Theme.of(context).textTheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.only(top: FourBSpacing.s16),
        child: Column(
          children: [
            for (final (index, step) in steps.indexed)
              MergeSemantics(
                child: Semantics(
                  button: step.onTap != null,
                  child: InkWell(
                    onTap: step.onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: FourBSpacing.s16,
                      ),
                      child: IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: FourBSpacing.s12,
                          children: [
                            _marker(colors, index),
                            Expanded(
                              child: Padding(
                                padding: EdgeInsets.only(
                                  bottom: index == steps.length - 1
                                      ? FourBSpacing.s24
                                      : FourBSpacing.s32,
                                ),
                                child: Wrap(
                                  alignment: WrapAlignment.spaceBetween,
                                  spacing: FourBSpacing.s12,
                                  children: [
                                    Text(
                                      step.label,
                                      style: text.labelLarge?.copyWith(
                                        color: index > current
                                            ? colors.textSecondary
                                            : null,
                                      ),
                                    ),
                                    Text(
                                      step.value,
                                      style: text.bodyMedium?.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _marker(FourBColors colors, int index) => SizedBox(
    width: 24,
    child: Column(
      children: [
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: index < current
                ? colors.brandDefault
                : index == current
                ? colors.brandSubtle
                : colors.surfaceDisabled,
            border: index == current
                ? Border.all(color: colors.textBrand, width: 2)
                : null,
          ),
          child: index < current
              ? Icon(LucideIcons.check, size: 16, color: colors.brandOn)
              : null,
        ),
        if (index < steps.length - 1)
          Expanded(
            child: Container(
              width: 2,
              color: index < current
                  ? colors.brandDefault
                  : colors.borderSubtle,
            ),
          ),
      ],
    ),
  );
}

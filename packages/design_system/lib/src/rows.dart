import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'page.dart';
import 'tokens.dart';

/// A bordered card that holds [ListRow]s.
class RowCard extends StatelessWidget {
  const RowCard({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: FourBSpacing.s8),
      child: Column(children: children),
    ),
  );
}

/// An icon, a title and something at the end, such as a value or a switch.
class ListRow extends StatelessWidget {
  const ListRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.value,
    this.trailing,
    this.onTap,
    this.danger = false,
    this.directionalIcon = false,
    this.inCard = true,
    super.key,
  });

  final IconData icon;
  final String title;
  final Widget? subtitle;

  /// The current choice, at the end of the row. It moves under the title when
  /// there is no room beside it.
  final String? value;

  /// A chevron when this and [value] are null and the row can be tapped,
  /// unless [danger].
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  /// For icons that point along the reading direction.
  final bool directionalIcon;
  final bool inCard;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    final text = Theme.of(context).textTheme;
    final iconColor = danger ? colors.danger : colors.textPrimary;
    final end =
        trailing ??
        (onTap == null || danger || value != null
            ? null
            : DirectionalIcon(
                LucideIcons.chevronRight,
                size: 20,
                color: colors.textSecondary,
              ));
    return MergeSemantics(
      child: Semantics(
        button: onTap != null && trailing is! Switch,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 76),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: inCard ? FourBSpacing.s16 : 0,
                vertical: FourBSpacing.s12,
              ),
              child: Row(
                spacing: FourBSpacing.s12,
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: danger ? colors.dangerSubtle : colors.surfaceField,
                      shape: BoxShape.circle,
                    ),
                    child: directionalIcon
                        ? DirectionalIcon(icon, size: 20, color: iconColor)
                        : Icon(icon, size: 20, color: iconColor),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: double.infinity,
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            spacing: FourBSpacing.s12,
                            children: [
                              Text(
                                title,
                                style: text.labelLarge?.copyWith(
                                  color: danger ? colors.danger : null,
                                ),
                              ),
                              if (value case final value?)
                                Text(value, style: text.labelLarge),
                            ],
                          ),
                        ),
                        if (subtitle case final subtitle?)
                          DefaultTextStyle.merge(
                            style: text.bodyMedium?.copyWith(
                              color: colors.textSecondary,
                            ),
                            child: subtitle,
                          ),
                      ],
                    ),
                  ),
                  ?end,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A checkbox with a sentence. The whole row can be tapped.
class CheckRow extends StatelessWidget {
  const CheckRow({
    required this.label,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return MergeSemantics(
      child: InkWell(
        onTap: onChanged == null ? null : () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: FourBSpacing.s12),
          child: Row(
            spacing: FourBSpacing.s12,
            children: [
              SizedBox.square(
                dimension: 24,
                // Checkboxes are 18 across. The design uses 24.
                child: Transform.scale(
                  scale: 24 / 18,
                  child: Checkbox(
                    value: value,
                    onChanged: onChanged == null
                        ? null
                        : (value) => onChanged(value ?? false),
                    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  label,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A short warning in a coloured box.
class WarningNotice extends StatelessWidget {
  const WarningNotice(this.message, {super.key});

  final String message;

  @override
  Widget build(BuildContext context) {
    final colors = FourBColors.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: FourBSpacing.s16,
        vertical: FourBSpacing.s12,
      ),
      decoration: BoxDecoration(
        color: colors.warningSubtle,
        borderRadius: BorderRadius.circular(FourBRadius.md),
      ),
      child: Row(
        spacing: FourBSpacing.s12,
        children: [
          ExcludeSemantics(
            child: Icon(
              LucideIcons.circleAlert,
              size: 20,
              color: colors.warning,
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

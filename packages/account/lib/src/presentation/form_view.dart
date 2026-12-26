import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// A form screen with a heading, an error line and one main button.
class FormView extends StatelessWidget {
  const FormView({
    required this.title,
    required this.heading,
    required this.body,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    required this.onBack,
    this.backTooltip,
    this.error,
    this.secondary = const [],
    this.footer = const [],
    super.key,
  });

  final String title;
  final String heading;
  final String body;
  final List<Widget> children;
  final String submitLabel;

  /// Null while the form can't be sent.
  final VoidCallback? onSubmit;
  final VoidCallback onBack;
  final String? backTooltip;
  final String? error;

  /// What follows the main button.
  final List<Widget> secondary;

  /// What stays at the bottom of the screen.
  final List<Widget> footer;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return FourBPage(
      title: title,
      onBack: onBack,
      backTooltip: backTooltip ?? AppLocalizations.of(context).back,
      children: [
        Semantics(
          header: true,
          child: Text(
            heading,
            textAlign: TextAlign.center,
            style: text.titleLarge,
          ),
        ),
        const SizedBox(height: FourBSpacing.s8),
        Text(
          body,
          textAlign: TextAlign.center,
          style: text.bodyMedium?.copyWith(
            color: FourBColors.of(context).textSecondary,
          ),
        ),
        const SizedBox(height: FourBSpacing.s24),
        AutofillGroup(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
        if (error case final error?) ...[
          const SizedBox(height: FourBSpacing.s8),
          FieldMessage(error, isError: true),
        ],
        const SizedBox(height: FourBSpacing.s24),
        FilledButton(onPressed: onSubmit, child: Text(submitLabel)),
        ...secondary,
        if (footer.isNotEmpty) ...[
          const SizedBox(height: FourBSpacing.s24),
          const Spacer(),
          ...footer,
        ],
      ],
    );
  }
}

import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:material_ui/material_ui.dart';

/// A scrolling form with a heading, an error line and one main button.
class FormView extends StatelessWidget {
  const FormView({
    required this.title,
    required this.body,
    required this.children,
    required this.submitLabel,
    required this.onSubmit,
    required this.busy,
    this.error,
    this.secondary = const [],
    super.key,
  });

  final String title;
  final String body;
  final List<Widget> children;
  final String submitLabel;
  final VoidCallback onSubmit;
  final bool busy;
  final String? error;
  final List<Widget> secondary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(FourBSpacing.large),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(height: FourBSpacing.small),
                Text(body, style: theme.textTheme.bodyLarge),
                const SizedBox(height: FourBSpacing.large),
                ...children,
                if (error case final error?) ...[
                  const SizedBox(height: FourBSpacing.medium),
                  // Read aloud when it appears.
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      error,
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: FourBSpacing.large),
                FilledButton(
                  onPressed: busy ? null : onSubmit,
                  child: Text(submitLabel),
                ),
                const SizedBox(height: FourBSpacing.small),
                ...secondary,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

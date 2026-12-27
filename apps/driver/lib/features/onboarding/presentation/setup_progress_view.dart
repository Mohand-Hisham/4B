import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// D05: what is left before the driver can apply.
class SetupProgressView extends StatelessWidget {
  const SetupProgressView({required this.setup, super.key});

  final DriverSetup setup;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final styles = Theme.of(context).textTheme;
    final next = setup.nextStep;
    void open(SetupStep step) => context.push(switch (step) {
      SetupStep.details => '/details',
      SetupStep.vehicle => '/vehicle',
      SetupStep.documents => '/documents',
    });
    return FourBPage(
      title: text.setupTitle,
      children: [
        Semantics(
          header: true,
          child: Text(
            text.setupHeading,
            textAlign: TextAlign.center,
            style: styles.titleLarge,
          ),
        ),
        const SizedBox(height: FourBSpacing.s8),
        Text(
          text.setupBody,
          textAlign: TextAlign.center,
          style: styles.bodyMedium?.copyWith(
            color: FourBColors.of(context).textSecondary,
          ),
        ),
        const SizedBox(height: FourBSpacing.s24),
        if (setup.reviewNote case final note?) ...[
          Notice(text.setupReturned(note), tone: Tone.warning),
          const SizedBox(height: FourBSpacing.s16),
        ],
        ProgressCard(
          current: next.index,
          steps: [
            for (final (step, label, minutes) in [
              (SetupStep.details, text.detailsTitle, 2),
              (SetupStep.vehicle, text.vehicleTitle, 3),
              (SetupStep.documents, text.yourDocumentsTitle, 5),
            ])
              (
                label: label,
                value: step.index < next.index
                    ? text.stepDone
                    : text.stepMinutes(minutes),
                // A finished step can be corrected.
                onTap: step.index <= next.index ? () => open(step) : null,
              ),
          ],
        ),
        const SizedBox(height: FourBSpacing.s16),
        Notice(text.setupNotice, tone: Tone.info),
        const SizedBox(height: FourBSpacing.s24),
        const Spacer(),
        FilledButton(
          onPressed: () => open(next),
          child: Text(text.setupContinue),
        ),
        const SizedBox(height: FourBSpacing.s8),
        TextButton(
          onPressed: () => context.go('/account'),
          child: Text(text.finishLater),
        ),
      ],
    );
  }
}

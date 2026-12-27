import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../onboarding/application/approval_seen.dart';
import '../../onboarding/application/driver_setup_controller.dart';
import '../../onboarding/presentation/setup_progress_view.dart';

/// Whether the approval hasn't been shown on this phone yet. Null until known.
bool? _isNewApproval(WidgetRef ref, DriverSetup setup) {
  if (setup.stage != DriverStage.approved || setup.approvedAt == null) {
    return false;
  }
  final seen = ref.watch(approvalSeenProvider);
  return seen.isLoading ? null : seen.value != setup.approvedAt;
}

/// The setup, rejection and approval screens have no navigation bar.
bool homeFillsScreen(WidgetRef ref) {
  final setup = ref.watch(driverSetupProvider).value;
  return setup != null &&
      (setup.stage == DriverStage.setup ||
          setup.stage == DriverStage.rejected ||
          (_isNewApproval(ref, setup) ?? false));
}

/// The driver's home: what the application needs now. Driving comes later.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({required this.environment, super.key});

  final AppEnvironment environment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final loading = Center(
      child: CircularProgressIndicator(semanticsLabel: text.setupLoading),
    );
    final state = ref.watch(driverSetupProvider);
    if (state.isLoading) return loading;
    final setup = state.value;
    if (setup == null) {
      final error = state.error;
      return StatusView(
        icon: error == DriverFailure.network
            ? LucideIcons.wifiOff
            : LucideIcons.circleAlert,
        tone: StatusTone.danger,
        title: text.setupErrorTitle,
        message: error == DriverFailure.network
            ? text.accountErrorNetwork
            : text.errorUnknown,
        actions: [
          FilledButton(
            onPressed: () => ref.invalidate(driverSetupProvider),
            child: Text(text.retry),
          ),
        ],
      );
    }

    final support = switch (environment.supportEmail) {
      null => null,
      final email => () => showSupportSheet(context, email: email),
    };
    void openDocuments() => context.push('/documents');
    final seeDocuments = OutlinedButton(
      onPressed: openDocuments,
      child: Text(text.seeMyDocuments),
    );
    final contactSupport = [
      if (support != null)
        TextButton(onPressed: support, child: Text(text.contactSupport)),
    ];

    switch (setup.stage) {
      case DriverStage.setup:
        return SetupProgressView(setup: setup);
      case DriverStage.inReview:
        return StatusView(
          icon: LucideIcons.fileText,
          title: text.inReviewTitle,
          message: text.inReviewBody,
          actions: [seeDocuments, ...contactSupport],
        );
      case DriverStage.documentInReview:
        return StatusView(
          icon: LucideIcons.fileText,
          title: text.inReviewTitle,
          message: text.documentInReviewBody,
          actions: [seeDocuments, ...contactSupport],
        );
      case DriverStage.vehicleInReview:
        return StatusView(
          icon: LucideIcons.car,
          title: text.vehicleInReviewTitle,
          message: text.vehicleInReviewBody,
          actions: contactSupport,
        );
      case DriverStage.vehicleProblem:
        return StatusView(
          icon: LucideIcons.car,
          tone: StatusTone.danger,
          title: text.vehicleRejectedTitle,
          message: setup.vehicle?.rejectReason ?? '',
          actions: [
            FilledButton(
              onPressed: () => context.push('/vehicle'),
              child: Text(text.editVehicleTitle),
            ),
            ...contactSupport,
          ],
        );
      case DriverStage.documentProblem:
        return StatusView(
          icon: LucideIcons.fileText,
          tone: StatusTone.danger,
          title: text.documentProblemTitle,
          message: text.documentProblemBody,
          actions: [
            FilledButton(
              onPressed: openDocuments,
              child: Text(text.seeMyDocuments),
            ),
            ...contactSupport,
          ],
        );
      case DriverStage.rejected:
        return StatusView(
          icon: LucideIcons.circleAlert,
          tone: StatusTone.danger,
          title: text.applicationRejectedTitle,
          message: text.applicationRejectedBody(setup.reviewNote ?? '').trim(),
          actions: [
            if (support != null)
              FilledButton(
                onPressed: support,
                child: Text(text.contactSupport),
              ),
            seeDocuments,
            TextButton(
              onPressed: ref.read(accountControllerProvider.notifier).signOut,
              child: Text(text.signOut),
            ),
          ],
        );
      case DriverStage.suspended:
        // The gate shows its own screen as soon as it knows.
        return StatusView(
          icon: LucideIcons.circleAlert,
          tone: StatusTone.danger,
          title: text.suspendedTitle,
          message: text.suspendedDriverBody,
          actions: contactSupport,
        );
      case DriverStage.approved:
        final isNew = _isNewApproval(ref, setup);
        if (isNew == null) return loading;
        if (isNew) {
          return StatusView(
            icon: LucideIcons.circleCheck,
            tone: StatusTone.success,
            title: text.approvedTitle(
              setup.details?.fullName.split(' ').first ?? '',
            ),
            message: text.approvedBody,
            actions: [
              FilledButton(
                onPressed: () => ref
                    .read(approvalSeenProvider.notifier)
                    .remember(setup.approvedAt!),
                child: Text(text.setupContinue),
              ),
            ],
          );
        }
        final name = ref.watch(
          accountControllerProvider.select(
            (account) => account.value?.displayName,
          ),
        );
        return StatusView(
          icon: LucideIcons.car,
          title: text.greeting(name ?? ''),
          message: text.driverHomeBody,
        );
    }
  }
}

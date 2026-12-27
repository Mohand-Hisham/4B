import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../application/driver_setup_controller.dart';
import 'setup_text.dart';

/// The vehicle and the documents on the Account tab, once they were sent.
class DriverAccountRows extends ConsumerWidget {
  const DriverAccountRows({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final setup = ref.watch(driverSetupProvider).value;
    final vehicle = setup?.vehicle?.details;
    if (setup == null ||
        vehicle == null ||
        (setup.status != DriverStatus.submitted &&
            setup.status != DriverStatus.approved)) {
      return const SizedBox.shrink();
    }
    // The one that ends first.
    final expiring =
        setup.documents
            .where((document) => document.state == DocumentState.expiring)
            .toList()
          ..sort((a, b) => a.daysLeft!.compareTo(b.daysLeft!));
    final documents = setup.documents.any((document) => document.isProblem)
        ? text.documentsAttention
        : expiring.isEmpty
        ? null
        : text.documentEndsIn(
            expiring.first.kind.title(text),
            expiring.first.daysLeft!,
          );
    return Column(
      children: [
        ListRow(
          icon: vehicle.type == VehicleType.motorbike
              ? LucideIcons.motorbike
              : LucideIcons.car,
          title: text.vehicleRow,
          subtitle: Text(
            text.vehicleSummary(vehicle.colour, vehicle.makeModel),
          ),
          onTap: () => context.push('/vehicle'),
        ),
        ListRow(
          icon: LucideIcons.fileText,
          title: text.documentsTitle,
          subtitle: documents == null ? null : Text(documents),
          onTap: () => context.push('/documents'),
        ),
      ],
    );
  }
}

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder home for a signed-in driver, until later phases add the real one.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final name = ref.watch(
      accountControllerProvider.select((account) => account.value?.displayName),
    );
    return StatusView(
      icon: LucideIcons.car,
      title: text.greeting(name ?? ''),
      message: text.driverHomeBody,
    );
  }
}

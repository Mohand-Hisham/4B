import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder home for a signed-in driver, until later phases add the real one.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({required this.environment, super.key});

  final AppEnvironment environment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    final name = ref.watch(
      accountControllerProvider.select((account) => account.value?.displayName),
    );
    return AccountScaffold(
      environment: environment,
      body: StatusView(
        icon: Icons.local_taxi_outlined,
        title: text.driverHomeTitle,
        message: text.driverHomeBody,
        actions: [
          if (name != null) Text(text.greeting(name)),
          TextButton(
            onPressed: ref.read(accountControllerProvider.notifier).signOut,
            child: Text(text.signOut),
          ),
        ],
      ),
    );
  }
}

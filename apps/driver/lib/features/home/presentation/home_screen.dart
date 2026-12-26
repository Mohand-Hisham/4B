import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// Placeholder home. Phase 0 only proves the app opens in both languages.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({required this.environment, super.key});

  final AppEnvironment environment;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(text.driverAppName),
        actions: [
          TextButton(
            onPressed: () => ref
                .read(localeControllerProvider.notifier)
                .switchFrom(Localizations.localeOf(context)),
            child: Text(text.switchLanguage),
          ),
          const SizedBox(width: FourBSpacing.small),
        ],
      ),
      body: StatusView(
        icon: Icons.local_taxi_outlined,
        title: text.driverHomeTitle,
        message: text.driverHomeBody,
      ),
      bottomNavigationBar: switch (environment) {
        AppEnvironment.dev => EnvironmentBanner(label: text.environmentDev),
        AppEnvironment.staging => EnvironmentBanner(
          label: text.environmentStaging,
        ),
        AppEnvironment.prod => null,
      },
    );
  }
}

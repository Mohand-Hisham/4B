import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../application/account_controller.dart';

/// The frame around top-level screens: app name, language button, and a strip
/// that marks builds that aren't for the public.
class AccountScaffold extends ConsumerWidget {
  const AccountScaffold({
    required this.environment,
    required this.body,
    super.key,
  });

  final AppEnvironment environment;
  final Widget body;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(switch (ref.watch(accountAppProvider)) {
          AccountApp.rider => text.riderAppName,
          AccountApp.driver => text.driverAppName,
        }),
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
      body: SafeArea(child: body),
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

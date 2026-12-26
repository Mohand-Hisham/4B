import 'package:flutter/services.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

/// The frame around every screen: a strip at the bottom that marks builds that
/// aren't for the public.
class AccountScaffold extends StatelessWidget {
  const AccountScaffold({
    required this.environment,
    required this.body,
    super.key,
  });

  final AppEnvironment environment;
  final Widget body;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // For screens without an app bar, which sets this itself.
      value: Theme.of(context).brightness == Brightness.dark
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: body,
        bottomNavigationBar: switch (environment) {
          AppEnvironment.dev => EnvironmentBanner(label: text.environmentDev),
          AppEnvironment.staging => EnvironmentBanner(
            label: text.environmentStaging,
          ),
          AppEnvironment.prod => null,
        },
      ),
    );
  }
}

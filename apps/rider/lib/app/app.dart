import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/presentation/home_screen.dart';

class RiderApp extends ConsumerStatefulWidget {
  const RiderApp({required this.environment, super.key});

  final AppEnvironment environment;

  @override
  ConsumerState<RiderApp> createState() => _RiderAppState();
}

class _RiderAppState extends ConsumerState<RiderApp> {
  late final _router = GoRouter(
    routes: [
      // Every screen sits behind the gate, so no route opens without an account.
      ShellRoute(
        builder: (context, state, child) =>
            AccountGate(environment: widget.environment, child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, state) =>
                HomeScreen(environment: widget.environment),
          ),
        ],
      ),
    ],
  );

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    onGenerateTitle: (context) => AppLocalizations.of(context).riderAppName,
    theme: FourBTheme.light(),
    darkTheme: FourBTheme.dark(),
    debugShowCheckedModeBanner: false,
    locale: ref.watch(localeControllerProvider),
    supportedLocales: AppLocalizations.supportedLocales,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      ...GlobalMaterialLocalizations.delegates,
    ],
    routerConfig: _router,
  );
}

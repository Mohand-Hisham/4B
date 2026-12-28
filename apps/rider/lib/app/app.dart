import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/presentation/home_screen.dart';
import '../features/places/presentation/saved_places_page.dart';
import 'routes.dart';

class RiderApp extends ConsumerStatefulWidget {
  const RiderApp({required this.environment, super.key});

  final AppEnvironment environment;

  @override
  ConsumerState<RiderApp> createState() => _RiderAppState();
}

class _RiderAppState extends ConsumerState<RiderApp> {
  late final _router = createAccountRouter(
    environment: widget.environment,
    home: const HomeScreen(),
    homeFillsScreen: homeFillsScreen,
    accountRows: const [SavedPlacesRow()],
    routes: riderRoutes,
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
    themeMode: ref.watch(themeModeControllerProvider),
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

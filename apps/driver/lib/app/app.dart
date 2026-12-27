import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_design_system/fourb_design_system.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../features/home/presentation/home_screen.dart';
import '../features/onboarding/presentation/account_rows.dart';
import '../features/onboarding/presentation/details_page.dart';
import '../features/onboarding/presentation/document_page.dart';
import '../features/onboarding/presentation/documents_page.dart';
import '../features/onboarding/presentation/vehicle_page.dart';

class DriverApp extends ConsumerStatefulWidget {
  const DriverApp({required this.environment, super.key});

  final AppEnvironment environment;

  @override
  ConsumerState<DriverApp> createState() => _DriverAppState();
}

class _DriverAppState extends ConsumerState<DriverApp> {
  late final _router = createAccountRouter(
    environment: widget.environment,
    home: HomeScreen(environment: widget.environment),
    homeFillsScreen: homeFillsScreen,
    accountRows: const [DriverAccountRows()],
    routes: [
      GoRoute(path: '/details', builder: (_, _) => const DetailsPage()),
      GoRoute(path: '/vehicle', builder: (_, _) => const VehiclePage()),
      GoRoute(
        path: '/documents',
        builder: (_, _) => const DocumentsPage(),
        routes: [
          for (final kind in DocumentKind.values)
            GoRoute(
              path: kind.name,
              builder: (_, _) => DocumentPage(kind: kind),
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
    onGenerateTitle: (context) => AppLocalizations.of(context).driverAppName,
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

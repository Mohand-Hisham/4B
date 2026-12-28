import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_account/fourb_account.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_data/fourb_data.dart';
import 'package:fourb_domain/fourb_domain.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:fourb_maps/fourb_maps.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';
import 'features/location/application/location_controller.dart';
import 'features/places/application/places.dart';

/// Needs `--dart-define-from-file`, see the README. Without it, the app stops here
/// with an error that names the missing setting.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final config = AppConfig.parse(
    environment: AppEnvironment.fromFlavor(appFlavor),
    supabaseUrl: const String.fromEnvironment('SUPABASE_URL'),
    supabasePublishableKey: const String.fromEnvironment(
      'SUPABASE_PUBLISHABLE_KEY',
    ),
  );
  final savedLocale = await loadSavedLocale();
  final savedThemeMode = await loadSavedThemeMode();
  final repository = await openAccountRepository(config);
  runApp(
    ProviderScope(
      overrides: [
        savedLocaleProvider.overrideWithValue(savedLocale),
        savedThemeModeProvider.overrideWithValue(savedThemeMode),
        accountAppProvider.overrideWithValue(AccountApp.rider),
        accountRepositoryProvider.overrideWithValue(repository),
        rideRepositoryProvider.overrideWithValue(openRideRepository()),
        deviceLocationProvider.overrideWithValue(const GeolocatorLocation()),
      ],
      child: RiderApp(environment: config.environment),
    ),
  );
}

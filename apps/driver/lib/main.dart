import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fourb_core/fourb_core.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:material_ui/material_ui.dart';

import 'app/app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final savedLocale = await loadSavedLocale();
  runApp(
    ProviderScope(
      overrides: [savedLocaleProvider.overrideWithValue(savedLocale)],
      child: DriverApp(environment: AppEnvironment.fromFlavor(appFlavor)),
    ),
  );
}

// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get riderAppName => '4B';

  @override
  String get driverAppName => '4B Driver';

  @override
  String get riderHomeTitle => 'Your way across Cairo';

  @override
  String get riderHomeBody =>
      'We\'re still getting the road ready. Booking a trip will start here.';

  @override
  String get driverHomeTitle => 'Welcome behind the wheel';

  @override
  String get driverHomeBody =>
      'We\'re still getting the road ready. Your trips will show up here.';

  @override
  String get switchLanguage => 'العربية';

  @override
  String get environmentDev => 'Development build';

  @override
  String get environmentStaging => 'Staging build';
}

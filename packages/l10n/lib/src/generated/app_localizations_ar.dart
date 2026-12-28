// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get riderAppName => '4B';

  @override
  String get driverAppName => '4B كابتن';

  @override
  String get riderHomeTitle => 'طريقك في القاهرة';

  @override
  String get riderHomeBody => 'لسه بنجهّز الطريق. حجز مشوارك هيبدأ من هنا.';

  @override
  String get driverHomeTitle => 'أهلًا بيك يا كابتن';

  @override
  String get driverHomeBody => 'لسه بنجهّز الطريق. مشاويرك هتظهر هنا.';

  @override
  String get switchLanguage => 'English';

  @override
  String get environmentDev => 'نسخة تطوير';

  @override
  String get environmentStaging => 'نسخة تجريبية';
}

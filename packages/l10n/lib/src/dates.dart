import 'package:intl/intl.dart';

/// Makes every date use the digits 0-9, also in Arabic and in the calendar.
/// The library would write ٠-٩ in Arabic.
void useWesternDigitsInDates() =>
    DateFormat.useNativeDigitsByDefaultFor('ar', false);

/// Writes a day such as "7 January 2027". Needs the month names that the app's
/// localizations load.
String formatDay(DateTime day, String languageCode) {
  useWesternDigitsInDates();
  return DateFormat('d MMMM y', languageCode).format(day);
}

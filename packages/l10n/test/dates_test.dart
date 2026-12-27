import 'package:flutter_test/flutter_test.dart';
import 'package:fourb_l10n/fourb_l10n.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  test('writes a day in both languages with the digits 0-9', () async {
    await initializeDateFormatting();
    final day = DateTime.utc(2027, 1, 7);
    expect(formatDay(day, 'en'), '7 January 2027');
    expect(formatDay(day, 'ar'), '7 يناير 2027');
  });
}

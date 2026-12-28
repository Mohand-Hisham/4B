// RID-1 and T-LOC-1: which positions the app trusts, and names of places and people.
import 'package:fourb_domain/fourb_domain.dart';
import 'package:test/test.dart';

void main() {
  const point = GeoPoint(29.9602, 31.2569);

  test('a position never prints itself', () {
    expect('$point', isNot(contains('29')));
    expect(point, const GeoPoint(29.9602, 31.2569));
    expect(point, isNot(const GeoPoint(29.9602, 31.2570)));
  });

  test('ignores a position that is old or too vague', () {
    DevicePosition? read(double accuracy, {int seconds = 0}) =>
        DevicePosition.from(
          point: point,
          accuracyM: accuracy,
          age: Duration(seconds: seconds),
        );
    expect(read(10)!.isPrecise, isTrue);
    expect(read(100, seconds: 120)!.isPrecise, isTrue);
    expect(read(100.1)!.isPrecise, isFalse);
    expect(read(5000)!.isPrecise, isFalse);
    expect(read(5001), isNull);
    expect(read(-1), isNull);
    expect(read(double.nan), isNull);
    expect(read(10, seconds: 121), isNull);
  });

  test('tidies the name of a saved place', () {
    expect(tidyPlaceName('  The   Gym '), 'The Gym');
    expect(tidyPlaceName('ج'), 'ج');
    for (final bad in ['', '  ', '123', 'a' * 41, 'a\u202eb']) {
      expect(tidyPlaceName(bad), isNull, reason: bad);
    }
  });

  test('greets people by their first name', () {
    expect(firstName('Nour Adel'), 'Nour');
    expect(firstName(' نور '), 'نور');
    expect(firstName('عبد الرحمن علي'), 'عبد الرحمن');
    expect(firstName('Abdel Rahman Ali'), 'Abdel Rahman');
    expect(firstName('Abu'), 'Abu');
  });

  test('shows a whole amount without decimals', () {
    expect(Money.parse('85.00').display, '85');
    expect(Money.parse('100.00').display, '100');
    expect(Money.parse('8.50').display, '8.50');
  });
}

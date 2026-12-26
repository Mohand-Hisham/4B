import 'package:fourb_domain/fourb_domain.dart';
import 'package:test/test.dart';

void main() {
  Money m(String text) => Money.parse(text);

  test('round-trips API text with two decimal places', () {
    expect('${m('80.00')}', '80.00');
    expect('${m('-10.00')}', '-10.00');
    expect('${m('7')}', '7.00');
    expect('${m('7.5')}', '7.50');
    expect('${Money.zero}', '0.00');
  });

  test('adds exactly where a double would not', () {
    expect(m('0.10') + m('0.20'), m('0.30'));
    var total = Money.zero;
    for (var i = 0; i < 1000; i++) {
      total += m('0.01');
    }
    expect('$total', '10.00');
  });

  test('matches the ledger example: -10.00 commission + 20.00 promo', () {
    expect(m('-10.00') + m('20.00'), m('10.00'));
    expect(m('100.00') - m('20.00'), m('80.00'));
  });

  test('compares by value', () {
    expect(m('7'), m('7.00'));
    expect(m('7').hashCode, m('7.00').hashCode);
    expect(m('-1').compareTo(Money.zero), isNegative);
    expect((-m('5.25')).isNegative, isTrue);
    expect(Money.zero.isNegative, isFalse);
  });

  test('rejects anything that is not a plain two-decimal amount', () {
    for (final text in [
      '', ' 1', '1 ', '1.234', '1.', '.5', '+1', '1e3', '1,000', 'NaN', '٥', //
      '1.00\n',
    ]) {
      expect(() => m(text), throwsFormatException, reason: '"$text"');
    }
  });

  test('stays inside numeric(12,2)', () {
    final max = m('9999999999.99');
    expect('$max', '9999999999.99');
    expect(() => m('10000000000.00'), throwsRangeError);
    expect(() => max + m('0.01'), throwsRangeError);
    expect(() => -max - m('0.01'), throwsRangeError);
  });
}

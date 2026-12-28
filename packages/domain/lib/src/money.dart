import 'package:decimal/decimal.dart';

/// An exact amount in Egyptian pounds, the same range as `numeric(12,2)`.
///
/// There is deliberately no way to create one from a `double`, or to turn one
/// into a `double`. The apps display amounts; the server decides them.
class Money implements Comparable<Money> {
  Money._(this._value) {
    if (_value.abs() > _max) {
      throw RangeError('The amount is outside the numeric(12,2) range.');
    }
  }

  /// Reads the text the API returns, such as `80.00` or `-10.00`.
  factory Money.parse(String text) {
    if (!_format.hasMatch(text)) {
      throw const FormatException(
        'An amount needs plain digits and at most two decimal places.',
      );
    }
    return Money._(Decimal.parse(text));
  }

  static final _format = RegExp(r'^-?[0-9]+(\.[0-9]{1,2})?$');
  static final _max = Decimal.parse('9999999999.99');
  static final zero = Money._(Decimal.zero);

  final Decimal _value;

  bool get isNegative => _value < Decimal.zero;

  Money operator +(Money other) => Money._(_value + other._value);
  Money operator -(Money other) => Money._(_value - other._value);
  Money operator -() => Money._(-_value);

  @override
  int compareTo(Money other) => _value.compareTo(other._value);

  @override
  bool operator ==(Object other) => other is Money && other._value == _value;

  @override
  int get hashCode => _value.hashCode;

  /// For people: no decimal places when the amount is whole, as fares are.
  String get display {
    final text = toString();
    return text.endsWith('.00') ? text.substring(0, text.length - 3) : text;
  }

  /// The API format, always with two decimal places.
  @override
  String toString() => _value.toStringAsFixed(2);
}

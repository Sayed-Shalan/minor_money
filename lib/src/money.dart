import 'currency.dart';
import 'rounding.dart';

/// Thrown when two [Money] values of different currencies are combined.
class CurrencyMismatchException implements Exception {
  /// Creates the exception for the two currencies involved.
  const CurrencyMismatchException(this.left, this.right);

  /// Currency of the left operand.
  final Currency left;

  /// Currency of the right operand.
  final Currency right;

  @override
  String toString() =>
      'CurrencyMismatchException: cannot combine $left with $right';
}

/// Where the currency symbol goes when formatting.
enum SymbolPosition {
  /// Before the number: `$12.34`.
  prefix,

  /// After the number, separated by a space: `12.34 EGP`.
  suffix,
}

/// An amount of money held as an integer count of minor units (cents, piastres).
///
/// There are no floating point values anywhere, so `0.1 + 0.2` style errors
/// cannot happen. Operations that can lose precision take a [RoundingMode] or
/// document how they distribute the remainder.
///
/// Amounts are Dart `int`s. On the VM that is 64-bit. When compiled to
/// JavaScript, integers above 2^53 lose precision, so keep amounts below that.
/// Intermediate products in [multiplyBy], [ratio] and [allocate] use `BigInt`
/// and so never overflow, but the final result must still fit an `int`.
class Money implements Comparable<Money> {
  /// Creates money from a count of minor units, such as `1234` for `$12.34`.
  const Money.minor(this.minor, this.currency);

  /// Zero in [currency].
  const Money.zero(this.currency) : minor = 0;

  /// Creates money from whole major units, such as `12` for `$12.00`.
  Money.major(int major, this.currency) : minor = major * currency.factor;

  /// The amount in minor units.
  final int minor;

  /// The currency of this amount.
  final Currency currency;

  /// Parses a decimal string such as `12.34`, `-0.5` or `1,234.50`.
  ///
  /// Accepts an optional sign, `,` or `_` as grouping separators, `.` or the
  /// Arabic decimal separator as the decimal point, and Western or Arabic-Indic
  /// digits. Currency symbols are not accepted.
  ///
  /// If the text has more decimals than the currency supports, it throws a
  /// [FormatException] unless [rounding] is given, in which case the value is
  /// rounded with it.
  ///
  /// Throws [FormatException] on anything else.
  factory Money.parse(
    String text,
    Currency currency, {
    RoundingMode? rounding,
  }) {
    final parsed = _parseDecimal(text);
    if (parsed == null) {
      throw FormatException('Not a valid amount', text);
    }
    final scale = parsed.scale;
    final digits = parsed.digits;
    final units = currency.minorUnits;
    BigInt minor;
    if (scale <= units) {
      minor = digits * BigInt.from(10).pow(units - scale);
    } else {
      final div = BigInt.from(10).pow(scale - units);
      final q = digits ~/ div; // truncates toward zero
      final r = digits.remainder(div);
      if (r == BigInt.zero) {
        minor = q;
      } else if (rounding == null) {
        throw FormatException(
          '${currency.code} allows at most $units decimals',
          text,
        );
      } else {
        minor = _roundBig(digits, div, rounding);
      }
    }
    return Money.minor(minor.toInt(), currency);
  }

  /// Like [Money.parse] but returns `null` instead of throwing.
  static Money? tryParse(
    String text,
    Currency currency, {
    RoundingMode? rounding,
  }) {
    try {
      return Money.parse(text, currency, rounding: rounding);
    } on FormatException {
      return null;
    }
  }

  /// Whether the amount is zero.
  bool get isZero => minor == 0;

  /// Whether the amount is below zero.
  bool get isNegative => minor < 0;

  /// Whether the amount is above zero.
  bool get isPositive => minor > 0;

  /// The absolute value.
  Money abs() => Money.minor(minor.abs(), currency);

  /// The amount with its sign flipped.
  Money operator -() => Money.minor(-minor, currency);

  /// Sum of two amounts in the same currency.
  ///
  /// Throws [CurrencyMismatchException] when the currencies differ.
  Money operator +(Money other) {
    _check(other);
    return Money.minor(minor + other.minor, currency);
  }

  /// Difference of two amounts in the same currency.
  ///
  /// Throws [CurrencyMismatchException] when the currencies differ.
  Money operator -(Money other) {
    _check(other);
    return Money.minor(minor - other.minor, currency);
  }

  /// Multiplies by a whole number. Exact, never rounds.
  Money operator *(int factor) => Money.minor(minor * factor, currency);

  /// Multiplies by [numerator] / [denominator] and rounds with [rounding].
  ///
  /// Use this for percentages and fractions: 15% is `ratio(15, 100)`.
  /// [denominator] must not be zero.
  Money ratio(
    int numerator,
    int denominator, {
    RoundingMode rounding = RoundingMode.halfUp,
  }) {
    if (denominator == 0) {
      throw ArgumentError.value(denominator, 'denominator', 'must not be zero');
    }
    final result = _roundBig(
      BigInt.from(minor) * BigInt.from(numerator),
      BigInt.from(denominator),
      rounding,
    );
    return Money.minor(result.toInt(), currency);
  }

  /// Multiplies by a decimal string such as `'1.14'` (a tax rate) or `'0.075'`.
  ///
  /// The factor is parsed exactly, never through a `double`. The result is
  /// rounded with [rounding]. Throws [FormatException] for invalid input.
  Money multiplyBy(
    String decimal, {
    RoundingMode rounding = RoundingMode.halfUp,
  }) {
    final parsed = _parseDecimal(decimal);
    if (parsed == null) {
      throw FormatException('Not a valid decimal factor', decimal);
    }
    final result = _roundBig(
      BigInt.from(minor) * parsed.digits,
      BigInt.from(10).pow(parsed.scale),
      rounding,
    );
    return Money.minor(result.toInt(), currency);
  }

  /// Splits this amount in proportion to [ratios] without losing a minor unit.
  ///
  /// The returned amounts always sum to exactly this amount. Each share is
  /// rounded toward zero first, and the leftover minor units are handed out one
  /// at a time to the earliest shares that have a non-zero ratio. Zero ratios
  /// always receive zero.
  ///
  /// Throws [ArgumentError] if [ratios] is empty, contains a negative number, or
  /// sums to zero.
  List<Money> allocate(List<int> ratios) {
    if (ratios.isEmpty) {
      throw ArgumentError.value(ratios, 'ratios', 'must not be empty');
    }
    if (ratios.any((r) => r < 0)) {
      throw ArgumentError.value(ratios, 'ratios', 'must not be negative');
    }
    final total = ratios.fold<BigInt>(
      BigInt.zero,
      (a, r) => a + BigInt.from(r),
    );
    if (total == BigInt.zero) {
      throw ArgumentError.value(ratios, 'ratios', 'must not sum to zero');
    }
    final shares = [
      for (final r in ratios)
        (BigInt.from(minor) * BigInt.from(r) ~/ total).toInt(),
    ];
    var leftover = minor - shares.fold<int>(0, (a, s) => a + s);
    final step = leftover < 0 ? -1 : 1;
    for (var i = 0; leftover != 0; i = (i + 1) % shares.length) {
      if (ratios[i] == 0) continue;
      shares[i] += step;
      leftover -= step;
    }
    return [for (final s in shares) Money.minor(s, currency)];
  }

  /// Splits this amount into [parts] equal shares, handing the extra minor
  /// units to the first shares. The shares sum to exactly this amount.
  ///
  /// Throws [ArgumentError] if [parts] is less than 1.
  List<Money> split(int parts) {
    if (parts < 1) {
      throw ArgumentError.value(parts, 'parts', 'must be at least 1');
    }
    return allocate(List<int>.filled(parts, 1));
  }

  /// The plain decimal form with no symbol or grouping, such as `-12.30`.
  ///
  /// Always shows exactly [Currency.minorUnits] decimals, so it round-trips
  /// through [Money.parse].
  String toDecimalString() {
    final units = currency.minorUnits;
    final digits = minor.abs().toString().padLeft(units + 1, '0');
    final whole = digits.substring(0, digits.length - units);
    final fraction = digits.substring(digits.length - units);
    final sign = minor < 0 ? '-' : '';
    return units == 0 ? '$sign$whole' : '$sign$whole.$fraction';
  }

  /// Formats for display.
  ///
  /// [symbol] overrides [Currency.symbol]; with neither, the currency code is
  /// used. [groupSeparator] splits thousands (pass an empty string for none).
  /// This is locale-neutral on purpose: it does not read the device locale.
  String format({
    String? symbol,
    String groupSeparator = ',',
    String decimalSeparator = '.',
    SymbolPosition position = SymbolPosition.prefix,
    bool withSymbol = true,
  }) {
    final units = currency.minorUnits;
    final digits = minor.abs().toString().padLeft(units + 1, '0');
    final whole = digits.substring(0, digits.length - units);
    final fraction = digits.substring(digits.length - units);
    final grouped = _group(whole, groupSeparator);
    final number = units == 0 ? grouped : '$grouped$decimalSeparator$fraction';
    final sign = minor < 0 ? '-' : '';
    if (!withSymbol) return '$sign$number';
    final sym = symbol ?? currency.symbol ?? currency.code;
    return position == SymbolPosition.prefix
        ? '$sign$sym$number'
        : '$sign$number $sym';
  }

  /// Compares amounts in the same currency.
  ///
  /// Throws [CurrencyMismatchException] when the currencies differ.
  @override
  int compareTo(Money other) {
    _check(other);
    return minor.compareTo(other.minor);
  }

  /// Whether this is less than [other].
  bool operator <(Money other) => compareTo(other) < 0;

  /// Whether this is less than or equal to [other].
  bool operator <=(Money other) => compareTo(other) <= 0;

  /// Whether this is greater than [other].
  bool operator >(Money other) => compareTo(other) > 0;

  /// Whether this is greater than or equal to [other].
  bool operator >=(Money other) => compareTo(other) >= 0;

  @override
  bool operator ==(Object other) =>
      other is Money && other.minor == minor && other.currency == currency;

  @override
  int get hashCode => Object.hash(minor, currency);

  @override
  String toString() => '${toDecimalString()} ${currency.code}';

  void _check(Money other) {
    if (other.currency != currency) {
      throw CurrencyMismatchException(currency, other.currency);
    }
  }
}

String _group(String digits, String separator) {
  if (separator.isEmpty || digits.length <= 3) return digits;
  final out = StringBuffer();
  final first = digits.length % 3;
  if (first > 0) out.write(digits.substring(0, first));
  for (var i = first; i < digits.length; i += 3) {
    if (out.isNotEmpty) out.write(separator);
    out.write(digits.substring(i, i + 3));
  }
  return out.toString();
}

BigInt _roundBig(BigInt n, BigInt d, RoundingMode mode) {
  // BigInt ~/ truncates toward zero, matching int.
  var num = n;
  var den = d;
  if (den.isNegative) {
    num = -num;
    den = -den;
  }
  final q = num ~/ den;
  final r = num.remainder(den);
  if (r == BigInt.zero) return q;
  final negative = num.isNegative;
  final twice = r.abs() * BigInt.two;
  final away = negative ? q - BigInt.one : q + BigInt.one;
  switch (mode) {
    case RoundingMode.down:
      return q;
    case RoundingMode.ceiling:
      return negative ? q : q + BigInt.one;
    case RoundingMode.floor:
      return negative ? q - BigInt.one : q;
    case RoundingMode.halfUp:
      return twice >= den ? away : q;
    case RoundingMode.halfDown:
      return twice > den ? away : q;
    case RoundingMode.halfEven:
      final c = twice.compareTo(den);
      if (c > 0) return away;
      if (c < 0) return q;
      return q.isEven ? q : away;
  }
}

class _Decimal {
  _Decimal(this.digits, this.scale);
  final BigInt digits; // signed, all digits without the point
  final int scale; // number of fraction digits
}

_Decimal? _parseDecimal(String input) {
  var text = input.trim();
  if (text.isEmpty) return null;
  var negative = false;
  if (text.startsWith('-') || text.startsWith('+')) {
    negative = text.startsWith('-');
    text = text.substring(1);
  }
  final whole = StringBuffer();
  final fraction = StringBuffer();
  var seenPoint = false;
  var sawDigit = false;
  for (final rune in text.runes) {
    final ch = String.fromCharCode(rune);
    final digit = _digit(rune);
    if (digit != null) {
      sawDigit = true;
      (seenPoint ? fraction : whole).write(digit);
    } else if (ch == '.' || ch == '\u066B') {
      if (seenPoint) return null;
      seenPoint = true;
    } else if (!seenPoint && (ch == ',' || ch == '_' || ch == '\u066C')) {
      if (!sawDigit) return null;
    } else {
      return null;
    }
  }
  if (!sawDigit) return null;
  if (seenPoint && fraction.isEmpty) return null;
  final all = '${whole.isEmpty ? '0' : whole}$fraction';
  var value = BigInt.parse(all);
  if (negative) value = -value;
  return _Decimal(value, fraction.length);
}

String? _digit(int rune) {
  if (rune >= 0x30 && rune <= 0x39) return String.fromCharCode(rune);
  if (rune >= 0x660 && rune <= 0x669) return '${rune - 0x660}';
  if (rune >= 0x6F0 && rune <= 0x6F9) return '${rune - 0x6F0}';
  return null;
}

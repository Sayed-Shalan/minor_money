/// A currency and the number of decimal places of its minor unit.
///
/// Two currencies are equal when their [code] and [minorUnits] match.
class Currency {
  /// Creates a currency.
  ///
  /// [code] is normalised to upper case. [minorUnits] is the number of decimal
  /// places in the minor unit (2 for USD cents, 0 for JPY, 3 for KWD).
  Currency(String code, {required this.minorUnits, this.symbol})
      : code = code.toUpperCase() {
    if (this.code.isEmpty) {
      throw ArgumentError.value(code, 'code', 'must not be empty');
    }
    if (minorUnits < 0 || minorUnits > 9) {
      throw RangeError.range(minorUnits, 0, 9, 'minorUnits');
    }
  }

  /// The currency code, upper case. ISO 4217 for built-in currencies.
  final String code;

  /// Decimal places of the minor unit.
  final int minorUnits;

  /// Display symbol, or `null` to fall back to [code] when formatting.
  final String? symbol;

  /// US dollar.
  static final Currency usd = Currency('USD', minorUnits: 2, symbol: r'$');

  /// Euro.
  static final Currency eur = Currency('EUR', minorUnits: 2, symbol: '€');

  /// Pound sterling.
  static final Currency gbp = Currency('GBP', minorUnits: 2, symbol: '£');

  /// Japanese yen. No minor unit.
  static final Currency jpy = Currency('JPY', minorUnits: 0, symbol: '¥');

  /// Egyptian pound.
  static final Currency egp = Currency('EGP', minorUnits: 2, symbol: 'E£');

  /// Saudi riyal.
  static final Currency sar = Currency('SAR', minorUnits: 2, symbol: 'SAR');

  /// UAE dirham.
  static final Currency aed = Currency('AED', minorUnits: 2, symbol: 'AED');

  /// Qatari riyal.
  static final Currency qar = Currency('QAR', minorUnits: 2, symbol: 'QAR');

  /// Kuwaiti dinar. Three decimal places.
  static final Currency kwd = Currency('KWD', minorUnits: 3, symbol: 'KWD');

  /// Bahraini dinar. Three decimal places.
  static final Currency bhd = Currency('BHD', minorUnits: 3, symbol: 'BHD');

  /// Omani rial. Three decimal places.
  static final Currency omr = Currency('OMR', minorUnits: 3, symbol: 'OMR');

  /// Jordanian dinar. Three decimal places.
  static final Currency jod = Currency('JOD', minorUnits: 3, symbol: 'JOD');

  /// Swiss franc.
  static final Currency chf = Currency('CHF', minorUnits: 2, symbol: 'CHF');

  /// Indian rupee.
  static final Currency inr = Currency('INR', minorUnits: 2, symbol: '₹');

  static final Map<String, Currency> _builtIn = {
    for (final c in [
      usd,
      eur,
      gbp,
      jpy,
      egp,
      sar,
      aed,
      qar,
      kwd,
      bhd,
      omr,
      jod,
      chf,
      inr,
    ])
      c.code: c,
  };

  /// Looks up a built-in currency by [code], case-insensitively.
  ///
  /// Returns `null` when the code is not built in. Create your own with the
  /// constructor for anything else.
  static Currency? tryParse(String code) => _builtIn[code.toUpperCase()];

  /// `10` raised to [minorUnits]: how many minor units make one major unit.
  int get factor {
    var f = 1;
    for (var i = 0; i < minorUnits; i++) {
      f *= 10;
    }
    return f;
  }

  @override
  bool operator ==(Object other) =>
      other is Currency && other.code == code && other.minorUnits == minorUnits;

  @override
  int get hashCode => Object.hash(code, minorUnits);

  @override
  String toString() => code;
}

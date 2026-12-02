/// How to round when an operation cannot be represented exactly in minor units.
enum RoundingMode {
  /// Round half away from zero: 2.5 becomes 3, -2.5 becomes -3.
  halfUp,

  /// Round half to the nearest even number (banker's rounding): 2.5 becomes 2,
  /// 3.5 becomes 4.
  halfEven,

  /// Round half toward zero: 2.5 becomes 2, -2.5 becomes -2.
  halfDown,

  /// Round toward positive infinity.
  ceiling,

  /// Round toward negative infinity.
  floor,

  /// Round toward zero, dropping the fraction.
  down,
}

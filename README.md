# minor_money

[![CI](https://github.com/Sayed-Shalan/minor_money/actions/workflows/ci.yml/badge.svg)](https://github.com/Sayed-Shalan/minor_money/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

Exact money arithmetic for Dart. An amount is an integer count of minor units
(cents, piastres, fils), so there are no floating point errors anywhere.
Pure Dart, no dependencies.

## Why

`0.1 + 0.2 != 0.3` is a fine way to lose a cent. Prices, taxes, splits and
fees need exact results and explicit rounding. `minor_money` gives you:

- A `Money` value with add, subtract, integer multiply and comparison.
- `ratio` and `multiplyBy` for percentages and rates, with a `RoundingMode`
  you must think about (half up, half even, ceiling, floor and more).
- `allocate` and `split` that never lose or invent a minor unit.
- Parsing from user input, including Arabic-Indic digits.
- Currencies with 0, 2 or 3 decimal places (JPY, USD, KWD) built in.

## Install

```sh
dart pub add minor_money
```

## Usage

```dart
import 'package:minor_money/minor_money.dart';

final usd = Currency.usd;
final price = Money.parse('19.99', usd);
final tax = price.ratio(14, 100);          // 14%, rounded half up
print((price + tax).format());             // $22.79

final shares = Money.parse('100.00', usd).split(3);
print(shares.map((m) => m.toDecimalString()).toList()); // [33.34, 33.33, 33.33]

final parts = Money.parse('0.05', usd).allocate([70, 30]);
print(parts.map((m) => m.toDecimalString()).toList());  // [0.04, 0.01]

Money.parse('1.005', usd);                 // FormatException: too many decimals
Money.parse('1.005', usd, rounding: RoundingMode.halfEven); // 1.00
```

See [`example/main.dart`](example/main.dart) for a runnable version.

## Design notes

- Mixing currencies throws `CurrencyMismatchException`.
- `allocate` rounds each share toward zero and gives the leftover minor units
  one at a time to the first non-zero-ratio shares, so results are deterministic.
- Intermediate products use `BigInt`, so `ratio`, `multiplyBy` and `allocate`
  do not overflow midway.

## Limitations

- Amounts are Dart `int`. On the VM that is 64-bit. In JavaScript, integers
  above 2^53 lose precision, so keep amounts below about 90 trillion major
  units of a two-decimal currency when compiling to the web.
- Formatting is locale-neutral. It does not read the device locale or choose
  digits for you; pass the separators and symbol you want.
- Only 14 currencies are built in. Define others with
  `Currency('XYZ', minorUnits: 2)`.
- No currency conversion and no exchange rates.
- Parsing accepts plain decimal numbers only. Currency symbols and scientific
  notation are rejected on purpose.

## License

MIT. See [LICENSE](LICENSE).

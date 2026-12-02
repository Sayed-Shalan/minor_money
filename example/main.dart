// ignore_for_file: avoid_print
import 'package:minor_money/minor_money.dart';

void main() {
  final usd = Currency.usd;

  // Parse user input exactly. No doubles involved.
  final price = Money.parse('19.99', usd);

  // Add 14% tax, rounding half up.
  final tax = price.ratio(14, 100);
  final total = price + tax;
  print(
      'price ${price.format()}  tax ${tax.format()}  total ${total.format()}');

  // Split a $100.00 bill three ways. The shares always add up.
  final shares = Money.parse('100.00', usd).split(3);
  print(shares.map((m) => m.format()).join(' + ')); // $33.34 + $33.33 + $33.33

  // Allocate revenue 70/30 between two parties.
  final parts = Money.parse('0.05', usd).allocate([70, 30]);
  print(parts.map((m) => m.toDecimalString()).toList()); // [0.04, 0.01]

  // Three-decimal currencies work without special cases.
  final dinar = Money.parse('1.250', Currency.kwd);
  print(dinar.format()); // KWD1.250

  // Mixing currencies is an error, not a silent bug.
  try {
    price + Money.parse('1', Currency.egp);
  } on CurrencyMismatchException catch (e) {
    print(e);
  }
}

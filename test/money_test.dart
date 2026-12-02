import 'package:minor_money/minor_money.dart';
import 'package:test/test.dart';

void main() {
  final usd = Currency.usd;
  final egp = Currency.egp;
  final jpy = Currency.jpy;
  final kwd = Currency.kwd;

  Money m(int minor, [Currency? c]) => Money.minor(minor, c ?? usd);

  group('construction', () {
    test('major scales by the currency factor', () {
      expect(Money.major(12, usd).minor, 1200);
      expect(Money.major(12, jpy).minor, 12);
      expect(Money.major(2, kwd).minor, 2000);
    });

    test('zero', () {
      expect(Money.zero(usd).isZero, isTrue);
      expect(m(1).isPositive, isTrue);
      expect(m(-1).isNegative, isTrue);
    });
  });

  group('arithmetic', () {
    test('add, subtract, negate, abs', () {
      expect(m(10) + m(5), m(15));
      expect(m(10) - m(15), m(-5));
      expect(-m(10), m(-10));
      expect(m(-10).abs(), m(10));
    });

    test('0.1 + 0.2 is exactly 0.3', () {
      final a = Money.parse('0.10', usd);
      final b = Money.parse('0.20', usd);
      expect(a + b, Money.parse('0.30', usd));
    });

    test('integer multiply', () {
      expect(m(250) * 3, m(750));
      expect(m(250) * -2, m(-500));
      expect(m(250) * 0, m(0));
    });

    test('currency mismatch throws', () {
      expect(() => m(1) + m(1, egp), throwsA(isA<CurrencyMismatchException>()));
      expect(() => m(1) - m(1, egp), throwsA(isA<CurrencyMismatchException>()));
      expect(() => m(1) < m(1, egp), throwsA(isA<CurrencyMismatchException>()));
      expect(
        CurrencyMismatchException(usd, egp).toString(),
        contains('USD'),
      );
    });
  });

  group('comparison', () {
    test('operators and sorting', () {
      expect(m(1) < m(2), isTrue);
      expect(m(2) <= m(2), isTrue);
      expect(m(3) > m(2), isTrue);
      expect(m(2) >= m(3), isFalse);
      final list = [m(3), m(-1), m(2)]..sort();
      expect(list, [m(-1), m(2), m(3)]);
    });

    test('equality includes currency', () {
      expect(m(100), m(100));
      expect(m(100) == m(100, egp), isFalse);
      expect({m(100), m(100)}.length, 1);
    });
  });

  group('parse', () {
    test('plain, signed and grouped', () {
      expect(Money.parse('12.34', usd), m(1234));
      expect(Money.parse('12', usd), m(1200));
      expect(Money.parse('-12.3', usd), m(-1230));
      expect(Money.parse('+0.05', usd), m(5));
      expect(Money.parse('1,234,567.89', usd), m(123456789));
      expect(Money.parse('1_000', usd), m(100000));
      expect(Money.parse('  7.00 ', usd), m(700));
      expect(Money.parse('.5', usd), m(50));
    });

    test('zero-decimal and three-decimal currencies', () {
      expect(Money.parse('500', jpy), Money.minor(500, jpy));
      expect(Money.parse('1.234', kwd), Money.minor(1234, kwd));
    });

    test('negative zero is zero', () {
      expect(Money.parse('-0.00', usd), m(0));
    });

    test('Arabic-Indic digits and separators', () {
      expect(Money.parse('١٢٫٣٤', egp), Money.minor(1234, egp));
      expect(Money.parse('١٬٠٠٠٫٥٠', egp), Money.minor(100050, egp));
      expect(Money.parse('۱۲٫۵', egp), Money.minor(1250, egp));
    });

    test('too many decimals throws without a rounding mode', () {
      expect(() => Money.parse('1.005', usd), throwsFormatException);
      expect(() => Money.parse('1.5', jpy), throwsFormatException);
    });

    test('extra zeros are not extra precision', () {
      expect(Money.parse('1.500', usd), m(150));
      expect(Money.parse('3.00', jpy), Money.minor(3, jpy));
    });

    test('rounds when a mode is given', () {
      expect(Money.parse('1.005', usd, rounding: RoundingMode.halfUp), m(101));
      expect(
          Money.parse('1.005', usd, rounding: RoundingMode.halfEven), m(100));
      expect(
          Money.parse('-1.005', usd, rounding: RoundingMode.halfUp), m(-101));
      expect(Money.parse('1.001', usd, rounding: RoundingMode.ceiling), m(101));
      expect(Money.parse('1.009', usd, rounding: RoundingMode.down), m(100));
    });

    test('rejects malformed input', () {
      for (final bad in [
        '',
        ' ',
        '-',
        '.',
        '1.',
        '1.2.3',
        'abc',
        r'$5',
        '5 USD',
        '1,2.5,3',
        ',5',
        '1.2,3',
        '--5',
        '1e3',
      ]) {
        expect(() => Money.parse(bad, usd), throwsFormatException,
            reason: 'input: "$bad"');
        expect(Money.tryParse(bad, usd), isNull);
      }
    });

    test('tryParse returns a value on success', () {
      expect(Money.tryParse('2.50', usd), m(250));
    });

    test('handles amounts beyond double precision', () {
      expect(Money.parse('90071992547409.93', usd).minor, 9007199254740993);
    }, testOn: 'vm');
  });

  group('rounding on ratio', () {
    // 2.5 cents: 5 / 2
    final cases = {
      RoundingMode.halfUp: [3, -3, 4, -4],
      RoundingMode.halfEven: [2, -2, 4, -4],
      RoundingMode.halfDown: [2, -2, 3, -3],
      RoundingMode.ceiling: [3, -2, 4, -3],
      RoundingMode.floor: [2, -3, 3, -4],
      RoundingMode.down: [2, -2, 3, -3],
    };
    cases.forEach((mode, expected) {
      test(mode.name, () {
        expect(m(5).ratio(1, 2, rounding: mode).minor, expected[0]);
        expect(m(-5).ratio(1, 2, rounding: mode).minor, expected[1]);
        expect(m(7).ratio(1, 2, rounding: mode).minor, expected[2]);
        expect(m(-7).ratio(1, 2, rounding: mode).minor, expected[3]);
      });
    });

    test('exact results are never changed by the mode', () {
      for (final mode in RoundingMode.values) {
        expect(m(10).ratio(1, 2, rounding: mode), m(5));
      }
    });

    test('non-half remainders', () {
      expect(m(10).ratio(1, 3).minor, 3);
      expect(m(10).ratio(2, 3).minor, 7);
      expect(m(10).ratio(1, 3, rounding: RoundingMode.ceiling).minor, 4);
      expect(m(-10).ratio(1, 3, rounding: RoundingMode.floor).minor, -4);
    });

    test('negative denominator behaves like a flipped sign', () {
      expect(m(10).ratio(1, -2), m(-5));
      expect(m(10).ratio(-1, 2), m(-5));
    });

    test('percentage example', () {
      expect(Money.parse('19.99', usd).ratio(15, 100), m(300));
    });

    test('zero denominator throws', () {
      expect(() => m(1).ratio(1, 0), throwsArgumentError);
    });
  });

  group('multiplyBy', () {
    test('tax rate', () {
      expect(Money.parse('100.00', usd).multiplyBy('1.14'),
          Money.parse('114.00', usd));
      expect(Money.parse('19.99', usd).multiplyBy('0.14'), m(280));
    });

    test('is exact where doubles are not', () {
      // 1.10 * 3 style traps: 0.07 * 100 in doubles is 7.000000000000001
      expect(m(100).multiplyBy('0.07'), m(7));
    });

    test('rounding mode is honoured', () {
      expect(m(1).multiplyBy('0.5'), m(1));
      expect(m(1).multiplyBy('0.5', rounding: RoundingMode.halfEven), m(0));
      expect(m(1).multiplyBy('0.5', rounding: RoundingMode.down), m(0));
    });

    test('negative factor and invalid input', () {
      expect(m(200).multiplyBy('-0.5'), m(-100));
      expect(() => m(1).multiplyBy('x'), throwsFormatException);
    });
  });

  group('allocate and split', () {
    test('sum always equals the original', () {
      final total = m(100);
      final parts = total.allocate([1, 1, 1]);
      expect(parts, [m(34), m(33), m(33)]);
      expect(parts.fold(m(0), (a, b) => a + b), total);
    });

    test('weighted shares', () {
      expect(m(100).allocate([70, 30]), [m(70), m(30)]);
      expect(m(5).allocate([3, 7]), [m(2), m(3)]);
      expect(m(1).allocate([1, 1]), [m(1), m(0)]);
    });

    test('zero ratios always get zero', () {
      expect(m(10).allocate([0, 1, 0, 1]), [m(0), m(5), m(0), m(5)]);
      expect(m(1).allocate([0, 1, 1]), [m(0), m(1), m(0)]);
    });

    test('negative totals distribute symmetrically', () {
      final parts = m(-100).allocate([1, 1, 1]);
      expect(parts, [m(-34), m(-33), m(-33)]);
      expect(parts.fold(m(0), (a, b) => a + b), m(-100));
    });

    test('property: sum is preserved for many inputs', () {
      for (var total = -50; total <= 50; total++) {
        for (final ratios in [
          [1],
          [1, 2],
          [3, 3, 3],
          [0, 5, 1, 0, 2],
          [7, 1, 1, 1, 1, 1, 1],
        ]) {
          final parts = m(total).allocate(ratios);
          expect(parts.fold(m(0), (a, b) => a + b), m(total),
              reason: '$total over $ratios');
          expect(parts.length, ratios.length);
        }
      }
    });

    test('large amounts do not overflow intermediate products', () {
      final big = Money.minor(9000000000000000, usd);
      final parts = big.allocate([1000000, 2000000, 3000000]);
      expect(parts.fold(m(0), (a, b) => a + b), big);
    }, testOn: 'vm');

    test('split', () {
      expect(m(10).split(3), [m(4), m(3), m(3)]);
      expect(m(0).split(2), [m(0), m(0)]);
      expect(m(10).split(1), [m(10)]);
    });

    test('invalid arguments', () {
      expect(() => m(1).allocate([]), throwsArgumentError);
      expect(() => m(1).allocate([0, 0]), throwsArgumentError);
      expect(() => m(1).allocate([1, -1]), throwsArgumentError);
      expect(() => m(1).split(0), throwsArgumentError);
    });
  });

  group('toDecimalString', () {
    test('pads and signs', () {
      expect(m(1234).toDecimalString(), '12.34');
      expect(m(5).toDecimalString(), '0.05');
      expect(m(0).toDecimalString(), '0.00');
      expect(m(-5).toDecimalString(), '-0.05');
      expect(Money.minor(500, jpy).toDecimalString(), '500');
      expect(Money.minor(1, kwd).toDecimalString(), '0.001');
    });

    test('round-trips through parse', () {
      for (final v in [0, 1, -1, 99, 100, -100, 123456789, -987654321]) {
        for (final c in [usd, jpy, kwd]) {
          final money = Money.minor(v, c);
          expect(Money.parse(money.toDecimalString(), c), money);
        }
      }
    });

    test('toString includes the code', () {
      expect(m(1234).toString(), '12.34 USD');
    });
  });

  group('format', () {
    test('default', () {
      expect(m(123456).format(), r'$1,234.56');
      expect(m(-123456).format(), r'-$1,234.56');
      expect(m(5).format(), r'$0.05');
      expect(m(100000000).format(), r'$1,000,000.00');
      expect(m(99900).format(), r'$999.00');
    });

    test('options', () {
      expect(
        Money.minor(123456, egp).format(
          symbol: 'EGP',
          position: SymbolPosition.suffix,
        ),
        '1,234.56 EGP',
      );
      expect(m(123456).format(groupSeparator: ''), r'$1234.56');
      expect(
        m(123456).format(groupSeparator: '.', decimalSeparator: ','),
        r'$1.234,56',
      );
      expect(m(-123456).format(withSymbol: false), '-1,234.56');
    });

    test('zero and three decimal currencies', () {
      expect(Money.minor(1234567, jpy).format(), '¥1,234,567');
      expect(Money.minor(1234567, kwd).format(), 'KWD1,234.567');
    });

    test('falls back to the code when there is no symbol', () {
      final c = Currency('ABC', minorUnits: 2);
      expect(Money.minor(100, c).format(), 'ABC1.00');
    });
  });
}

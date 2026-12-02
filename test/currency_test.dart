import 'package:minor_money/minor_money.dart';
import 'package:test/test.dart';

void main() {
  final usd = Currency.usd;
  final kwd = Currency.kwd;
  final egp = Currency.egp;

  group('currency', () {
    test('code is upper-cased and lookup is case-insensitive', () {
      expect(Currency('xyz', minorUnits: 2).code, 'XYZ');
      expect(Currency.tryParse('egp'), egp);
      expect(Currency.tryParse('nope'), isNull);
    });

    test('rejects bad input', () {
      expect(() => Currency('', minorUnits: 2), throwsArgumentError);
      expect(() => Currency('X', minorUnits: -1), throwsRangeError);
      expect(() => Currency('X', minorUnits: 10), throwsRangeError);
    });

    test('equality uses code and minor units', () {
      expect(Currency('USD', minorUnits: 2), usd);
      expect(Currency('USD', minorUnits: 3), isNot(usd));
      expect(usd.hashCode, Currency('usd', minorUnits: 2).hashCode);
      expect(kwd.factor, 1000);
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:stock_app/core/money/money.dart';
import 'package:stock_app/core/money/percent.dart';

void main() {
  group('Money', () {
    test('has no floating-point drift', () {
      final a = Money.parse('0.10');
      final b = Money.parse('0.20');
      expect(a + b, Money.parse('0.30'));

      // Adding 0.05 a thousand times lands exactly on 50.00.
      var total = Money.zero;
      for (var i = 0; i < 1000; i++) {
        total += Money.parse('0.05');
      }
      expect(total, Money.rupees(50));
    });

    test('multiplies price by quantity exactly', () {
      expect(Money.parse('2450.55') * 37, Money.parse('90670.35'));
    });

    test('parse accepts up to two decimals and rejects the rest', () {
      expect(Money.parse('12').paise, 1200);
      expect(Money.parse('12.5').paise, 1250);
      expect(Money.parse('-0.05').paise, -5);
      expect(() => Money.parse('1.234'), throwsFormatException);
      expect(() => Money.parse('abc'), throwsFormatException);
      expect(() => Money.parse(''), throwsFormatException);
    });

    test('divideRounded rounds half away from zero', () {
      expect(Money.fromPaise(10).divideRounded(4), Money.fromPaise(3)); // 2.5
      expect(Money.fromPaise(-10).divideRounded(4), Money.fromPaise(-3));
      expect(Money.fromPaise(10).divideRounded(3), Money.fromPaise(3)); // 3.33
      expect(() => Money.zero.divideRounded(0), throwsArgumentError);
    });

    test('scale multiplies before rounding', () {
      // ₹100 × 2/3 = 66.666… → 66.67
      expect(Money.rupees(100).scale(2, 3), Money.parse('66.67'));
    });

    test('formats with Indian grouping', () {
      expect(Money.parse('0.5').format(), '₹0.50');
      expect(Money.parse('999.99').format(), '₹999.99');
      expect(Money.parse('1000').format(), '₹1,000.00');
      expect(Money.parse('123456.7').format(), '₹1,23,456.70');
      expect(Money.parse('12345678.9').format(), '₹1,23,45,678.90');
      expect(Money.parse('-1500').format(), '-₹1,500.00');
      expect(Money.parse('12.3').format(showPlus: true), '+₹12.30');
      expect(Money.zero.format(showPlus: true), '₹0.00');
      expect(Money.parse('2450.5').format(symbol: false), '2,450.50');
    });

    test('toDecimalString round-trips through parse', () {
      for (final s in ['0.00', '12.05', '-7.10', '123456.78']) {
        expect(Money.parse(s).toDecimalString(), s);
      }
    });
  });

  group('Percent', () {
    test('ratio is exact to two decimals', () {
      expect(
        Percent.ratio(Money.parse('12.50'), Money.rupees(1000)).format(),
        '+1.25%',
      );
      expect(
        Percent.ratio(Money.parse('-1'), Money.rupees(3)).format(),
        '-33.33%',
      );
    });

    test('ratio of zero base is zero', () {
      expect(Percent.ratio(Money.rupees(5), Money.zero), Percent.zero);
      expect(Percent.zero.format(), '0.00%');
    });
  });
}

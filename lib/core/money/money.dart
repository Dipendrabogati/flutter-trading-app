/// An exact amount of Indian Rupees, stored as an integer number of paise.
///
/// All money arithmetic in the app goes through this type so that values
/// never pass through `double` and cannot accumulate floating-point drift
/// (e.g. `0.1 + 0.2 != 0.3`). Division is the only lossy operation and it
/// always rounds explicitly, half away from zero, to the nearest paisa.
class Money implements Comparable<Money> {
  const Money.fromPaise(this.paise);

  /// Whole rupees, e.g. `Money.rupees(2500)` is ₹2,500.00.
  const Money.rupees(int rupees) : paise = rupees * 100;

  static const zero = Money.fromPaise(0);

  /// Parses a plain decimal string such as `"2450.5"` or `"-12.05"`.
  ///
  /// Throws [FormatException] for anything else, including more than two
  /// decimal places (which cannot be represented exactly in paise).
  factory Money.parse(String input) {
    final match = _pattern.firstMatch(input.trim());
    if (match == null) {
      throw FormatException('Not a valid rupee amount', input);
    }
    final negative = match.group(1) == '-';
    final rupees = int.parse(match.group(2)!);
    final fraction = (match.group(3) ?? '').padRight(2, '0');
    final paise = rupees * 100 + int.parse(fraction);
    return Money.fromPaise(negative ? -paise : paise);
  }

  static final _pattern = RegExp(r'^([+-]?)(\d+)(?:\.(\d{1,2}))?$');

  final int paise;

  bool get isZero => paise == 0;
  bool get isNegative => paise < 0;

  /// -1, 0 or 1.
  int get sign => paise.sign;

  Money operator +(Money other) => Money.fromPaise(paise + other.paise);
  Money operator -(Money other) => Money.fromPaise(paise - other.paise);
  Money operator -() => Money.fromPaise(-paise);

  /// Multiplies by a whole quantity (e.g. price × shares). Exact.
  Money operator *(int quantity) => Money.fromPaise(paise * quantity);

  bool operator <(Money other) => paise < other.paise;
  bool operator <=(Money other) => paise <= other.paise;
  bool operator >(Money other) => paise > other.paise;
  bool operator >=(Money other) => paise >= other.paise;

  Money abs() => Money.fromPaise(paise.abs());

  /// Divides by [divisor], rounding to the nearest paisa (half away from
  /// zero). Used for average cost = total cost ÷ quantity.
  Money divideRounded(int divisor) =>
      Money.fromPaise(divRoundHalfAwayFromZero(paise, divisor));

  /// Returns `this × numerator ÷ denominator`, rounded to the nearest paisa.
  /// Multiplies first so no precision is lost before the single rounding.
  Money scale(int numerator, int denominator) => Money.fromPaise(
        divRoundHalfAwayFromZero(paise * numerator, denominator),
      );

  /// Formats with the rupee symbol and Indian digit grouping,
  /// e.g. `₹12,34,567.89`. With [showPlus], positive values get a `+`.
  String format({bool showPlus = false, bool symbol = true}) {
    final sign = paise < 0 ? '-' : (showPlus && paise > 0 ? '+' : '');
    final absolute = paise.abs();
    final rupees = groupIndian(absolute ~/ 100);
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    return '$sign${symbol ? '₹' : ''}$rupees.$fraction';
  }

  /// Plain decimal without symbol or grouping, e.g. `2450.50`.
  String toDecimalString() {
    final absolute = paise.abs();
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    return '${paise < 0 ? '-' : ''}${absolute ~/ 100}.$fraction';
  }

  int toJson() => paise;
  factory Money.fromJson(Object? json) => Money.fromPaise(json! as int);

  @override
  int compareTo(Money other) => paise.compareTo(other.paise);

  @override
  bool operator ==(Object other) => other is Money && other.paise == paise;

  @override
  int get hashCode => paise.hashCode;

  @override
  String toString() => format();
}

/// Integer division rounding half away from zero (2.5 → 3, -2.5 → -3).
int divRoundHalfAwayFromZero(int numerator, int denominator) {
  if (denominator == 0) {
    throw ArgumentError.value(denominator, 'denominator', 'must not be zero');
  }
  final negative = (numerator < 0) != (denominator < 0);
  final n = numerator.abs();
  final d = denominator.abs();
  final result = (n + d ~/ 2) ~/ d;
  return negative ? -result : result;
}

/// Groups digits the Indian way: last three, then pairs (12,34,567).
String groupIndian(int value) {
  final digits = value.toString();
  if (digits.length <= 3) return digits;
  final lastThree = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${groups.join(',')},$lastThree';
}

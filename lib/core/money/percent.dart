import 'money.dart';

/// A percentage stored exactly as basis points (1 bp = 0.01%).
///
/// Computed with integer maths from two [Money] values, so the displayed
/// change % is always consistent with the displayed ₹ amounts.
class Percent implements Comparable<Percent> {
  const Percent.fromBasisPoints(this.basisPoints);

  static const zero = Percent.fromBasisPoints(0);

  /// `part ÷ whole × 100`, rounded to two decimal places.
  /// Returns [zero] when [whole] is zero (nothing invested / no base price).
  factory Percent.ratio(Money part, Money whole) {
    if (whole.isZero) return zero;
    return Percent.fromBasisPoints(
      divRoundHalfAwayFromZero(part.paise * 10000, whole.paise),
    );
  }

  final int basisPoints;

  int get sign => basisPoints.sign;

  /// e.g. `+1.25%`, `-0.40%`, `0.00%`.
  String format({bool showPlus = true}) {
    final sign = basisPoints < 0
        ? '-'
        : (showPlus && basisPoints > 0 ? '+' : '');
    final absolute = basisPoints.abs();
    final fraction = (absolute % 100).toString().padLeft(2, '0');
    return '$sign${absolute ~/ 100}.$fraction%';
  }

  @override
  int compareTo(Percent other) => basisPoints.compareTo(other.basisPoints);

  @override
  bool operator ==(Object other) =>
      other is Percent && other.basisPoints == basisPoints;

  @override
  int get hashCode => basisPoints.hashCode;

  @override
  String toString() => format();
}

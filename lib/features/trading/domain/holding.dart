import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';
import '../../../core/money/percent.dart';

/// A position in one stock.
///
/// Stores the exact total cost ([invested]) rather than the average price,
/// so no rounding error accumulates over repeated buys. The average is
/// derived (and rounded to the paisa) only for display.
@immutable
class Holding {
  const Holding({
    required this.symbol,
    required this.quantity,
    required this.invested,
  }) : assert(quantity > 0);

  final String symbol;
  final int quantity;

  /// Total cost basis of the shares currently held.
  final Money invested;

  Money get averagePrice => invested.divideRounded(quantity);

  Money currentValue(Money ltp) => ltp * quantity;
  Money pnl(Money ltp) => currentValue(ltp) - invested;
  Percent pnlPercent(Money ltp) => Percent.ratio(pnl(ltp), invested);

  /// Adds [qty] shares bought at [price].
  Holding buy(int qty, Money price) => Holding(
    symbol: symbol,
    quantity: quantity + qty,
    invested: invested + price * qty,
  );

  /// Cost basis of [qty] shares, proportional so the average is unchanged.
  Money costOf(int qty) =>
      qty == quantity ? invested : invested.scale(qty, quantity);

  /// Removes [qty] shares. Returns null when the position is closed.
  Holding? sell(int qty) {
    final remaining = quantity - qty;
    if (remaining == 0) return null;
    return Holding(
      symbol: symbol,
      quantity: remaining,
      invested: invested - costOf(qty),
    );
  }

  Map<String, Object?> toJson() => {
    'symbol': symbol,
    'quantity': quantity,
    'invested': invested.toJson(),
  };

  factory Holding.fromJson(Map<String, Object?> json) => Holding(
    symbol: json['symbol']! as String,
    quantity: json['quantity']! as int,
    invested: Money.fromJson(json['invested']),
  );

  @override
  bool operator ==(Object other) =>
      other is Holding &&
      other.symbol == symbol &&
      other.quantity == quantity &&
      other.invested == invested;

  @override
  int get hashCode => Object.hash(symbol, quantity, invested);
}

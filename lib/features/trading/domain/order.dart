import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';

enum OrderSide {
  buy('BUY'),
  sell('SELL');

  const OrderSide(this.label);
  final String label;
}

/// An executed market order. Immutable record kept in order history.
@immutable
class Order {
  const Order({
    required this.id,
    required this.symbol,
    required this.side,
    required this.quantity,
    required this.price,
    required this.executedAt,
    this.realizedPnl,
  });

  final String id;
  final String symbol;
  final OrderSide side;
  final int quantity;

  /// LTP at the instant of submission.
  final Money price;
  final DateTime executedAt;

  /// Sells only: proceeds minus the cost basis of the shares sold.
  final Money? realizedPnl;

  /// quantity × price, exact.
  Money get value => price * quantity;

  Map<String, Object?> toJson() => {
    'id': id,
    'symbol': symbol,
    'side': side.name,
    'quantity': quantity,
    'price': price.toJson(),
    'executedAt': executedAt.toUtc().toIso8601String(),
    if (realizedPnl != null) 'realizedPnl': realizedPnl!.toJson(),
  };

  factory Order.fromJson(Map<String, Object?> json) => Order(
    id: json['id']! as String,
    symbol: json['symbol']! as String,
    side: OrderSide.values.byName(json['side']! as String),
    quantity: json['quantity']! as int,
    price: Money.fromJson(json['price']),
    executedAt: DateTime.parse(json['executedAt']! as String).toLocal(),
    realizedPnl: json['realizedPnl'] == null
        ? null
        : Money.fromJson(json['realizedPnl']),
  );
}

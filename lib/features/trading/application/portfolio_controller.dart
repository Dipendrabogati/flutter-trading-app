import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';
import '../../market/data/quote_store.dart';
import '../../market/domain/stock.dart';
import '../data/portfolio_repository.dart';
import '../domain/holding.dart';
import '../domain/order.dart';
import '../domain/order_validation.dart';

/// Executes simulated market orders against the wallet and holdings.
///
/// Listeners are notified only when the portfolio *structure* changes
/// (an order fills). Price ticks do not go through here; screens combine
/// holdings with live quotes from [QuoteStore] themselves.
class PortfolioController extends ChangeNotifier {
  PortfolioController(
    this._repository,
    this._quotes, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _state = _repository.load();
  }

  final PortfolioRepository _repository;
  final QuoteStore _quotes;
  final DateTime Function() _clock;
  late PortfolioSnapshot _state;
  int _orderCounter = 0;

  /// Last persistence error, surfaced by the UI.
  Object? lastSaveError;

  Money get cash => _state.cash;
  Map<String, Holding> get holdings => _state.holdings;
  List<Order> get orders => _state.orders;

  Holding? holdingOf(String symbol) => _state.holdings[symbol];
  int heldQuantity(String symbol) => holdingOf(symbol)?.quantity ?? 0;

  /// Validates against current state at the given (live) price.
  OrderRejection? check({
    required String symbol,
    required OrderSide side,
    required int quantity,
    required Money ltp,
  }) => validateOrder(
    side: side,
    quantity: quantity,
    ltp: ltp,
    availableCash: cash,
    heldQuantity: heldQuantity(symbol),
  );

  /// Places a market order at the LTP at this exact instant.
  ///
  /// Re-validates with that price, so a price move after the user last
  /// looked can't overdraw the wallet. Throws [OrderRejection] if invalid.
  Order placeOrder({
    required String symbol,
    required OrderSide side,
    required int quantity,
  }) {
    if (!kStocksBySymbol.containsKey(symbol)) {
      throw OrderRejection('Unknown stock $symbol');
    }
    final price = _quotes.ltpOf(symbol);
    final rejection = check(
      symbol: symbol,
      side: side,
      quantity: quantity,
      ltp: price,
    );
    if (rejection != null) throw rejection;

    final value = price * quantity;
    final holdings = {..._state.holdings};
    final existing = holdings[symbol];
    Money cash;
    Money? realized;

    switch (side) {
      case OrderSide.buy:
        cash = _state.cash - value;
        holdings[symbol] =
            existing?.buy(quantity, price) ??
            Holding(symbol: symbol, quantity: quantity, invested: value);
      case OrderSide.sell:
        cash = _state.cash + value;
        realized = value - existing!.costOf(quantity);
        final remaining = existing.sell(quantity);
        remaining == null
            ? holdings.remove(symbol)
            : holdings[symbol] = remaining;
    }

    final order = Order(
      id: _newOrderId(),
      symbol: symbol,
      side: side,
      quantity: quantity,
      price: price,
      executedAt: _clock(),
      realizedPnl: realized,
    );
    _state = PortfolioSnapshot(
      cash: cash,
      holdings: Map.unmodifiable(holdings),
      orders: List.unmodifiable([order, ..._state.orders]),
    );
    _commit();
    return order;
  }

  /// Debug helper: back to ₹10,00,000 and no holdings/orders.
  void reset() {
    _state = PortfolioSnapshot.initial();
    _commit();
  }

  void _commit() {
    notifyListeners();
    _repository.save(_state).catchError((Object e) {
      debugPrint('Failed to save portfolio: $e');
      lastSaveError = e;
      notifyListeners();
    });
  }

  String _newOrderId() {
    final ts = _clock().millisecondsSinceEpoch.toRadixString(36).toUpperCase();
    return 'ORD-$ts-${(_orderCounter++).toString().padLeft(3, '0')}';
  }
}

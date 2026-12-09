import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';
import '../../../core/storage/key_value_store.dart';
import '../domain/holding.dart';
import '../domain/order.dart';

/// Wallet balance, holdings and order history, saved together under one
/// key so a single write keeps them consistent with each other.
@immutable
class PortfolioSnapshot {
  const PortfolioSnapshot({
    required this.cash,
    required this.holdings,
    required this.orders,
  });

  static final initialCash = Money.rupees(1000000); // ₹10,00,000

  factory PortfolioSnapshot.initial() => PortfolioSnapshot(
    cash: initialCash,
    holdings: const {},
    orders: const [],
  );

  final Money cash;
  final Map<String, Holding> holdings;

  /// Newest first.
  final List<Order> orders;

  Map<String, Object?> toJson() => {
    'cash': cash.toJson(),
    'holdings': [for (final h in holdings.values) h.toJson()],
    'orders': [for (final o in orders) o.toJson()],
  };

  factory PortfolioSnapshot.fromJson(Map<String, Object?> json) {
    final holdings = <String, Holding>{
      for (final h in json['holdings']! as List)
        (h as Map).cast<String, Object?>()['symbol']! as String:
            Holding.fromJson(h.cast<String, Object?>()),
    };
    return PortfolioSnapshot(
      cash: Money.fromJson(json['cash']),
      holdings: holdings,
      orders: [
        for (final o in json['orders']! as List)
          Order.fromJson((o as Map).cast<String, Object?>()),
      ],
    );
  }
}

class PortfolioRepository {
  PortfolioRepository(this._store);

  static const _key = 'portfolio.v1';

  final KeyValueStore _store;

  /// Returns the saved portfolio, or a fresh one on first launch or if the
  /// saved data is unreadable.
  PortfolioSnapshot load() {
    final json = _store.readJson(_key);
    if (json is! Map) return PortfolioSnapshot.initial();
    try {
      return PortfolioSnapshot.fromJson(json.cast<String, Object?>());
    } catch (e) {
      debugPrint('Ignoring unreadable portfolio data: $e');
      return PortfolioSnapshot.initial();
    }
  }

  Future<void> save(PortfolioSnapshot snapshot) =>
      _store.writeJson(_key, snapshot.toJson());

  Future<void> clear() => _store.remove(_key);
}

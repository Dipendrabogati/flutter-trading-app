import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';
import '../domain/quote.dart';
import '../domain/stock.dart';
import 'mock_market_feed.dart';

/// Single source of truth for live prices in the app.
///
/// Holds one [ValueNotifier] per symbol. Widgets listen only to the
/// symbols they display, so a tick for TCS rebuilds TCS cells and nothing
/// else. Every screen reads from the same notifier, so two watchlists that
/// contain the same stock always show identical prices.
class QuoteStore {
  QuoteStore(this._feed, {List<Stock>? stocks}) {
    for (final stock in stocks ?? kStocks) {
      _quotes[stock.symbol] = ValueNotifier(
        Quote.initial(
          symbol: stock.symbol,
          previousClose: stock.referencePrice,
        ),
      );
    }
    _subscription = _feed.ticks.listen(_onTick);
  }

  final MarketFeed _feed;
  final Map<String, ValueNotifier<Quote>> _quotes = {};
  late final StreamSubscription<PriceTick> _subscription;

  MarketFeed get feed => _feed;

  Iterable<String> get symbols => _quotes.keys;

  /// Live quote for [symbol]. Throws [ArgumentError] for unknown symbols.
  ValueListenable<Quote> watch(String symbol) => _notifier(symbol);

  /// Latest quote at this instant.
  Quote quoteOf(String symbol) => _notifier(symbol).value;

  /// Latest traded price at this instant; orders execute at this value.
  Money ltpOf(String symbol) => quoteOf(symbol).ltp;

  /// One [Listenable] that fires when any of [symbols] ticks. Used by
  /// aggregates (holdings summary, P&L sorting).
  Listenable watchAll(Iterable<String> symbols) =>
      Listenable.merge([for (final s in symbols) _notifier(s)]);

  void _onTick(PriceTick tick) {
    final notifier = _quotes[tick.symbol];
    if (notifier == null) return; // Ignore symbols we don't track.
    if (tick.sequence <= notifier.value.sequence) return; // Stale/out of order.
    notifier.value = notifier.value.applyTick(tick);
  }

  ValueNotifier<Quote> _notifier(String symbol) {
    final notifier = _quotes[symbol];
    if (notifier == null) {
      throw ArgumentError.value(symbol, 'symbol', 'Unknown symbol');
    }
    return notifier;
  }

  Future<void> dispose() async {
    await _subscription.cancel();
    for (final n in _quotes.values) {
      n.dispose();
    }
  }
}

import 'dart:async';

import 'package:stock_app/core/money/money.dart';
import 'package:stock_app/features/market/data/mock_market_feed.dart';
import 'package:stock_app/features/market/domain/quote.dart';

/// A feed the test drives by hand: nothing ticks unless [emit] is called.
class FakeMarketFeed implements MarketFeed {
  final _controller = StreamController<PriceTick>.broadcast(sync: true);
  int _sequence = 0;
  bool _running = false;

  @override
  double ticksPerSecondPerStock = 1;

  @override
  Stream<PriceTick> get ticks => _controller.stream;

  @override
  bool get isRunning => _running;

  @override
  void start() => _running = true;

  @override
  void stop() => _running = false;

  @override
  Future<void> dispose() => _controller.close();

  void emit(String symbol, String price) => _controller.add(
    PriceTick(symbol: symbol, price: Money.parse(price), sequence: ++_sequence),
  );
}

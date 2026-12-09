import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:stock_app/core/money/money.dart';
import 'package:stock_app/core/storage/key_value_store.dart';
import 'package:stock_app/features/holdings/application/live_holdings.dart';
import 'package:stock_app/features/market/data/quote_store.dart';
import 'package:stock_app/features/market/domain/stock.dart';
import 'package:stock_app/features/trading/application/portfolio_controller.dart';
import 'package:stock_app/features/trading/data/portfolio_repository.dart';
import 'package:stock_app/features/trading/domain/order.dart';

import '../../helpers/fake_market_feed.dart';

void main() {
  late FakeMarketFeed feed;
  late QuoteStore quotes;
  late PortfolioController portfolio;
  late LiveHoldings live;

  setUp(() {
    feed = FakeMarketFeed();
    quotes = QuoteStore(feed);
    portfolio = PortfolioController(
      PortfolioRepository(InMemoryKeyValueStore()),
      quotes,
    );
    live = LiveHoldings(portfolio, quotes);
  });

  tearDown(() => live.dispose());

  void buy(String symbol, int qty, String price) {
    feed.emit(symbol, price);
    portfolio.placeOrder(symbol: symbol, side: OrderSide.buy, quantity: qty);
  }

  test('defaults to P&L descending and reorders as a row crosses to gain', () {
    buy('TCS', 10, '3400.00');
    buy('INFY', 10, '1500.00');
    feed.emit('TCS', '3410.00'); // TCS +100
    feed.emit('INFY', '1495.00'); // INFY −50
    expect(live.sort, HoldingsSort.pnl);
    expect(live.order, ['TCS', 'INFY']);

    feed.emit('INFY', '1520.00'); // INFY crosses from loss to +200
    expect(live.order, ['INFY', 'TCS']);
  });

  test('list listeners are notified only when the order changes', () {
    buy('TCS', 10, '3400.00');
    buy('INFY', 10, '1500.00');
    feed.emit('TCS', '3500.00'); // TCS well ahead
    var notifications = 0;
    live.addListener(() => notifications++);

    for (var i = 0; i < 50; i++) {
      feed.emit('TCS', i.isEven ? '3500.05' : '3499.95');
      feed.emit('INFY', i.isEven ? '1500.05' : '1499.95');
    }
    expect(notifications, 0);

    feed.emit('INFY', '1700.00');
    expect(notifications, 1);
  });

  test('summary always equals the sum of the rows', () {
    final random = Random(7);
    for (final s in kStocks) {
      buy(s.symbol, 1 + random.nextInt(20), s.referencePrice.toDecimalString());
    }
    for (var i = 0; i < 500; i++) {
      final stock = kStocks[random.nextInt(kStocks.length)];
      final paise =
          stock.referencePrice.paise + (random.nextInt(4001) - 2000) * 5;
      feed.emit(stock.symbol, Money.fromPaise(paise).toDecimalString());

      var invested = Money.zero;
      var value = Money.zero;
      var pnl = Money.zero;
      for (final symbol in live.order) {
        final h = live.holding(symbol)!;
        final ltp = quotes.ltpOf(symbol);
        invested += h.invested;
        value += h.currentValue(ltp);
        pnl += h.pnl(ltp);
      }
      final s = live.summary.value;
      expect(s.invested, invested);
      expect(s.currentValue, value);
      expect(s.pnl, pnl);
    }
  });

  test('buys and sells update the list; selling to zero removes the row', () {
    buy('SBIN', 5, '850.00');
    expect(live.order, ['SBIN']);
    buy('SBIN', 5, '860.00');
    expect(live.holding('SBIN')!.quantity, 10);
    expect(live.holding('SBIN')!.averagePrice, Money.parse('855.00'));

    portfolio.placeOrder(symbol: 'SBIN', side: OrderSide.sell, quantity: 10);
    expect(live.order, isEmpty);
    expect(live.summary.value, PortfolioSummary.empty);

    // Ticks for a stock no longer held don't touch the summary.
    feed.emit('SBIN', '900.00');
    expect(live.summary.value, PortfolioSummary.empty);
  });

  test('sort by symbol, by value, and toggling direction', () {
    buy('TCS', 1, '3400.00'); // value 3400
    buy('ITC', 20, '410.00'); // value 8200
    buy('AXISBANK', 2, '1150.00'); // value 2300

    live.setSort(HoldingsSort.symbol);
    expect(live.order, ['AXISBANK', 'ITC', 'TCS']);
    live.setSort(HoldingsSort.symbol); // toggle
    expect(live.order, ['TCS', 'ITC', 'AXISBANK']);

    live.setSort(HoldingsSort.currentValue);
    expect(live.descending, isTrue);
    expect(live.order, ['ITC', 'TCS', 'AXISBANK']);

    feed.emit('TCS', '9000.00'); // value now beats ITC
    expect(live.order, ['TCS', 'ITC', 'AXISBANK']);
  });
}

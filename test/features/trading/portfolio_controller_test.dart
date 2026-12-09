import 'package:flutter_test/flutter_test.dart';
import 'package:stock_app/core/money/money.dart';
import 'package:stock_app/core/storage/key_value_store.dart';
import 'package:stock_app/features/market/data/quote_store.dart';
import 'package:stock_app/features/trading/application/portfolio_controller.dart';
import 'package:stock_app/features/trading/data/portfolio_repository.dart';
import 'package:stock_app/features/trading/domain/order.dart';
import 'package:stock_app/features/trading/domain/order_validation.dart';

import '../../helpers/fake_market_feed.dart';

void main() {
  late InMemoryKeyValueStore store;
  late FakeMarketFeed feed;
  late QuoteStore quotes;

  PortfolioController boot() => PortfolioController(
    PortfolioRepository(store),
    quotes,
    clock: () => DateTime(2026, 12, 9, 10, 30),
  );

  Money rs(String s) => Money.parse(s);

  setUp(() {
    store = InMemoryKeyValueStore();
    feed = FakeMarketFeed();
    quotes = QuoteStore(feed);
  });

  test('starts with ₹10,00,000 and nothing held', () {
    final p = boot();
    expect(p.cash, Money.rupees(1000000));
    expect(p.holdings, isEmpty);
    expect(p.orders, isEmpty);
  });

  test('buy executes at the LTP at submit and debits qty × LTP exactly', () {
    final p = boot();
    feed.emit('TCS', '3400.05');
    feed.emit('TCS', '3412.35'); // latest price wins
    final order = p.placeOrder(symbol: 'TCS', side: OrderSide.buy, quantity: 7);

    expect(order.price, rs('3412.35'));
    expect(order.value, rs('23886.45'));
    expect(p.cash, rs('976113.55'));
    expect(p.holdingOf('TCS')!.quantity, 7);
    expect(p.holdingOf('TCS')!.invested, rs('23886.45'));
    expect(p.orders.single.id, order.id);
  });

  test('second buy updates quantity and average price', () {
    final p = boot();
    feed.emit('ITC', '410.10');
    p.placeOrder(symbol: 'ITC', side: OrderSide.buy, quantity: 3);
    feed.emit('ITC', '415.25');
    p.placeOrder(symbol: 'ITC', side: OrderSide.buy, quantity: 4);

    final h = p.holdingOf('ITC')!;
    expect(h.quantity, 7);
    expect(h.invested, rs('2891.30')); // 1230.30 + 1661.00
    expect(h.averagePrice, rs('413.04')); // 413.042857… rounded
  });

  test('no floating-point drift over many trades', () {
    final p = boot();
    for (var i = 0; i < 300; i++) {
      feed.emit('ITC', i.isEven ? '412.15' : '412.20');
      p.placeOrder(symbol: 'ITC', side: OrderSide.buy, quantity: 1);
      p.placeOrder(symbol: 'ITC', side: OrderSide.sell, quantity: 1);
    }
    // Buy and sell at the same price each round, so cash returns exactly.
    expect(p.cash, Money.rupees(1000000));
    expect(p.holdings, isEmpty);
    expect(p.orders, hasLength(600));
  });

  test('partial sell keeps average, credits cash, records realised P&L', () {
    final p = boot();
    feed.emit('SBIN', '850.00');
    p.placeOrder(symbol: 'SBIN', side: OrderSide.buy, quantity: 10);
    feed.emit('SBIN', '870.50');
    final sell = p.placeOrder(
      symbol: 'SBIN',
      side: OrderSide.sell,
      quantity: 4,
    );

    expect(p.holdingOf('SBIN')!.quantity, 6);
    expect(p.holdingOf('SBIN')!.averagePrice, rs('850.00'));
    expect(sell.realizedPnl, rs('82.00')); // 4 × 20.50
    expect(p.cash, Money.rupees(1000000) - rs('8500') + rs('3482'));
  });

  test('selling the whole position removes the holding', () {
    final p = boot();
    p.placeOrder(symbol: 'LT', side: OrderSide.buy, quantity: 2);
    p.placeOrder(symbol: 'LT', side: OrderSide.sell, quantity: 2);
    expect(p.holdingOf('LT'), isNull);
    expect(p.holdings, isEmpty);
    expect(p.orders, hasLength(2));
  });

  test('buy above available balance is rejected and changes nothing', () {
    final p = boot();
    feed.emit('LT', '3925.00');
    expect(
      () => p.placeOrder(symbol: 'LT', side: OrderSide.buy, quantity: 255),
      throwsA(
        isA<OrderRejection>().having(
          (e) => e.message,
          'message',
          contains('Insufficient balance'),
        ),
      ),
    );
    expect(p.cash, Money.rupees(1000000));
    expect(p.orders, isEmpty);

    // 254 × 3925 = 9,96,950 fits.
    p.placeOrder(symbol: 'LT', side: OrderSide.buy, quantity: 254);
    expect(p.cash, rs('3050'));
  });

  test('price moving up between check and submit is caught at submit', () {
    final p = boot();
    feed.emit('LT', '3925.00');
    expect(
      p.check(
        symbol: 'LT',
        side: OrderSide.buy,
        quantity: 254,
        ltp: quotes.ltpOf('LT'),
      ),
      isNull,
    );
    feed.emit('LT', '3940.00'); // now 254 × 3940 > cash
    expect(
      () => p.placeOrder(symbol: 'LT', side: OrderSide.buy, quantity: 254),
      throwsA(isA<OrderRejection>()),
    );
  });

  test('selling more than held, or not held, is rejected', () {
    final p = boot();
    expect(
      () => p.placeOrder(symbol: 'INFY', side: OrderSide.sell, quantity: 1),
      throwsA(isA<OrderRejection>()),
    );
    p.placeOrder(symbol: 'INFY', side: OrderSide.buy, quantity: 5);
    expect(
      () => p.placeOrder(symbol: 'INFY', side: OrderSide.sell, quantity: 6),
      throwsA(
        isA<OrderRejection>().having(
          (e) => e.message,
          'message',
          'You can sell at most 5 shares',
        ),
      ),
    );
    expect(p.heldQuantity('INFY'), 5);
  });

  test('zero, negative and unknown symbol are rejected', () {
    final p = boot();
    for (final q in [0, -1]) {
      expect(
        () => p.placeOrder(symbol: 'TCS', side: OrderSide.buy, quantity: q),
        throwsA(isA<OrderRejection>()),
      );
    }
    expect(
      () => p.placeOrder(symbol: 'NOPE', side: OrderSide.buy, quantity: 1),
      throwsA(isA<OrderRejection>()),
    );
  });

  test('wallet, holdings and orders survive a restart', () async {
    final p = boot();
    feed.emit('HDFCBANK', '1001.15');
    p.placeOrder(symbol: 'HDFCBANK', side: OrderSide.buy, quantity: 9);
    p.placeOrder(symbol: 'HDFCBANK', side: OrderSide.sell, quantity: 2);
    await pumpEventQueue();

    final restarted = boot();
    expect(restarted.cash, p.cash);
    expect(restarted.holdings, p.holdings);
    expect(restarted.orders.map((o) => o.id), p.orders.map((o) => o.id));
    expect(restarted.orders.first.side, OrderSide.sell);
    expect(restarted.orders.first.realizedPnl, Money.zero);
  });

  test('corrupt saved portfolio falls back to a fresh one', () {
    store = InMemoryKeyValueStore({'portfolio.v1': '{"cash": "oops"}'});
    expect(boot().cash, Money.rupees(1000000));
  });

  group('QuantityInput.parse', () {
    String? errorOf(String raw) => switch (QuantityInput.parse(raw)) {
      QuantityError(:final message) => message,
      QuantityValue() => null,
    };

    test('accepts whole positive numbers', () {
      expect((QuantityInput.parse(' 25 ') as QuantityValue).quantity, 25);
      expect(errorOf('100000'), isNull);
    });

    test('rejects empty, fractional, negative, zero, junk and too large', () {
      expect(errorOf(''), 'Enter a quantity');
      expect(errorOf('2.5'), 'Quantity must be a whole number of shares');
      expect(errorOf('3.'), 'Quantity must be a whole number of shares');
      expect(errorOf('-4'), 'Quantity must be greater than zero');
      expect(errorOf('0'), 'Quantity must be greater than zero');
      expect(errorOf('abc'), 'Enter a valid number');
      expect(errorOf('1e3'), 'Enter a valid number');
      expect(errorOf('100001'), contains('Maximum'));
      expect(errorOf('99999999999999999999999'), contains('Maximum'));
    });
  });
}

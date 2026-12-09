import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stock_app/app/app.dart';
import 'package:stock_app/core/money/money.dart';
import 'package:stock_app/core/storage/key_value_store.dart';
import 'package:stock_app/features/holdings/presentation/widgets/holding_row.dart';
import 'package:stock_app/features/market/domain/stock.dart';
import 'package:stock_app/features/trading/application/portfolio_controller.dart';
import 'package:stock_app/features/trading/domain/order.dart';
import 'package:stock_app/features/trading/presentation/order_ticket_screen.dart';

import '../../helpers/fake_market_feed.dart';

void main() {
  late InMemoryKeyValueStore store;
  late FakeMarketFeed feed;

  setUp(() {
    store = InMemoryKeyValueStore();
    feed = FakeMarketFeed();
  });

  Future<void> launch(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.75;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(TradingApp(store: store, feed: feed));
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  Future<void> openTab(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text(label),
      ),
    );
    await tester.pumpAndSettle();
  }

  PortfolioController portfolio(WidgetTester tester) =>
      tester.element(find.byType(NavigationBar)).read<PortfolioController>();

  void trade(WidgetTester tester, String symbol, OrderSide side, int qty) =>
      portfolio(tester).placeOrder(symbol: symbol, side: side, quantity: qty);

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(ValueKey(key))).data!;

  testWidgets('empty state, then a buy appears with live P&L', (tester) async {
    await launch(tester);
    await openTab(tester, 'Holdings');
    expect(find.text('No holdings yet'), findsOneWidget);

    feed.emit('ITC', '410.00');
    trade(tester, 'ITC', OrderSide.buy, 10);
    await tester.pump();
    expect(find.byType(HoldingRow), findsOneWidget);
    expect(find.text('10 sh · Avg ₹410.00'), findsOneWidget);
    expect(textOf(tester, 'pnl-ITC'), '₹0.00');

    feed.emit('ITC', '412.50');
    await tester.pump();
    expect(textOf(tester, 'pnl-ITC'), '+₹25.00');
    expect(textOf(tester, 'summary-invested'), '₹4,100.00');
    expect(textOf(tester, 'summary-current'), '₹4,125.00');
    expect(find.text('+₹25.00  +0.61%'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  testWidgets('selling the whole position removes the row', (tester) async {
    await launch(tester);
    await openTab(tester, 'Holdings');
    trade(tester, 'LT', OrderSide.buy, 3);
    await tester.pump();
    expect(find.byType(HoldingRow), findsOneWidget);

    trade(tester, 'LT', OrderSide.sell, 3);
    await tester.pump();
    expect(find.byType(HoldingRow), findsNothing);
    expect(find.text('No holdings yet'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('tapping a holding opens the ticket for that stock', (
    tester,
  ) async {
    await launch(tester);
    await openTab(tester, 'Holdings');
    trade(tester, 'AXISBANK', OrderSide.buy, 2);
    await tester.pump();

    await tester.tap(find.byType(HoldingRow));
    await tester.pumpAndSettle();
    expect(find.byType(OrderTicketScreen), findsOneWidget);
    expect(
      tester.widget<OrderTicketScreen>(find.byType(OrderTicketScreen)).symbol,
      'AXISBANK',
    );
    await unmount(tester);
  });

  testWidgets('all 10 held: scrolling during heavy ticks stays consistent', (
    tester,
  ) async {
    await launch(tester);
    await openTab(tester, 'Holdings');
    for (final s in kStocks) {
      trade(tester, s.symbol, OrderSide.buy, 5);
    }
    await tester.pump();

    final list = find.byType(CustomScrollView);
    for (var round = 0; round < 20; round++) {
      for (final (i, s) in kStocks.indexed) {
        // Alternate up/down moves of growing size for every stock.
        final step = (round.isEven ? 1 : -1) * (i + 1) * (round + 1) * 5;
        feed.emit(
          s.symbol,
          (s.referencePrice + Money.fromPaise(step)).toDecimalString(),
        );
      }
      await tester.drag(list, Offset(0, round.isEven ? -200 : 200));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await unmount(tester);
  });

  testWidgets('orders tab lists executed orders and wallet balance', (
    tester,
  ) async {
    await launch(tester);
    await openTab(tester, 'Orders');
    expect(find.text('No orders yet'), findsOneWidget);
    expect(textOf(tester, 'wallet-balance'), '₹10,00,000.00');

    feed.emit('HDFCBANK', '1000.00');
    trade(tester, 'HDFCBANK', OrderSide.buy, 4);
    feed.emit('HDFCBANK', '1010.00');
    trade(tester, 'HDFCBANK', OrderSide.sell, 4);
    await tester.pump();

    expect(find.text('BUY'), findsOneWidget);
    expect(find.text('SELL'), findsOneWidget);
    expect(find.text('P&L +₹40.00'), findsOneWidget);
    expect(textOf(tester, 'wallet-balance'), '₹10,00,040.00');
    await unmount(tester);
  });
}

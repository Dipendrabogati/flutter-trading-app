import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stock_app/app/app.dart';
import 'package:stock_app/core/money/money.dart';
import 'package:stock_app/core/storage/key_value_store.dart';
import 'package:stock_app/features/trading/application/portfolio_controller.dart';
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

  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  /// Taps the watchlist row for [symbol] to open the ticket.
  Future<void> openTicketFromWatchlist(
    WidgetTester tester,
    String symbol,
  ) async {
    await tester.tap(find.byKey(ValueKey(symbol)));
    await tester.pumpAndSettle();
    expect(find.byType(OrderTicketScreen), findsOneWidget);
  }

  Future<void> enterQty(WidgetTester tester, String qty) async {
    await tester.enterText(find.byKey(const ValueKey('quantity')), qty);
    await tester.pump();
  }

  String textOf(WidgetTester tester, String key) =>
      tester.widget<Text>(find.byKey(ValueKey(key))).data!;

  bool submitEnabled(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.byKey(const ValueKey('submit-order')))
          .onPressed !=
      null;

  PortfolioController portfolio(WidgetTester tester) =>
      tester.element(find.byType(Navigator).first).read<PortfolioController>();

  testWidgets('tapping a watchlist row opens the ticket pre-filled', (
    tester,
  ) async {
    await launch(tester);
    feed.emit('TCS', '3401.50');
    await tester.pump();
    await openTicketFromWatchlist(tester, 'TCS');

    expect(
      find.descendant(of: find.byType(AppBar), matching: find.text('TCS')),
      findsOneWidget,
    );
    expect(textOf(tester, 'ticket-ltp'), '₹3,401.50');
    expect(textOf(tester, 'order-value'), '₹3,401.50'); // default qty 1
    await unmount(tester);
  });

  testWidgets('LTP and order value update live while the form is open', (
    tester,
  ) async {
    await launch(tester);
    await openTicketFromWatchlist(tester, 'TCS');
    await enterQty(tester, '10');

    feed.emit('TCS', '3500.00');
    await tester.pump();
    expect(textOf(tester, 'ticket-ltp'), '₹3,500.00');
    expect(textOf(tester, 'order-value'), '₹35,000.00');

    feed.emit('TCS', '3499.95');
    await tester.pump();
    expect(textOf(tester, 'order-value'), '₹34,999.50');
    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  testWidgets('order value above balance blocks submit with a clear error', (
    tester,
  ) async {
    await launch(tester);
    await openTicketFromWatchlist(tester, 'TCS');
    feed.emit('TCS', '3400.00');
    await enterQty(tester, '300'); // ₹10,20,000 > ₹10,00,000

    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    expect(submitEnabled(tester), isFalse);

    await enterQty(tester, '294'); // ₹9,99,600 fits
    expect(find.byKey(const ValueKey('order-error')), findsNothing);
    expect(submitEnabled(tester), isTrue);

    // Price ticks up: the same quantity no longer fits, live.
    feed.emit('TCS', '3410.00');
    await tester.pump();
    expect(find.textContaining('Insufficient balance'), findsOneWidget);
    expect(submitEnabled(tester), isFalse);
    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  testWidgets('fractional, negative, zero and junk quantities are blocked', (
    tester,
  ) async {
    await launch(tester);
    await openTicketFromWatchlist(tester, 'INFY');

    final cases = {
      '2.5': 'Quantity must be a whole number of shares',
      '-3': 'Quantity must be greater than zero',
      '0': 'Quantity must be greater than zero',
      '': 'Enter a quantity',
      'ten': 'Enter a valid number',
    };
    for (final MapEntry(key: input, value: message) in cases.entries) {
      await enterQty(tester, input);
      expect(find.text(message), findsOneWidget, reason: input);
      expect(submitEnabled(tester), isFalse, reason: input);
    }
    await unmount(tester);
  });

  testWidgets('selling more than held is blocked', (tester) async {
    await launch(tester);
    await openTicketFromWatchlist(tester, 'SBIN');
    await tester.tap(find.text('SELL'));
    await tester.pump();
    expect(
      find.text("You don't hold any shares of this stock"),
      findsOneWidget,
    );
    expect(submitEnabled(tester), isFalse);
    await unmount(tester);
  });

  testWidgets('buy then sell: balance, holding and confirmation are correct', (
    tester,
  ) async {
    await launch(tester);
    feed.emit('RELIANCE', '1450.35');
    await tester.pump();
    await openTicketFromWatchlist(tester, 'RELIANCE');
    await enterQty(tester, '12');
    await tester.tap(find.byKey(const ValueKey('submit-order')));
    await tester.pumpAndSettle();

    // 12 × 1450.35 = 17,404.20 ; 10,00,000 − 17,404.20 = 9,82,595.80
    expect(find.text('Order executed'), findsOneWidget);
    expect(find.text('BUY 12 × RELIANCE @ ₹1,450.35'), findsOneWidget);
    expect(find.text('₹17,404.20'), findsOneWidget);
    expect(find.text('₹9,82,595.80'), findsOneWidget);
    expect(find.text('12 @ avg ₹1,450.35'), findsOneWidget);
    expect(portfolio(tester).cash, Money.parse('982595.80'));

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderTicketScreen), findsNothing);

    // Sell everything at a higher price.
    feed.emit('RELIANCE', '1460.35');
    await tester.pump();
    await openTicketFromWatchlist(tester, 'RELIANCE');
    await tester.tap(find.text('SELL'));
    await tester.pump();
    expect(find.text('You hold 12 shares'), findsOneWidget);
    await tester.tap(find.text('Max'));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('submit-order')));
    await tester.pumpAndSettle();

    expect(find.text('SELL 12 × RELIANCE @ ₹1,460.35'), findsOneWidget);
    expect(find.text('+₹120.00'), findsOneWidget); // realised P&L
    expect(find.text('Closed'), findsOneWidget);
    expect(portfolio(tester).holdingOf('RELIANCE'), isNull);
    expect(portfolio(tester).cash, Money.parse('1000120.00'));
    await unmount(tester);
  });
}

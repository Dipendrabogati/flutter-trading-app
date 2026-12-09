import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_app/app/app.dart';
import 'package:stock_app/app/theme.dart';
import 'package:stock_app/core/storage/key_value_store.dart';
import 'package:stock_app/features/market/domain/stock.dart';
import 'package:stock_app/features/market/presentation/widgets/quote_tile.dart';

import '../../helpers/fake_market_feed.dart';

void main() {
  late FakeMarketFeed feed;

  setUp(() => feed = FakeMarketFeed());

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      TradingApp(store: InMemoryKeyValueStore(), feed: feed),
    );
    await tester.pump();
  }

  /// Unmounts the app so its timers are cancelled before the test ends.
  Future<void> unmount(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
  }

  Future<void> openMarkets(WidgetTester tester) async {
    await tester.tap(find.text('Markets').last);
    await tester.pumpAndSettle();
  }

  Color flashColorOf(WidgetTester tester, String symbol) {
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(ValueKey(symbol)),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    return (box.decoration as BoxDecoration).color!;
  }

  testWidgets('app shell shows all four sections', (tester) async {
    await pumpApp(tester);
    for (final label in ['Watchlist', 'Markets', 'Holdings', 'Orders']) {
      expect(find.text(label), findsWidgets);
    }
    expect(feed.isRunning, isTrue);
    await unmount(tester);
  });

  testWidgets('markets screen lists all 10 stocks', (tester) async {
    await pumpApp(tester);
    await openMarkets(tester);
    // Make the viewport tall enough that every row is built.
    tester.view.physicalSize = const Size(1080, 4000);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pump();

    for (final stock in kStocks) {
      expect(find.text(stock.symbol), findsOneWidget);
    }
    expect(find.byType(QuoteTile), findsNWidgets(kStocks.length));
    await unmount(tester);
  });

  testWidgets('a tick updates only the affected row', (tester) async {
    await pumpApp(tester);
    await openMarkets(tester);

    final infyPrice = kStocksBySymbol['INFY']!.referencePrice.format();
    final infyTextBefore = tester.widget<Text>(find.text(infyPrice));

    feed.emit('TCS', '3500.05');
    await tester.pump();

    expect(find.text('₹3,500.05'), findsOneWidget);
    // INFY's Text widget is the very same instance: it was not rebuilt.
    expect(
      identical(tester.widget<Text>(find.text(infyPrice)), infyTextBefore),
      isTrue,
    );

    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  testWidgets('flash is green on up-tick and red on down-tick', (tester) async {
    await pumpApp(tester);
    await openMarkets(tester);

    feed.emit('ITC', '420.00'); // up from 412.85
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final up = flashColorOf(tester, 'ITC');
    expect(up.a, greaterThan(0));
    expect(up.withValues(alpha: 1), AppColors.gain);

    await tester.pump(const Duration(seconds: 1)); // let it fade
    expect(flashColorOf(tester, 'ITC').a, 0);

    feed.emit('ITC', '400.00'); // down
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    final down = flashColorOf(tester, 'ITC');
    expect(down.withValues(alpha: 1), AppColors.loss);

    await tester.pump(const Duration(seconds: 1));
    await unmount(tester);
  });

  testWidgets('prices are current after navigating away and back', (
    tester,
  ) async {
    await pumpApp(tester);
    await openMarkets(tester);

    await tester.tap(find.text('Holdings').last);
    await tester.pumpAndSettle();
    feed.emit('SBIN', '870.10'); // arrives while user is on another tab

    await openMarkets(tester);
    expect(find.text('₹870.10'), findsOneWidget);
    await unmount(tester);
  });
}

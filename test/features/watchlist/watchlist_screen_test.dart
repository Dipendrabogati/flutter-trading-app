import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:stock_app/app/app.dart';
import 'package:stock_app/core/storage/key_value_store.dart';
import 'package:stock_app/features/market/presentation/widgets/quote_tile.dart';
import 'package:stock_app/features/watchlist/application/watchlist_controller.dart';
import 'package:stock_app/features/watchlist/presentation/watchlist_screen.dart';
import 'package:stock_app/features/watchlist/presentation/widgets/stock_picker_sheet.dart';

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

  /// Simulates killing and relaunching the app with the same storage.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    feed = FakeMarketFeed();
    await tester.pumpWidget(TradingApp(store: store, feed: feed));
    await tester.pumpAndSettle();
  }

  Future<void> unmount(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox());

  WatchlistController controllerOf(WidgetTester tester) =>
      tester.element(find.byType(WatchlistScreen)).read<WatchlistController>();

  Finder row(String symbol) => find.byKey(ValueKey(symbol));

  Finder priceIn(String symbol, String price) =>
      find.descendant(of: row(symbol), matching: find.text(price));

  /// Symbols of the visible rows, top to bottom.
  List<String> visibleOrder(WidgetTester tester) {
    final tiles = find.byType(QuoteTile).evaluate().toList()
      ..sort(
        (a, b) => tester
            .getTopLeft(find.byWidget(a.widget))
            .dy
            .compareTo(tester.getTopLeft(find.byWidget(b.widget)).dy),
      );
    return [for (final e in tiles) (e.widget as QuoteTile).symbol];
  }

  Future<void> createList(WidgetTester tester, String name) async {
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), name);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
  }

  Future<void> pickStocks(WidgetTester tester, List<String> symbols) async {
    await tester.tap(find.byTooltip('Add stocks'));
    await tester.pumpAndSettle();
    final sheetList = find.descendant(
      of: find.byType(StockPickerSheet),
      matching: find.byType(Scrollable),
    );
    for (final s in symbols) {
      final tile = find.widgetWithText(CheckboxListTile, s);
      await tester.scrollUntilVisible(tile, 80, scrollable: sheetList);
      await tester.tap(tile);
      await tester.pump();
    }
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the default watchlist with live rows', (tester) async {
    await launch(tester);
    expect(find.text('My Watchlist (5)'), findsOneWidget);
    expect(visibleOrder(tester), [
      'RELIANCE',
      'TCS',
      'INFY',
      'HDFCBANK',
      'SBIN',
    ]);
    await unmount(tester);
  });

  testWidgets('new watchlist shows empty state, picker adds stocks', (
    tester,
  ) async {
    await launch(tester);
    await createList(tester, 'Banks');
    expect(find.text('Banks is empty'), findsOneWidget);

    await pickStocks(tester, ['SBIN', 'AXISBANK']);
    expect(find.text('Banks (2)'), findsOneWidget);
    expect(visibleOrder(tester), ['SBIN', 'AXISBANK']);
    await unmount(tester);
  });

  testWidgets('duplicate or empty names are rejected inline', (tester) async {
    await launch(tester);
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(find.text('Name cannot be empty'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'my watchlist');
    await tester.tap(find.text('Create'));
    await tester.pump();
    expect(
      find.text('A watchlist with this name already exists'),
      findsOneWidget,
    );
    await unmount(tester);
  });

  testWidgets('drag to reorder keeps each row bound to its own price', (
    tester,
  ) async {
    await launch(tester);

    // Drag RELIANCE (first) down past TCS and INFY.
    final handle = find.descendant(
      of: row('RELIANCE'),
      matching: find.byIcon(Icons.drag_handle),
    );
    final gesture = await tester.startGesture(tester.getCenter(handle));
    await tester.pump(const Duration(milliseconds: 100));
    final rowHeight = tester.getSize(row('TCS')).height;
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, rowHeight * 0.25));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();

    expect(visibleOrder(tester).take(3), ['TCS', 'INFY', 'RELIANCE']);

    feed.emit('RELIANCE', '1500.00');
    feed.emit('TCS', '3400.00');
    await tester.pump();
    expect(priceIn('RELIANCE', '₹1,500.00'), findsOneWidget);
    expect(priceIn('TCS', '₹3,400.00'), findsOneWidget);
    expect(priceIn('INFY', '₹1,500.00'), findsNothing);
    expect(priceIn('TCS', '₹1,500.00'), findsNothing);

    await restart(tester);
    expect(visibleOrder(tester).take(3), ['TCS', 'INFY', 'RELIANCE']);
    await unmount(tester);
  });

  testWidgets('swipe removes a stock, undo restores it, removal persists', (
    tester,
  ) async {
    await launch(tester);
    await tester.drag(row('INFY'), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(row('INFY'), findsNothing);
    expect(find.text('INFY removed from My Watchlist'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(visibleOrder(tester), [
      'RELIANCE',
      'TCS',
      'INFY',
      'HDFCBANK',
      'SBIN',
    ]);

    await tester.drag(row('INFY'), const Offset(-600, 0));
    await tester.pumpAndSettle();

    // The removed row no longer exists, so ticks for it touch nothing here.
    feed.emit('INFY', '1600.00');
    await tester.pump();
    expect(find.text('₹1,600.00'), findsNothing);

    await restart(tester);
    expect(row('INFY'), findsNothing);
    expect(find.text('My Watchlist (4)'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('same stock in two watchlists shows the same live price', (
    tester,
  ) async {
    await launch(tester);
    await createList(tester, 'IT');
    await pickStocks(tester, ['TCS']);

    feed.emit('TCS', '3456.70');
    await tester.pump();
    expect(priceIn('TCS', '₹3,456.70'), findsOneWidget);

    await tester.tap(find.text('My Watchlist (5)'));
    await tester.pumpAndSettle();
    expect(priceIn('TCS', '₹3,456.70'), findsOneWidget);
    await unmount(tester);
  });

  testWidgets('rename and delete via the menu, survive restart', (
    tester,
  ) async {
    await launch(tester);
    await createList(tester, 'Temp');

    await tester.tap(find.byTooltip('Watchlist options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rename'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Energy');
    await tester.tap(find.widgetWithText(FilledButton, 'Rename'));
    await tester.pumpAndSettle();
    expect(find.text('Energy (0)'), findsOneWidget);

    await restart(tester);
    expect(find.text('Energy (0)'), findsOneWidget);
    expect(controllerOf(tester).selected!.name, 'Energy');

    await tester.tap(find.byTooltip('Watchlist options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Energy (0)'), findsNothing);

    // Deleting the last list shows the "no watchlists" empty state.
    controllerOf(tester).delete(controllerOf(tester).watchlists.single.id);
    await tester.pumpAndSettle();
    expect(find.text('No watchlists yet'), findsOneWidget);
    await unmount(tester);
  });
}

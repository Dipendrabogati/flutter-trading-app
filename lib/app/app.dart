import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/storage/key_value_store.dart';
import '../features/market/application/feed_controller.dart';
import '../features/market/data/mock_market_feed.dart';
import '../features/market/data/quote_store.dart';
import '../features/trading/application/portfolio_controller.dart';
import '../features/trading/data/portfolio_repository.dart';
import '../features/watchlist/application/watchlist_controller.dart';
import '../features/watchlist/data/watchlist_repository.dart';
import 'home_shell.dart';
import 'navigation.dart';
import 'theme.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({super.key, required this.store, this.feed});

  /// Persistent storage for watchlists, wallet, holdings and orders.
  final KeyValueStore store;

  /// Injectable for tests; defaults to the mock feed.
  final MarketFeed? feed;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  late final MarketFeed _feed = widget.feed ?? MockMarketFeed();
  late final QuoteStore _quotes = QuoteStore(_feed);
  late final FeedController _feedController = FeedController(_feed);
  late final WatchlistController _watchlists = WatchlistController(
    WatchlistRepository(widget.store),
  );
  late final PortfolioController _portfolio = PortfolioController(
    PortfolioRepository(widget.store),
    _quotes,
  );
  final TabNavigator _tabs = TabNavigator();
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _feed.start();
    _lifecycle = AppLifecycleListener(
      onShow: () => _feedController.onAppVisibilityChanged(visible: true),
      onHide: () => _feedController.onAppVisibilityChanged(visible: false),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _tabs.dispose();
    _portfolio.dispose();
    _watchlists.dispose();
    _feedController.dispose();
    _quotes.dispose();
    _feed.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<QuoteStore>.value(value: _quotes),
        ChangeNotifierProvider<FeedController>.value(value: _feedController),
        ChangeNotifierProvider<WatchlistController>.value(value: _watchlists),
        ChangeNotifierProvider<PortfolioController>.value(value: _portfolio),
        ChangeNotifierProvider<TabNavigator>.value(value: _tabs),
      ],
      child: MaterialApp(
        title: 'Trading App',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: ThemeMode.dark,
        home: const HomeShell(),
      ),
    );
  }
}

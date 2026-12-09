import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/market/application/feed_controller.dart';
import '../features/market/data/mock_market_feed.dart';
import '../features/market/data/quote_store.dart';
import 'home_shell.dart';
import 'theme.dart';

class TradingApp extends StatefulWidget {
  const TradingApp({super.key, this.feed});

  /// Injectable for tests; defaults to the mock feed.
  final MarketFeed? feed;

  @override
  State<TradingApp> createState() => _TradingAppState();
}

class _TradingAppState extends State<TradingApp> {
  late final MarketFeed _feed = widget.feed ?? MockMarketFeed();
  late final QuoteStore _quotes = QuoteStore(_feed);
  late final FeedController _feedController = FeedController(_feed);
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

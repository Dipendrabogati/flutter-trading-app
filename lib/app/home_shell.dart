import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../features/holdings/presentation/holdings_screen.dart';
import '../features/market/presentation/market_screen.dart';
import '../features/trading/presentation/orders_screen.dart';
import '../features/watchlist/presentation/watchlist_screen.dart';
import 'navigation.dart';

/// Root scaffold with bottom navigation between the main sections.
///
/// [IndexedStack] keeps each tab's state (scroll position, selected
/// watchlist) alive while the user switches tabs. Live rows on hidden tabs
/// stay subscribed, so a tab is never stale when the user returns.
class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  static const _destinations = [
    NavigationDestination(
      icon: Icon(Icons.bookmark_border),
      selectedIcon: Icon(Icons.bookmark),
      label: 'Watchlist',
    ),
    NavigationDestination(icon: Icon(Icons.show_chart), label: 'Markets'),
    NavigationDestination(
      icon: Icon(Icons.work_outline),
      selectedIcon: Icon(Icons.work),
      label: 'Holdings',
    ),
    NavigationDestination(
      icon: Icon(Icons.receipt_long_outlined),
      selectedIcon: Icon(Icons.receipt_long),
      label: 'Orders',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final navigator = context.watch<TabNavigator>();
    final index = navigator.value.index;
    return Scaffold(
      body: IndexedStack(
        index: index,
        children: const [
          WatchlistScreen(),
          MarketScreen(),
          HoldingsScreen(),
          OrdersScreen(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: index,
        onDestinationSelected: (i) => navigator.go(AppTab.values[i]),
        destinations: _destinations,
      ),
    );
  }
}

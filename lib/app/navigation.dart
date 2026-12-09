import 'package:flutter/foundation.dart';

enum AppTab { watchlist, markets, holdings, orders }

/// The selected bottom-navigation tab. Provided at the app root so any
/// screen (e.g. the order confirmation) can switch tabs.
class TabNavigator extends ValueNotifier<AppTab> {
  TabNavigator() : super(AppTab.watchlist);

  void go(AppTab tab) => value = tab;
}

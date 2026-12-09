import 'dart:async';

import 'package:flutter/foundation.dart';

import '../data/mock_market_feed.dart';

/// UI-facing control surface for the market feed: tick rate, pause/resume
/// and a live throughput meter (ticks actually received per second).
class FeedController extends ChangeNotifier {
  FeedController(this._feed) {
    _subscription = _feed.ticks.listen((_) => _ticksThisWindow++);
    _meterTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      throughput.value = _ticksThisWindow;
      _ticksThisWindow = 0;
    });
  }

  final MarketFeed _feed;
  late final StreamSubscription<void> _subscription;
  late final Timer _meterTimer;
  int _ticksThisWindow = 0;

  /// Ticks received across all stocks during the last second.
  final ValueNotifier<int> throughput = ValueNotifier(0);

  /// Paused explicitly by the user (as opposed to the app being backgrounded).
  bool _userPaused = false;

  /// Presets shown in the settings sheet. 5/stock = 50/s overall (stress).
  static const presets = <String, double>{
    'Calm': 0.5,
    'Normal': 1,
    'Busy': 2,
    'Stress': 5,
    'Extreme': 10,
  };

  double get ticksPerSecondPerStock => _feed.ticksPerSecondPerStock;
  double get minRate => MockMarketFeed.minTicksPerSecondPerStock;
  double get maxRate => MockMarketFeed.maxTicksPerSecondPerStock;

  bool get isRunning => _feed.isRunning;
  bool get isPausedByUser => _userPaused;

  set ticksPerSecondPerStock(double value) {
    if (value == _feed.ticksPerSecondPerStock) return;
    _feed.ticksPerSecondPerStock = value;
    notifyListeners();
  }

  void togglePause() {
    _userPaused = !_userPaused;
    _userPaused ? _feed.stop() : _feed.start();
    notifyListeners();
  }

  /// Called on app lifecycle changes. Pausing in the background saves
  /// battery; on return the feed resumes and prices continue from where
  /// the simulated market is, so nothing on screen is stale.
  void onAppVisibilityChanged({required bool visible}) {
    if (_userPaused) return;
    visible ? _feed.start() : _feed.stop();
    notifyListeners();
  }

  @override
  void dispose() {
    _subscription.cancel();
    _meterTimer.cancel();
    throughput.dispose();
    super.dispose();
  }
}

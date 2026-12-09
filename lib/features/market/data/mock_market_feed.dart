import 'dart:async';
import 'dart:math';

import '../../../core/money/money.dart';
import '../domain/quote.dart';
import '../domain/stock.dart';

/// Abstraction over a source of price ticks. The app depends on this, not
/// on the mock, so a real exchange connection could replace it later.
abstract interface class MarketFeed {
  Stream<PriceTick> get ticks;

  /// Average number of ticks per second *per stock*.
  double get ticksPerSecondPerStock;
  set ticksPerSecondPerStock(double value);

  bool get isRunning;
  void start();
  void stop();
  Future<void> dispose();
}

/// Simulated feed: each stock does a random walk in multiples of the
/// 5-paise tick size, with a gentle pull back toward its previous close
/// and a ±10% circuit band so prices stay realistic over long sessions.
///
/// Emission is time-based rather than "one tick per timer fire": on every
/// timer callback it emits however many ticks are due for the elapsed time.
/// That keeps the real rate accurate at stress levels (50–100+ ticks/sec)
/// even when the platform timer fires late.
class MockMarketFeed implements MarketFeed {
  MockMarketFeed({
    List<Stock>? stocks,
    double ticksPerSecondPerStock = defaultTicksPerSecondPerStock,
    Random? random,
    Duration Function()? elapsed,
  }) : _stocks = stocks ?? kStocks,
       _random = random ?? Random(),
       _elapsed = elapsed ?? _stopwatchElapsed() {
    this.ticksPerSecondPerStock = ticksPerSecondPerStock;
    for (final s in _stocks) {
      _prices[s.symbol] = s.referencePrice.paise;
    }
  }

  static const defaultTicksPerSecondPerStock = 1.0;
  static const minTicksPerSecondPerStock = 0.2;
  static const maxTicksPerSecondPerStock = 20.0;

  /// How often the scheduler wakes up. ~60 Hz is plenty: ticks that fall
  /// due between wake-ups are emitted together.
  static const _schedulerInterval = Duration(milliseconds: 16);

  /// Std-dev of a single tick's move as a fraction of price (0.03%).
  static const _volatility = 0.0003;

  /// Strength of the pull back toward the previous close.
  static const _meanReversion = 0.02;

  /// Circuit band around the previous close.
  static const _circuitFraction = 0.10;

  final List<Stock> _stocks;
  final Random _random;
  final Duration Function() _elapsed;
  final Map<String, int> _prices = {};
  final _controller = StreamController<PriceTick>.broadcast();

  Timer? _timer;
  double _rate = defaultTicksPerSecondPerStock;
  int _sequence = 0;

  /// Fractional ticks owed from previous wake-ups.
  double _owed = 0;
  Duration _lastWake = Duration.zero;

  @override
  Stream<PriceTick> get ticks => _controller.stream;

  @override
  double get ticksPerSecondPerStock => _rate;

  @override
  set ticksPerSecondPerStock(double value) {
    _rate = value.clamp(minTicksPerSecondPerStock, maxTicksPerSecondPerStock);
  }

  @override
  bool get isRunning => _timer != null;

  @override
  void start() {
    if (isRunning || _controller.isClosed) return;
    _lastWake = _elapsed();
    _owed = 0;
    _timer = Timer.periodic(_schedulerInterval, (_) => _onWake());
  }

  @override
  void stop() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  Future<void> dispose() async {
    stop();
    await _controller.close();
  }

  /// Current simulated price for [symbol]; used to seed consumers.
  Money currentPrice(String symbol) => Money.fromPaise(_prices[symbol]!);

  void _onWake() {
    final now = _elapsed();
    final seconds =
        (now - _lastWake).inMicroseconds / Duration.microsecondsPerSecond;
    _lastWake = now;

    // Cap the catch-up after long pauses (e.g. debugger, app suspended)
    // so we never dump thousands of ticks in one go.
    _owed = min(_owed + seconds * _rate * _stocks.length, _stocks.length * 2.0);

    final due = _owed.floor();
    _owed -= due;
    for (var i = 0; i < due; i++) {
      _emitOne();
    }
  }

  void _emitOne() {
    final stock = _stocks[_random.nextInt(_stocks.length)];
    final next = _nextPrice(stock);
    _prices[stock.symbol] = next;
    _controller.add(
      PriceTick(
        symbol: stock.symbol,
        price: Money.fromPaise(next),
        sequence: ++_sequence,
      ),
    );
  }

  int _nextPrice(Stock stock) {
    final current = _prices[stock.symbol]!;
    final reference = stock.referencePrice.paise;

    final noise = _gaussian() * _volatility * current;
    final pull = (reference - current) * _meanReversion;
    final moveTicks = ((noise + pull) / tickSizePaise).round();
    final candidate = current + moveTicks * tickSizePaise;

    final band = (reference * _circuitFraction).round();
    final lower = max(tickSizePaise, _roundToTick(reference - band));
    final upper = _roundToTick(reference + band);
    return candidate.clamp(lower, upper);
  }

  static int _roundToTick(int paise) =>
      (paise / tickSizePaise).round() * tickSizePaise;

  /// Standard normal sample (Box–Muller).
  double _gaussian() {
    final u1 = 1.0 - _random.nextDouble(); // (0, 1] avoids log(0)
    final u2 = _random.nextDouble();
    return sqrt(-2 * log(u1)) * cos(2 * pi * u2);
  }

  static Duration Function() _stopwatchElapsed() {
    final watch = Stopwatch()..start();
    return () => watch.elapsed;
  }
}

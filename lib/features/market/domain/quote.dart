import '../../../core/money/money.dart';
import '../../../core/money/percent.dart';

/// A single price update emitted by the market feed.
class PriceTick {
  const PriceTick({
    required this.symbol,
    required this.price,
    required this.sequence,
  });

  final String symbol;
  final Money price;

  /// Monotonically increasing across the whole feed; lets consumers tell
  /// two ticks apart even when the price did not change.
  final int sequence;
}

/// Latest known state of one stock, derived from ticks.
class Quote {
  const Quote({
    required this.symbol,
    required this.ltp,
    required this.previousClose,
    required this.lastMove,
    required this.sequence,
  });

  /// Initial quote before any tick has arrived.
  const Quote.initial({required this.symbol, required this.previousClose})
    : ltp = previousClose,
      lastMove = 0,
      sequence = 0;

  final String symbol;

  /// Last traded price.
  final Money ltp;
  final Money previousClose;

  /// Direction of the most recent tick: 1 up, -1 down, 0 unchanged.
  /// Drives the green/red flash in the UI.
  final int lastMove;

  final int sequence;

  Money get change => ltp - previousClose;
  Percent get changePercent => Percent.ratio(change, previousClose);

  Quote applyTick(PriceTick tick) => Quote(
    symbol: symbol,
    ltp: tick.price,
    previousClose: previousClose,
    lastMove: tick.price.compareTo(ltp).sign,
    sequence: tick.sequence,
  );
}

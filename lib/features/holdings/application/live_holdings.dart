import 'package:flutter/foundation.dart';

import '../../../core/money/money.dart';
import '../../../core/money/percent.dart';
import '../../market/data/quote_store.dart';
import '../../trading/application/portfolio_controller.dart';
import '../../trading/domain/holding.dart';

enum HoldingsSort {
  pnl('P&L', defaultDescending: true),
  symbol('Symbol', defaultDescending: false),
  currentValue('Current value', defaultDescending: true);

  const HoldingsSort(this.label, {required this.defaultDescending});
  final String label;
  final bool defaultDescending;
}

/// Totals across all holdings at one instant.
@immutable
class PortfolioSummary {
  const PortfolioSummary({required this.invested, required this.currentValue});

  static const empty = PortfolioSummary(
    invested: Money.zero,
    currentValue: Money.zero,
  );

  final Money invested;
  final Money currentValue;

  Money get pnl => currentValue - invested;
  Percent get pnlPercent => Percent.ratio(pnl, invested);

  @override
  bool operator ==(Object other) =>
      other is PortfolioSummary &&
      other.invested == invested &&
      other.currentValue == currentValue;

  @override
  int get hashCode => Object.hash(invested, currentValue);
}

/// Combines holdings (from [PortfolioController]) with live prices.
///
/// Two separate outputs keep rebuilds minimal under heavy tick load:
///  * [order] — the sorted symbols. Listeners are notified only when the
///    order (or the set of holdings) actually changes, so the list itself
///    is not rebuilt on every tick. Each row listens to its own quote.
///  * [summary] — totals, recomputed on every tick of a held stock from the
///    same quote values the rows display, so it always equals their sum.
class LiveHoldings extends ChangeNotifier {
  LiveHoldings(this._portfolio, this._quotes) {
    _portfolio.addListener(_onPortfolioChanged);
    _onPortfolioChanged();
  }

  final PortfolioController _portfolio;
  final QuoteStore _quotes;
  Listenable? _priceListenable;

  HoldingsSort _sort = HoldingsSort.pnl;
  bool _descending = HoldingsSort.pnl.defaultDescending;
  List<String> _order = const [];

  final ValueNotifier<PortfolioSummary> summary = ValueNotifier(
    PortfolioSummary.empty,
  );

  HoldingsSort get sort => _sort;
  bool get descending => _descending;

  /// Held symbols in display order.
  List<String> get order => _order;

  Holding? holding(String symbol) => _portfolio.holdingOf(symbol);

  /// Selecting the active sort flips its direction; selecting another one
  /// switches to it with its natural direction.
  void setSort(HoldingsSort sort) {
    if (sort == _sort) {
      _descending = !_descending;
    } else {
      _sort = sort;
      _descending = sort.defaultDescending;
    }
    _recompute(forceNotify: true);
  }

  void _onPortfolioChanged() {
    // Re-subscribe to exactly the held symbols.
    _priceListenable?.removeListener(_onPrice);
    _priceListenable = _quotes.watchAll(_portfolio.holdings.keys)
      ..addListener(_onPrice);
    _recompute(forceNotify: true);
  }

  void _onPrice() => _recompute();

  void _recompute({bool forceNotify = false}) {
    final holdings = _portfolio.holdings.values.toList();

    var invested = Money.zero;
    var current = Money.zero;
    final values = <String, Money>{};
    final pnls = <String, Money>{};
    for (final h in holdings) {
      final ltp = _quotes.ltpOf(h.symbol);
      final value = h.currentValue(ltp);
      values[h.symbol] = value;
      pnls[h.symbol] = value - h.invested;
      invested += h.invested;
      current += value;
    }
    summary.value = PortfolioSummary(invested: invested, currentValue: current);

    int compare(Holding a, Holding b) {
      final byKey = switch (_sort) {
        HoldingsSort.pnl => pnls[a.symbol]!.compareTo(pnls[b.symbol]!),
        HoldingsSort.currentValue => values[a.symbol]!.compareTo(
          values[b.symbol]!,
        ),
        HoldingsSort.symbol => a.symbol.compareTo(b.symbol),
      };
      final directed = _descending ? -byKey : byKey;
      // Stable tie-break so equal rows don't swap back and forth.
      return directed != 0 ? directed : a.symbol.compareTo(b.symbol);
    }

    holdings.sort(compare);
    final next = [for (final h in holdings) h.symbol];
    if (forceNotify || !listEquals(next, _order)) {
      _order = List.unmodifiable(next);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _portfolio.removeListener(_onPortfolioChanged);
    _priceListenable?.removeListener(_onPrice);
    summary.dispose();
    super.dispose();
  }
}

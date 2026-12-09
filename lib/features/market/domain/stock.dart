import '../../../core/money/money.dart';

/// A tradable instrument. The universe is fixed to the 10 stocks below.
class Stock {
  const Stock({
    required this.symbol,
    required this.name,
    required this.referencePrice,
  });

  final String symbol;
  final String name;

  /// Previous close. Day change is measured against this and the mock feed
  /// starts from it.
  final Money referencePrice;
}

/// NSE tick size: every price is a multiple of 5 paise.
const tickSizePaise = 5;

final List<Stock> kStocks = List.unmodifiable([
  Stock(
    symbol: 'RELIANCE',
    name: 'Reliance Industries',
    referencePrice: Money.parse('1452.30'),
  ),
  Stock(
    symbol: 'TCS',
    name: 'Tata Consultancy Services',
    referencePrice: Money.parse('3418.75'),
  ),
  Stock(
    symbol: 'INFY',
    name: 'Infosys',
    referencePrice: Money.parse('1563.40'),
  ),
  Stock(
    symbol: 'HDFCBANK',
    name: 'HDFC Bank',
    referencePrice: Money.parse('1002.15'),
  ),
  Stock(
    symbol: 'ICICIBANK',
    name: 'ICICI Bank',
    referencePrice: Money.parse('1396.60'),
  ),
  Stock(
    symbol: 'SBIN',
    name: 'State Bank of India',
    referencePrice: Money.parse('857.25'),
  ),
  Stock(
    symbol: 'ITC',
    name: 'ITC Limited',
    referencePrice: Money.parse('412.85'),
  ),
  Stock(
    symbol: 'LT',
    name: 'Larsen & Toubro',
    referencePrice: Money.parse('3925.00'),
  ),
  Stock(
    symbol: 'BHARTIARTL',
    name: 'Bharti Airtel',
    referencePrice: Money.parse('2034.50'),
  ),
  Stock(
    symbol: 'AXISBANK',
    name: 'Axis Bank',
    referencePrice: Money.parse('1158.90'),
  ),
]);

final Map<String, Stock> kStocksBySymbol = Map.unmodifiable({
  for (final s in kStocks) s.symbol: s,
});

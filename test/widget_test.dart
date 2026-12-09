import 'package:flutter_test/flutter_test.dart';
import 'package:stock_app/app/app.dart';

void main() {
  testWidgets('app shell shows all four sections', (tester) async {
    await tester.pumpWidget(const TradingApp());

    for (final label in ['Watchlist', 'Markets', 'Holdings', 'Orders']) {
      expect(find.text(label), findsWidgets);
    }
  });
}

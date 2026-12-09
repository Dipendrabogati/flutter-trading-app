import 'dart:math';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stock_app/features/market/data/mock_market_feed.dart';
import 'package:stock_app/features/market/data/quote_store.dart';
import 'package:stock_app/features/market/domain/quote.dart';
import 'package:stock_app/features/market/domain/stock.dart';

void main() {
  MockMarketFeed buildFeed(FakeAsync async, {double rate = 1}) =>
      MockMarketFeed(
        random: Random(42),
        ticksPerSecondPerStock: rate,
        elapsed: () => async.elapsed,
      );

  group('MockMarketFeed', () {
    test('emits at the configured rate, including stress levels', () {
      for (final rate in [1.0, 5.0, 10.0]) {
        fakeAsync((async) {
          final feed = buildFeed(async, rate: rate);
          var count = 0;
          feed.ticks.listen((_) => count++);
          feed.start();
          async.elapse(const Duration(seconds: 10));
          feed.stop();

          final expected = rate * kStocks.length * 10;
          expect(
            count,
            closeTo(expected, expected * 0.02),
            reason: 'rate $rate',
          );
        });
      }
    });

    test('rate can change while running', () {
      fakeAsync((async) {
        final feed = buildFeed(async, rate: 1);
        var count = 0;
        feed.ticks.listen((_) => count++);
        feed.start();
        async.elapse(const Duration(seconds: 1));
        feed.ticksPerSecondPerStock = 5;
        count = 0;
        async.elapse(const Duration(seconds: 2));
        expect(count, closeTo(100, 3));
      });
    });

    test('rate is clamped to the supported range', () {
      fakeAsync((async) {
        final feed = buildFeed(async);
        feed.ticksPerSecondPerStock = 0;
        expect(
          feed.ticksPerSecondPerStock,
          MockMarketFeed.minTicksPerSecondPerStock,
        );
        feed.ticksPerSecondPerStock = 1000;
        expect(
          feed.ticksPerSecondPerStock,
          MockMarketFeed.maxTicksPerSecondPerStock,
        );
      });
    });

    test('prices stay on 5-paise ticks and inside the ±10% band', () {
      fakeAsync((async) {
        final feed = buildFeed(async, rate: 20);
        final ticks = <PriceTick>[];
        feed.ticks.listen(ticks.add);
        feed.start();
        async.elapse(const Duration(minutes: 2));

        expect(ticks, isNotEmpty);
        for (final t in ticks) {
          expect(t.price.paise % tickSizePaise, 0);
          final ref = kStocksBySymbol[t.symbol]!.referencePrice.paise;
          expect(t.price.paise, inInclusiveRange(ref * 0.9 - 5, ref * 1.1 + 5));
        }
      });
    });

    test('stop halts emission', () {
      fakeAsync((async) {
        final feed = buildFeed(async, rate: 5);
        var count = 0;
        feed.ticks.listen((_) => count++);
        feed.start();
        async.elapse(const Duration(seconds: 1));
        feed.stop();
        final atStop = count;
        async.elapse(const Duration(seconds: 5));
        expect(count, atStop);
        expect(feed.isRunning, isFalse);
      });
    });
  });

  group('QuoteStore', () {
    test('notifies only the listeners of the symbol that ticked', () {
      fakeAsync((async) {
        final feed = buildFeed(async, rate: 5);
        final store = QuoteStore(feed);
        final hits = {for (final s in store.symbols) s: 0};
        for (final s in store.symbols) {
          store.watch(s).addListener(() => hits[s] = hits[s]! + 1);
        }
        final perSymbolTicks = {for (final s in store.symbols) s: 0};
        feed.ticks.listen(
          (t) => perSymbolTicks[t.symbol] = perSymbolTicks[t.symbol]! + 1,
        );

        feed.start();
        async.elapse(const Duration(seconds: 5));
        feed.stop();
        async.flushMicrotasks();

        // A listener fires once per tick of its own symbol and never for others
        // (ValueNotifier skips equal values, hence <=).
        for (final s in store.symbols) {
          expect(hits[s], lessThanOrEqualTo(perSymbolTicks[s]!));
          expect(hits[s], greaterThan(0));
        }
      });
    });

    test('quote tracks latest price, change and direction', () {
      fakeAsync((async) {
        final feed = buildFeed(async, rate: 5);
        final store = QuoteStore(feed);
        final last = <String, PriceTick>{};
        feed.ticks.listen((t) => last[t.symbol] = t);

        feed.start();
        async.elapse(const Duration(seconds: 3));
        feed.stop();
        async.flushMicrotasks();

        for (final entry in last.entries) {
          final quote = store.quoteOf(entry.key);
          expect(quote.ltp, entry.value.price);
          expect(quote.ltp, feed.currentPrice(entry.key));
          expect(quote.change, quote.ltp - quote.previousClose);
          expect(quote.lastMove, inInclusiveRange(-1, 1));
        }
      });
    });

    test('unknown symbol is rejected', () {
      fakeAsync((async) {
        final store = QuoteStore(buildFeed(async));
        expect(() => store.watch('NOPE'), throwsArgumentError);
      });
    });
  });
}

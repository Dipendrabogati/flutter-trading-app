import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../trading/presentation/order_ticket_screen.dart';
import '../application/feed_controller.dart';
import '../domain/stock.dart';
import 'widgets/feed_settings_sheet.dart';
import 'widgets/quote_tile.dart';

/// Live market overview of all 10 stocks.
class MarketScreen extends StatelessWidget {
  const MarketScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Markets'),
        actions: [
          const _ThroughputBadge(),
          IconButton(
            tooltip: 'Feed settings',
            icon: const Icon(Icons.tune),
            onPressed: () => FeedSettingsSheet.show(context),
          ),
        ],
      ),
      body: ListView.separated(
        itemCount: kStocks.length,
        separatorBuilder: (_, _) => const Divider(),
        itemBuilder: (context, i) {
          final symbol = kStocks[i].symbol;
          return QuoteTile(
            key: ValueKey(symbol),
            symbol: symbol,
            onTap: () => openOrderTicket(context, symbol),
          );
        },
      ),
    );
  }
}

/// Shows the actual number of ticks received in the last second, so the
/// stress setting can be verified on screen.
class _ThroughputBadge extends StatelessWidget {
  const _ThroughputBadge();

  @override
  Widget build(BuildContext context) {
    final feed = context.read<FeedController>();
    final paused = context.select<FeedController, bool>(
      (f) => f.isPausedByUser,
    );
    final theme = Theme.of(context);
    return ValueListenableBuilder<int>(
      valueListenable: feed.throughput,
      builder: (context, perSecond, _) => Chip(
        visualDensity: VisualDensity.compact,
        avatar: Icon(
          paused ? Icons.pause_circle : Icons.circle,
          size: 12,
          color: paused ? theme.colorScheme.outline : Colors.greenAccent,
        ),
        label: Text(
          paused ? 'Paused' : '$perSecond ticks/s',
          style: theme.textTheme.labelSmall?.copyWith(
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

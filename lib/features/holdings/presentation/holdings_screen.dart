import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/empty_state.dart';
import '../../market/data/quote_store.dart';
import '../../trading/application/portfolio_controller.dart';
import '../../trading/presentation/order_ticket_screen.dart';
import '../application/live_holdings.dart';
import 'widgets/holding_row.dart';
import 'widgets/portfolio_summary_card.dart';

/// Portfolio with live P&L, a summary on top and sorting.
class HoldingsScreen extends StatefulWidget {
  const HoldingsScreen({super.key});

  @override
  State<HoldingsScreen> createState() => _HoldingsScreenState();
}

class _HoldingsScreenState extends State<HoldingsScreen> {
  late final LiveHoldings _live = LiveHoldings(
    context.read<PortfolioController>(),
    context.read<QuoteStore>(),
  );

  @override
  void dispose() {
    _live.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Holdings'),
        actions: [
          _SortMenu(live: _live),
          const _PortfolioMenu(),
        ],
      ),
      body: ListenableBuilder(
        listenable: _live,
        builder: (context, _) {
          final order = _live.order;
          if (order.isEmpty) {
            return EmptyState(
              icon: Icons.work_outline,
              title: 'No holdings yet',
              message:
                  'Buy a stock from your watchlist or the market to see it here '
                  'with live P&L.',
              action: FilledButton.icon(
                onPressed: () =>
                    context.read<TabNavigator>().go(AppTab.markets),
                icon: const Icon(Icons.show_chart),
                label: const Text('Explore markets'),
              ),
            );
          }
          final cash = context.select<PortfolioController, Money>(
            (p) => p.cash,
          );
          return CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: PortfolioSummaryCard(summary: _live.summary, cash: cash),
              ),
              SliverToBoxAdapter(child: _ListHeader(live: _live)),
              SliverList.separated(
                itemCount: order.length,
                separatorBuilder: (_, _) => const Divider(),
                // Lets rows keep their element (and flash state) when the
                // sort order changes.
                findItemIndexCallback: (key) {
                  final i = order.indexOf((key as ValueKey<String>).value);
                  return i < 0 ? null : i;
                },
                itemBuilder: (context, i) {
                  final symbol = order[i];
                  final holding = _live.holding(symbol)!;
                  return HoldingRow(
                    key: ValueKey(symbol),
                    holding: holding,
                    onTap: () => openOrderTicket(context, symbol),
                  );
                },
              ),
              const SliverToBoxAdapter(child: SizedBox(height: 24)),
            ],
          );
        },
      ),
    );
  }
}

class _ListHeader extends StatelessWidget {
  const _ListHeader({required this.live});

  final LiveHoldings live;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '${live.order.length} '
              '${live.order.length == 1 ? 'holding' : 'holdings'}',
              style: theme.textTheme.labelMedium,
            ),
          ),
          Icon(
            live.descending ? Icons.arrow_downward : Icons.arrow_upward,
            size: 14,
            color: theme.colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 4),
          Text(
            'Sorted by ${live.sort.label}',
            style: theme.textTheme.labelMedium,
          ),
        ],
      ),
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.live});

  final LiveHoldings live;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: live,
      builder: (context, _) => PopupMenuButton<HoldingsSort>(
        tooltip: 'Sort holdings',
        icon: const Icon(Icons.sort),
        onSelected: live.setSort,
        itemBuilder: (_) => [
          for (final s in HoldingsSort.values)
            PopupMenuItem(
              value: s,
              child: ListTile(
                leading: Icon(
                  s != live.sort
                      ? null
                      : live.descending
                      ? Icons.arrow_downward
                      : Icons.arrow_upward,
                ),
                title: Text(s.label),
              ),
            ),
        ],
      ),
    );
  }
}

/// Debug: reset wallet, holdings and orders (handy for demos).
class _PortfolioMenu extends StatelessWidget {
  const _PortfolioMenu();

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<void>(
      tooltip: 'Portfolio options',
      itemBuilder: (_) => [
        PopupMenuItem(
          onTap: () => _confirmReset(context),
          child: const ListTile(
            leading: Icon(Icons.restart_alt),
            title: Text('Reset portfolio'),
          ),
        ),
      ],
    );
  }

  static Future<void> _confirmReset(BuildContext context) async {
    final portfolio = context.read<PortfolioController>();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Reset portfolio?'),
        content: const Text(
          'Wallet goes back to ₹10,00,000 and all holdings and orders are '
          'cleared. Watchlists are kept.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (ok ?? false) portfolio.reset();
  }
}

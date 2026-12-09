import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/navigation.dart';
import '../../../app/theme.dart';
import '../application/portfolio_controller.dart';
import '../domain/order.dart';
import 'order_formatting.dart';

/// Shown after a successful order, with the execution details and the
/// resulting wallet balance / position.
class OrderConfirmationScreen extends StatelessWidget {
  const OrderConfirmationScreen({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final portfolio = context.watch<PortfolioController>();
    final holding = portfolio.holdingOf(order.symbol);
    final isBuy = order.side == OrderSide.buy;
    final color = isBuy ? AppColors.gain : AppColors.loss;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Order confirmation'),
        automaticallyImplyLeading: false,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Icon(Icons.check_circle, size: 72, color: color),
            const SizedBox(height: 12),
            Text(
              'Order executed',
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              '${order.side.label} ${order.quantity} × ${order.symbol} '
              '@ ${order.price.format()}',
              textAlign: TextAlign.center,
              style: NumberStyles.primary(context).copyWith(color: color),
            ),
            const SizedBox(height: 24),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    _Row('Order ID', order.id),
                    _Row('Executed at', formatOrderTime(order.executedAt)),
                    _Row('Price (LTP at submit)', order.price.format()),
                    _Row('Quantity', '${order.quantity}'),
                    _Row(
                      isBuy ? 'Amount debited' : 'Amount credited',
                      order.value.format(),
                    ),
                    if (order.realizedPnl != null)
                      _Row(
                        'Realised P&L',
                        order.realizedPnl!.format(showPlus: true),
                        color: AppColors.forSign(order.realizedPnl!.sign),
                      ),
                    const Divider(height: 16),
                    _Row('Wallet balance', portfolio.cash.format()),
                    _Row(
                      'Position now',
                      holding == null
                          ? 'Closed'
                          : '${holding.quantity} @ avg '
                                '${holding.averagePrice.format()}',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: () {
                context.read<TabNavigator>().go(AppTab.holdings);
                Navigator.of(context).pop();
              },
              child: const Text('View holdings'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          const SizedBox(width: 12),
          Flexible(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                value,
                style: NumberStyles.secondary(context).copyWith(
                  fontSize: theme.textTheme.bodyMedium?.fontSize,
                  color: color,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

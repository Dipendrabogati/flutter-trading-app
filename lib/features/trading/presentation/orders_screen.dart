import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../../core/widgets/empty_state.dart';
import '../application/portfolio_controller.dart';
import '../domain/order.dart';
import 'order_formatting.dart';
import 'order_ticket_screen.dart';

/// Order history, newest first, with the wallet balance on top.
class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final portfolio = context.watch<PortfolioController>();
    final orders = portfolio.orders;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Orders'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(36),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Row(
              children: [
                Text('Wallet balance', style: theme.textTheme.labelMedium),
                const SizedBox(width: 12),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(
                      portfolio.cash.format(),
                      key: const ValueKey('wallet-balance'),
                      style: NumberStyles.primary(context),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: orders.isEmpty
          ? const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'Orders you place will appear here.',
            )
          : ListView.separated(
              itemCount: orders.length,
              separatorBuilder: (_, _) => const Divider(),
              itemBuilder: (context, i) =>
                  _OrderRow(key: ValueKey(orders[i].id), order: orders[i]),
            ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({super.key, required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isBuy = order.side == OrderSide.buy;
    final sideColor = isBuy ? AppColors.gain : AppColors.loss;
    final secondary = NumberStyles.secondary(context)
        .copyWith(color: theme.colorScheme.onSurfaceVariant);
    final realized = order.realizedPnl;

    return InkWell(
      onTap: () => openOrderTicket(context, order.symbol, side: order.side),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          children: [
            Container(
              width: 44,
              padding: const EdgeInsets.symmetric(vertical: 4),
              decoration: BoxDecoration(
                color: sideColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                order.side.label,
                textAlign: TextAlign.center,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: sideColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.symbol,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    formatOrderTime(order.executedAt),
                    style: secondary,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  order.value.format(),
                  style: NumberStyles.primary(context),
                ),
                const SizedBox(height: 2),
                Text(
                  '${order.quantity} @ ${order.price.format()}',
                  style: secondary,
                ),
                if (realized != null)
                  Text(
                    'P&L ${realized.format(showPlus: true)}',
                    style: NumberStyles.secondary(context)
                        .copyWith(color: AppColors.forSign(realized.sign)),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

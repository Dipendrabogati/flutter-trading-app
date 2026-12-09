import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../market/presentation/widgets/price_flash.dart';
import '../../../market/presentation/widgets/quote_tile.dart';
import '../../../trading/domain/holding.dart';

/// One position. Static facts (symbol, qty, avg) are built once per
/// portfolio change; the live part (LTP, value, P&L) listens only to this
/// symbol's quote.
class HoldingRow extends StatelessWidget {
  const HoldingRow({super.key, required this.holding, this.onTap});

  final Holding holding;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = NumberStyles.secondary(context)
        .copyWith(color: theme.colorScheme.onSurfaceVariant);

    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: QuoteBuilder(
            symbol: holding.symbol,
            builder: (context, quote) {
              final pnl = holding.pnl(quote.ltp);
              final pnlColor = AppColors.forSign(pnl.sign);
              return Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          holding.symbol,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        pnl.format(showPlus: true),
                        key: ValueKey('pnl-${holding.symbol}'),
                        style: NumberStyles.primary(context)
                            .copyWith(color: pnlColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${holding.quantity} sh · Avg '
                          '${holding.averagePrice.format()}',
                          style: secondary,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Text(
                        holding.pnlPercent(quote.ltp).format(),
                        style: NumberStyles.secondary(context)
                            .copyWith(color: pnlColor),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            children: [
                              Text('LTP ', style: secondary),
                              PriceFlash(
                                symbol: holding.symbol,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Text(
                                    quote.ltp.format(),
                                    style: NumberStyles.secondary(context),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(text: 'Value ', style: secondary),
                                TextSpan(
                                  text: holding
                                      .currentValue(quote.ltp)
                                      .format(),
                                  style: NumberStyles.secondary(context),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

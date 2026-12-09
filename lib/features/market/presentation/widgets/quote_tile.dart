import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme.dart';
import '../../data/quote_store.dart';
import '../../domain/quote.dart';
import '../../domain/stock.dart';
import 'price_flash.dart';

/// Rebuilds [builder] whenever [symbol]'s quote changes, and only then.
class QuoteBuilder extends StatelessWidget {
  const QuoteBuilder({super.key, required this.symbol, required this.builder});

  final String symbol;
  final Widget Function(BuildContext context, Quote quote) builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Quote>(
      valueListenable: context.read<QuoteStore>().watch(symbol),
      builder: (context, quote, _) => builder(context, quote),
    );
  }
}

/// A dense row: symbol + name on the left, flashing LTP and day change on
/// the right. Used by the Markets screen and every watchlist.
///
/// Only the price column listens to ticks; the static left side and the
/// row chrome are built once. The [RepaintBoundary] keeps a flash from
/// repainting neighbouring rows.
class QuoteTile extends StatelessWidget {
  const QuoteTile({
    super.key,
    required this.symbol,
    this.onTap,
    this.leading,
    this.trailing,
  });

  final String symbol;
  final VoidCallback? onTap;
  final Widget? leading;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = kStocksBySymbol[symbol]?.name ?? '';
    return RepaintBoundary(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              if (leading != null) ...[leading!, const SizedBox(width: 8)],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      symbol,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              _LivePrice(symbol: symbol),
              if (trailing != null) ...[const SizedBox(width: 4), trailing!],
            ],
          ),
        ),
      ),
    );
  }
}

class _LivePrice extends StatelessWidget {
  const _LivePrice({required this.symbol});

  final String symbol;

  @override
  Widget build(BuildContext context) {
    return QuoteBuilder(
      symbol: symbol,
      builder: (context, quote) {
        final changeColor = AppColors.forSign(quote.change.sign);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            PriceFlash(
              symbol: symbol,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                child: Text(
                  quote.ltp.format(),
                  style: NumberStyles.primary(context),
                ),
              ),
            ),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Text(
                '${quote.change.format(showPlus: true, symbol: false)}'
                ' (${quote.changePercent.format()})',
                style: NumberStyles.secondary(context)
                    .copyWith(color: changeColor),
              ),
            ),
          ],
        );
      },
    );
  }
}

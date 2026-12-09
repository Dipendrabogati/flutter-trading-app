import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../../core/money/money.dart';
import '../../application/live_holdings.dart';

/// Aggregate totals; rebuilds on its own as prices tick.
class PortfolioSummaryCard extends StatelessWidget {
  const PortfolioSummaryCard({
    super.key,
    required this.summary,
    required this.cash,
  });

  final ValueListenable<PortfolioSummary> summary;
  final Money cash;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: ValueListenableBuilder<PortfolioSummary>(
          valueListenable: summary,
          builder: (context, s, _) {
            final pnlColor = AppColors.forSign(s.pnl.sign);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Total P&L', style: theme.textTheme.labelMedium),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    key: const ValueKey('summary-pnl'),
                    TextSpan(
                      children: [
                        TextSpan(
                          text: s.pnl.format(showPlus: true),
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: pnlColor,
                            fontWeight: FontWeight.w600,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        TextSpan(
                          text: '  ${s.pnlPercent.format()}',
                          style: NumberStyles.primary(context)
                              .copyWith(color: pnlColor),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    _Metric(
                      label: 'Invested',
                      value: s.invested.format(),
                      valueKey: const ValueKey('summary-invested'),
                    ),
                    _Metric(
                      label: 'Current value',
                      value: s.currentValue.format(),
                      valueKey: const ValueKey('summary-current'),
                    ),
                    _Metric(label: 'Cash', value: cash.format()),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric({required this.label, required this.value, this.valueKey});

  final String label;
  final String value;
  final Key? valueKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              key: valueKey,
              style: NumberStyles.secondary(context)
                  .copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

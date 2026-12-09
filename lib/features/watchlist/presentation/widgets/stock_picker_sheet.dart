import 'package:flutter/material.dart';

import '../../../../app/theme.dart';
import '../../../market/domain/stock.dart';
import '../../../market/presentation/widgets/quote_tile.dart';

/// Bottom sheet listing the 10 available stocks with checkboxes.
/// Returns the new selection, or null if dismissed.
class StockPickerSheet extends StatefulWidget {
  const StockPickerSheet({
    super.key,
    required this.initial,
    required this.title,
  });

  final Set<String> initial;
  final String title;

  static Future<Set<String>?> show(
    BuildContext context, {
    required Set<String> initial,
    required String title,
  }) {
    return showModalBottomSheet<Set<String>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => StockPickerSheet(initial: initial, title: title),
    );
  }

  @override
  State<StockPickerSheet> createState() => _StockPickerSheetState();
}

class _StockPickerSheetState extends State<StockPickerSheet> {
  late final Set<String> _selected = {...widget.initial};

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (context, scrollController) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: theme.textTheme.titleMedium,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  '${_selected.length} selected',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: () => Navigator.pop(context, _selected),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView.builder(
              controller: scrollController,
              itemCount: kStocks.length,
              itemBuilder: (context, i) {
                final stock = kStocks[i];
                final checked = _selected.contains(stock.symbol);
                return CheckboxListTile(
                  key: ValueKey(stock.symbol),
                  value: checked,
                  onChanged: (v) => setState(
                    () => v == true
                        ? _selected.add(stock.symbol)
                        : _selected.remove(stock.symbol),
                  ),
                  title: Text(stock.symbol),
                  subtitle: Text(stock.name),
                  secondary: QuoteBuilder(
                    symbol: stock.symbol,
                    builder: (context, q) => Text(
                      q.ltp.format(),
                      style: NumberStyles.secondary(context)
                          .copyWith(color: AppColors.forSign(q.change.sign)),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../app/theme.dart';
import '../../market/domain/quote.dart';
import '../../market/domain/stock.dart';
import '../../market/presentation/widgets/price_flash.dart';
import '../../market/presentation/widgets/quote_tile.dart';
import '../application/portfolio_controller.dart';
import '../domain/order.dart';
import '../domain/order_validation.dart';
import 'order_confirmation_screen.dart';

/// Opens the Buy/Sell ticket pre-filled with [symbol].
Future<void> openOrderTicket(
  BuildContext context,
  String symbol, {
  OrderSide side = OrderSide.buy,
}) {
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => OrderTicketScreen(symbol: symbol, initialSide: side),
    ),
  );
}

/// Market order form for one stock. The LTP, order value and validation
/// all update live as ticks arrive; the order executes at the LTP at the
/// instant of submission.
class OrderTicketScreen extends StatefulWidget {
  const OrderTicketScreen({
    super.key,
    required this.symbol,
    this.initialSide = OrderSide.buy,
  });

  final String symbol;
  final OrderSide initialSide;

  @override
  State<OrderTicketScreen> createState() => _OrderTicketScreenState();
}

class _OrderTicketScreenState extends State<OrderTicketScreen> {
  late OrderSide _side = widget.initialSide;
  final _quantityController = TextEditingController(text: '1');
  QuantityInput _quantity = const QuantityValue(1);

  /// Set when the order was rejected at submit time (e.g. the price moved).
  String? _submitError;
  bool _submitting = false;

  @override
  void dispose() {
    _quantityController.dispose();
    super.dispose();
  }

  void _onQuantityChanged(String text) {
    setState(() {
      _quantity = QuantityInput.parse(text);
      _submitError = null;
    });
  }

  void _setQuantity(int value) {
    final text = '$value';
    _quantityController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    _onQuantityChanged(text);
  }

  void _step(int delta) {
    final current = switch (_quantity) {
      QuantityValue(:final quantity) => quantity,
      QuantityError() => 0,
    };
    _setQuantity(max(1, min(current + delta, maxOrderQuantity)));
  }

  void _submit(int quantity) {
    if (_submitting) return;
    setState(() => _submitting = true);
    final portfolio = context.read<PortfolioController>();
    try {
      final order = portfolio.placeOrder(
        symbol: widget.symbol,
        side: _side,
        quantity: quantity,
      );
      // Fire-and-forget: feedback must never delay navigation.
      unawaited(HapticFeedback.mediumImpact());
      unawaited(
        Navigator.of(context).pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => OrderConfirmationScreen(order: order),
          ),
        ),
      );
    } on OrderRejection catch (e) {
      // Rejected at submit (e.g. the price moved): stay and explain inline.
      setState(() {
        _submitError = e.message;
        _submitting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final stock = kStocksBySymbol[widget.symbol];
    final theme = Theme.of(context);
    final quantityError = switch (_quantity) {
      QuantityError(:final message) => message,
      QuantityValue() => null,
    };

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.symbol),
            if (stock != null)
              Text(
                stock.name,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _LiveQuoteHeader(symbol: widget.symbol),
            const SizedBox(height: 20),
            SegmentedButton<OrderSide>(
              segments: const [
                ButtonSegment(value: OrderSide.buy, label: Text('BUY')),
                ButtonSegment(value: OrderSide.sell, label: Text('SELL')),
              ],
              selected: {_side},
              showSelectedIcon: false,
              style: SegmentedButton.styleFrom(
                selectedBackgroundColor: _sideColor(_side)
                    .withValues(alpha: 0.25),
                selectedForegroundColor: _sideColor(_side),
              ),
              onSelectionChanged: (s) => setState(() {
                _side = s.single;
                _submitError = null;
              }),
            ),
            const SizedBox(height: 20),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconButton.outlined(
                  tooltip: 'Decrease quantity',
                  onPressed: () => _step(-1),
                  icon: const Icon(Icons.remove),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const ValueKey('quantity'),
                    controller: _quantityController,
                    onChanged: _onQuantityChanged,
                    // Signed/decimal keyboards are allowed on purpose: bad
                    // input is explained inline rather than silently eaten.
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                      decimal: true,
                    ),
                    inputFormatters: [LengthLimitingTextInputFormatter(12)],
                    textAlign: TextAlign.center,
                    style: NumberStyles.primary(context),
                    decoration: InputDecoration(
                      labelText: 'Quantity (shares)',
                      border: const OutlineInputBorder(),
                      errorText: quantityError,
                      errorMaxLines: 2,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.outlined(
                  tooltip: 'Increase quantity',
                  onPressed: () => _step(1),
                  icon: const Icon(Icons.add),
                ),
              ],
            ),
            const SizedBox(height: 16),
            // Everything that depends on the live price is rebuilt per tick;
            // the form fields above are not.
            QuoteBuilder(
              symbol: widget.symbol,
              builder: (context, quote) => _LiveOrderSummary(
                symbol: widget.symbol,
                side: _side,
                quote: quote,
                quantity: _quantity,
                submitError: _submitError,
                submitting: _submitting,
                onMax: _setQuantity,
                onSubmit: _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _sideColor(OrderSide side) =>
    side == OrderSide.buy ? AppColors.gain : AppColors.loss;

class _LiveQuoteHeader extends StatelessWidget {
  const _LiveQuoteHeader({required this.symbol});

  final String symbol;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return QuoteBuilder(
      symbol: symbol,
      builder: (context, quote) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PriceFlash(
                  symbol: symbol,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    ),
                    // Scales down rather than overflowing on narrow screens.
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        quote.ltp.format(),
                        key: const ValueKey('ticket-ltp'),
                        style: theme.textTheme.headlineMedium?.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(left: 6, top: 2),
                  child: Text(
                    '${quote.change.format(showPlus: true, symbol: false)} '
                    '(${quote.changePercent.format()}) today',
                    style: NumberStyles.secondary(context)
                        .copyWith(color: AppColors.forSign(quote.change.sign)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Chip(
            visualDensity: VisualDensity.compact,
            avatar: const Icon(Icons.circle, size: 10, color: AppColors.gain),
            label: Text('LIVE', style: theme.textTheme.labelSmall),
          ),
        ],
      ),
    );
  }
}

class _LiveOrderSummary extends StatelessWidget {
  const _LiveOrderSummary({
    required this.symbol,
    required this.side,
    required this.quote,
    required this.quantity,
    required this.submitError,
    required this.submitting,
    required this.onMax,
    required this.onSubmit,
  });

  final String symbol;
  final OrderSide side;
  final Quote quote;
  final QuantityInput quantity;
  final String? submitError;
  final bool submitting;
  final ValueChanged<int> onMax;
  final ValueChanged<int> onSubmit;

  @override
  Widget build(BuildContext context) {
    final portfolio = context.watch<PortfolioController>();
    final theme = Theme.of(context);
    final ltp = quote.ltp;
    final held = portfolio.heldQuantity(symbol);
    final cash = portfolio.cash;

    final qty = switch (quantity) {
      QuantityValue(:final quantity) => quantity,
      QuantityError() => null,
    };
    final orderValue = qty == null ? null : ltp * qty;
    final rule = qty == null
        ? null
        : portfolio.check(symbol: symbol, side: side, quantity: qty, ltp: ltp);
    final error = submitError ?? rule?.message;
    final canSubmit = qty != null && rule == null && !submitting;

    final maxQty = switch (side) {
      OrderSide.buy =>
        ltp.isZero ? 0 : min(cash.paise ~/ ltp.paise, maxOrderQuantity),
      OrderSide.sell => held,
    };
    final balanceAfter = orderValue == null
        ? null
        : side == OrderSide.buy
        ? cash - orderValue
        : cash + orderValue;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                side == OrderSide.buy
                    ? 'You can buy up to $maxQty'
                    : 'You hold $held ${held == 1 ? 'share' : 'shares'}',
                style: theme.textTheme.bodySmall,
              ),
            ),
            TextButton(
              onPressed: maxQty > 0 ? () => onMax(maxQty) : null,
              child: const Text('Max'),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              children: [
                _SummaryRow(label: 'Market price (LTP)', value: ltp.format()),
                _SummaryRow(
                  label: 'Order value',
                  value: orderValue?.format() ?? '—',
                  valueKey: const ValueKey('order-value'),
                  emphasize: true,
                ),
                const Divider(height: 24),
                _SummaryRow(
                  label: 'Available balance',
                  value: cash.format(),
                  valueKey: const ValueKey('available-balance'),
                ),
                if (balanceAfter != null)
                  _SummaryRow(
                    label: 'Balance after order',
                    value: balanceAfter.format(),
                    valueColor: balanceAfter.isNegative
                        ? theme.colorScheme.error
                        : null,
                  ),
              ],
            ),
          ),
        ),
        if (error != null) ...[
          const SizedBox(height: 12),
          _InlineError(message: error),
        ],
        const SizedBox(height: 20),
        FilledButton(
          key: const ValueKey('submit-order'),
          style: FilledButton.styleFrom(
            backgroundColor: _sideColor(side),
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
          ),
          onPressed: canSubmit ? () => onSubmit(qty) : null,
          child: Text(
            qty == null ? side.label : '${side.label} $qty × $symbol',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'Market order · executes at the LTP at the moment you submit.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.valueKey,
    this.emphasize = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final Key? valueKey;
  final bool emphasize;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = emphasize
        ? NumberStyles.primary(context)
        : NumberStyles.secondary(context)
              .copyWith(fontSize: theme.textTheme.bodyMedium?.fontSize);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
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
                key: valueKey,
                style: style.copyWith(color: valueColor),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      key: const ValueKey('order-error'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: scheme.onErrorContainer, size: 20),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: TextStyle(color: scheme.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}

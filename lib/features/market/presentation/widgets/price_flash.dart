import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../app/theme.dart';
import '../../data/quote_store.dart';
import '../../domain/quote.dart';

/// Briefly tints the background of [child] green (up-tick) or red
/// (down-tick) whenever [symbol] receives a price change.
///
/// The flash is driven by an [AnimationController]; only the background
/// box repaints during the fade, the child is not rebuilt.
class PriceFlash extends StatefulWidget {
  const PriceFlash({
    super.key,
    required this.symbol,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(4)),
  });

  final String symbol;
  final Widget child;
  final BorderRadius borderRadius;

  static const duration = Duration(milliseconds: 500);

  @override
  State<PriceFlash> createState() => _PriceFlashState();
}

class _PriceFlashState extends State<PriceFlash>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: PriceFlash.duration,
    value: 1, // Start fully faded (no flash on first build).
  );
  late QuoteStore _store;
  ValueListenable<Quote>? _quote;
  Color _color = AppColors.neutral;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _store = context.read<QuoteStore>();
    _bind();
  }

  @override
  void didUpdateWidget(PriceFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    // If this element is reused for another symbol, re-bind so we never
    // flash with the old symbol's ticks.
    if (oldWidget.symbol != widget.symbol) {
      _controller.value = 1;
      _bind();
    }
  }

  void _bind() {
    final next = _store.watch(widget.symbol);
    if (identical(next, _quote)) return;
    _quote?.removeListener(_onQuote);
    _quote = next..addListener(_onQuote);
  }

  void _onQuote() {
    final move = _quote!.value.lastMove;
    if (move == 0) return;
    _color = AppColors.forSign(move);
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _quote?.removeListener(_onQuote);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final opacity =
            0.35 * (1 - Curves.easeOut.transform(_controller.value));
        return DecoratedBox(
          decoration: BoxDecoration(
            color: _color.withValues(alpha: opacity),
            borderRadius: widget.borderRadius,
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

import '../../../core/money/money.dart';
import 'order.dart';

/// Largest quantity accepted in a single order.
const maxOrderQuantity = 100000;

/// Result of parsing the quantity field: either a value or an error.
sealed class QuantityInput {
  const QuantityInput();

  /// Parses raw text from the quantity field.
  factory QuantityInput.parse(String raw) {
    final text = raw.trim();
    if (text.isEmpty) return const QuantityError('Enter a quantity');
    if (RegExp(r'^-').hasMatch(text)) {
      return const QuantityError('Quantity must be greater than zero');
    }
    if (RegExp(r'^\d+[.,]\d*$').hasMatch(text)) {
      return const QuantityError('Quantity must be a whole number of shares');
    }
    if (!RegExp(r'^\d+$').hasMatch(text)) {
      return const QuantityError('Enter a valid number');
    }
    // Long digit strings would overflow int; anything that long is too big.
    final value = text.length > 9 ? maxOrderQuantity + 1 : int.parse(text);
    if (value <= 0) {
      return const QuantityError('Quantity must be greater than zero');
    }
    if (value > maxOrderQuantity) {
      return const QuantityError('Maximum $maxOrderQuantity shares per order');
    }
    return QuantityValue(value);
  }
}

class QuantityValue extends QuantityInput {
  const QuantityValue(this.quantity);
  final int quantity;
}

class QuantityError extends QuantityInput {
  const QuantityError(this.message);
  final String message;
}

/// Why an order can't be placed. [message] is user-facing.
class OrderRejection implements Exception {
  const OrderRejection(this.message);
  final String message;

  @override
  String toString() => 'OrderRejection: $message';
}

/// Business rules for an order, checked both live in the form and again at
/// submit time (the price may have moved in between).
/// Returns a rejection, or null if the order is valid.
OrderRejection? validateOrder({
  required OrderSide side,
  required int quantity,
  required Money ltp,
  required Money availableCash,
  required int heldQuantity,
}) {
  if (quantity <= 0) {
    return const OrderRejection('Quantity must be greater than zero');
  }
  if (quantity > maxOrderQuantity) {
    return const OrderRejection('Maximum $maxOrderQuantity shares per order');
  }
  if (ltp <= Money.zero) {
    return const OrderRejection('No valid price available');
  }
  switch (side) {
    case OrderSide.buy:
      final value = ltp * quantity;
      if (value > availableCash) {
        return OrderRejection(
          'Insufficient balance: order value ${value.format()} exceeds '
          'available ${availableCash.format()}',
        );
      }
    case OrderSide.sell:
      if (heldQuantity == 0) {
        return const OrderRejection("You don't hold any shares of this stock");
      }
      if (quantity > heldQuantity) {
        return OrderRejection(
          'You can sell at most $heldQuantity '
          '${heldQuantity == 1 ? 'share' : 'shares'}',
        );
      }
  }
  return null;
}

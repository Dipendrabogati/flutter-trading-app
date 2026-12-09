import 'package:flutter/foundation.dart';

import '../../market/domain/stock.dart';

/// A named, ordered list of stock symbols. Immutable.
@immutable
class Watchlist {
  Watchlist({
    required this.id,
    required this.name,
    List<String> symbols = const [],
  }) : symbols = List.unmodifiable(symbols);

  static const maxNameLength = 24;

  final String id;
  final String name;

  /// Order is the user's display order.
  final List<String> symbols;

  bool get isEmpty => symbols.isEmpty;
  bool contains(String symbol) => symbols.contains(symbol);

  Watchlist copyWith({String? name, List<String>? symbols}) => Watchlist(
    id: id,
    name: name ?? this.name,
    symbols: symbols ?? this.symbols,
  );

  Map<String, Object?> toJson() => {'id': id, 'name': name, 'symbols': symbols};

  /// Tolerant parser: unknown or duplicate symbols are dropped rather than
  /// failing the whole load. Returns null if the entry is unusable.
  static Watchlist? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    final rawSymbols = json['symbols'];
    if (id is! String || name is! String) return null;

    final symbols = <String>[];
    if (rawSymbols is List) {
      for (final s in rawSymbols) {
        if (s is String &&
            kStocksBySymbol.containsKey(s) &&
            !symbols.contains(s)) {
          symbols.add(s);
        }
      }
    }
    return Watchlist(id: id, name: name, symbols: symbols);
  }

  @override
  bool operator ==(Object other) =>
      other is Watchlist &&
      other.id == id &&
      other.name == name &&
      listEquals(other.symbols, symbols);

  @override
  int get hashCode => Object.hash(id, name, Object.hashAll(symbols));
}

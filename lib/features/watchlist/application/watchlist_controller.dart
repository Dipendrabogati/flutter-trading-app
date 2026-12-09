import 'package:flutter/foundation.dart';

import '../../market/domain/stock.dart';
import '../data/watchlist_repository.dart';
import '../domain/watchlist.dart';

/// Owns all watchlist state. Every mutation updates memory first (so the UI
/// responds instantly) and then persists the full state.
class WatchlistController extends ChangeNotifier {
  WatchlistController(this._repository) {
    final saved = _repository.loadAll();
    if (saved == null) {
      // First launch: give the user something live to look at.
      _lists = [
        Watchlist(
          id: _newId(),
          name: 'My Watchlist',
          symbols: const ['RELIANCE', 'TCS', 'INFY', 'HDFCBANK', 'SBIN'],
        ),
      ];
      _persist();
    } else {
      _lists = saved;
    }
    final savedSelected = _repository.loadSelectedId();
    _selectedId = _lists.any((l) => l.id == savedSelected)
        ? savedSelected
        : _lists.firstOrNull?.id;
  }

  final WatchlistRepository _repository;
  late List<Watchlist> _lists;
  String? _selectedId;
  int _idCounter = 0;

  /// Last persistence error, if any; surfaced by the UI as a snackbar.
  Object? lastSaveError;

  List<Watchlist> get watchlists => List.unmodifiable(_lists);

  Watchlist? get selected =>
      _lists.where((l) => l.id == _selectedId).firstOrNull;

  int get selectedIndex {
    final i = _lists.indexWhere((l) => l.id == _selectedId);
    return i < 0 ? 0 : i;
  }

  Watchlist? byId(String id) => _lists.where((l) => l.id == id).firstOrNull;

  /// Returns an error message, or null if [name] is acceptable.
  /// [exceptId] lets a rename keep its own current name.
  String? validateName(String name, {String? exceptId}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return 'Name cannot be empty';
    if (trimmed.length > Watchlist.maxNameLength) {
      return 'Use at most ${Watchlist.maxNameLength} characters';
    }
    final clash = _lists.any(
      (l) => l.id != exceptId && l.name.toLowerCase() == trimmed.toLowerCase(),
    );
    if (clash) return 'A watchlist with this name already exists';
    return null;
  }

  /// Creates a watchlist, selects it and returns it.
  /// Throws [ArgumentError] if the name is invalid.
  Watchlist create(String name) {
    _ensureValid(name);
    final list = Watchlist(id: _newId(), name: name.trim());
    _lists = [..._lists, list];
    _selectedId = list.id;
    _commit();
    return list;
  }

  void rename(String id, String name) {
    _ensureValid(name, exceptId: id);
    _update(id, (l) => l.copyWith(name: name.trim()));
  }

  void delete(String id) {
    final index = _lists.indexWhere((l) => l.id == id);
    if (index < 0) return;
    _lists = [..._lists]..removeAt(index);
    if (_selectedId == id) {
      // Select the neighbour, like closing a browser tab.
      _selectedId = _lists.isEmpty
          ? null
          : _lists[index.clamp(0, _lists.length - 1)].id;
    }
    _commit();
  }

  void select(String id) {
    if (_selectedId == id || byId(id) == null) return;
    _selectedId = id;
    notifyListeners();
    _repository.saveSelectedId(id).catchError(_onSaveError);
  }

  /// Makes the membership of [id] equal to [symbols], keeping existing
  /// stocks in their current order and appending new ones at the end.
  void setMembership(String id, Set<String> symbols) {
    _update(id, (l) {
      final kept = l.symbols.where(symbols.contains);
      final added = kStocks
          .map((s) => s.symbol)
          .where((s) => symbols.contains(s) && !l.contains(s));
      return l.copyWith(symbols: [...kept, ...added]);
    });
  }

  void removeSymbol(String id, String symbol) {
    _update(
      id,
      (l) => l.copyWith(symbols: l.symbols.where((s) => s != symbol).toList()),
    );
  }

  /// Re-inserts [symbol] at [index] (used by "Undo" after a removal).
  void insertSymbol(String id, String symbol, int index) {
    _update(id, (l) {
      if (l.contains(symbol)) return l;
      final symbols = [...l.symbols];
      symbols.insert(index.clamp(0, symbols.length), symbol);
      return l.copyWith(symbols: symbols);
    });
  }

  /// Moves the item at [from] so that it ends up at index [to] in the
  /// resulting list (both indices refer to positions, not gaps).
  void move(String id, int from, int to) {
    _update(id, (l) {
      if (from < 0 || from >= l.symbols.length) return l;
      final symbols = [...l.symbols];
      final item = symbols.removeAt(from);
      symbols.insert(to.clamp(0, symbols.length), item);
      return l.copyWith(symbols: symbols);
    });
  }

  void _update(String id, Watchlist Function(Watchlist) change) {
    final index = _lists.indexWhere((l) => l.id == id);
    if (index < 0) return;
    final updated = change(_lists[index]);
    if (updated == _lists[index]) return;
    _lists = [..._lists]..[index] = updated;
    _commit();
  }

  void _ensureValid(String name, {String? exceptId}) {
    final error = validateName(name, exceptId: exceptId);
    if (error != null) throw ArgumentError.value(name, 'name', error);
  }

  void _commit() {
    notifyListeners();
    _persist();
  }

  void _persist() {
    _repository.saveAll(_lists).catchError(_onSaveError);
    _repository.saveSelectedId(_selectedId).catchError(_onSaveError);
  }

  void _onSaveError(Object error) {
    debugPrint('Failed to save watchlists: $error');
    lastSaveError = error;
    notifyListeners();
  }

  String _newId() => '${DateTime.now().microsecondsSinceEpoch}-${_idCounter++}';
}

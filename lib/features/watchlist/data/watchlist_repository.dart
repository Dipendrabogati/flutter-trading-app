import '../../../core/storage/key_value_store.dart';
import '../domain/watchlist.dart';

/// Loads and saves watchlists (and which one is selected).
class WatchlistRepository {
  WatchlistRepository(this._store);

  static const _listsKey = 'watchlists.v1';
  static const _selectedKey = 'watchlists.selected.v1';

  final KeyValueStore _store;

  /// Null on first launch (nothing saved yet), so callers can seed defaults.
  List<Watchlist>? loadAll() {
    final json = _store.readJson(_listsKey);
    if (json is! List) return null;
    return [for (final e in json) ?Watchlist.tryFromJson(e)];
  }

  String? loadSelectedId() => _store.read(_selectedKey);

  Future<void> saveAll(List<Watchlist> lists) =>
      _store.writeJson(_listsKey, [for (final l in lists) l.toJson()]);

  Future<void> saveSelectedId(String? id) =>
      id == null ? _store.remove(_selectedKey) : _store.write(_selectedKey, id);
}

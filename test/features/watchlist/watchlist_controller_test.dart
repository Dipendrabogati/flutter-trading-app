import 'package:flutter_test/flutter_test.dart';
import 'package:stock_app/core/storage/key_value_store.dart';
import 'package:stock_app/features/watchlist/application/watchlist_controller.dart';
import 'package:stock_app/features/watchlist/data/watchlist_repository.dart';
import 'package:stock_app/features/watchlist/domain/watchlist.dart';

void main() {
  late InMemoryKeyValueStore store;

  WatchlistController boot() => WatchlistController(WatchlistRepository(store));

  setUp(() => store = InMemoryKeyValueStore());

  test('first launch seeds one default watchlist', () {
    final c = boot();
    expect(c.watchlists, hasLength(1));
    expect(c.selected, c.watchlists.first);
    expect(c.selected!.symbols, isNotEmpty);
  });

  test('create, rename and delete', () {
    final c = boot();
    final banks = c.create('  Banks ');
    expect(banks.name, 'Banks');
    expect(c.selected!.id, banks.id);
    expect(banks.isEmpty, isTrue);

    c.rename(banks.id, 'PSU Banks');
    expect(c.byId(banks.id)!.name, 'PSU Banks');

    c.delete(banks.id);
    expect(c.byId(banks.id), isNull);
    expect(c.selected, isNotNull); // falls back to a neighbour
  });

  test('name validation', () {
    final c = boot();
    final existing = c.watchlists.first;
    expect(c.validateName(''), isNotNull);
    expect(c.validateName('   '), isNotNull);
    expect(c.validateName('x' * (Watchlist.maxNameLength + 1)), isNotNull);
    expect(c.validateName(existing.name.toUpperCase()), isNotNull);
    expect(c.validateName(existing.name, exceptId: existing.id), isNull);
    expect(() => c.create(''), throwsArgumentError);
  });

  test('deleting the last watchlist leaves nothing selected', () {
    final c = boot();
    c.delete(c.watchlists.first.id);
    expect(c.watchlists, isEmpty);
    expect(c.selected, isNull);
  });

  test('membership keeps existing order and appends new stocks', () {
    final c = boot();
    final id = c.create('Mine').id;
    c.setMembership(id, {'TCS', 'ITC'});
    c.move(id, 1, 0); // ITC, TCS
    c.setMembership(id, {'TCS', 'ITC', 'RELIANCE'});
    expect(c.byId(id)!.symbols, ['ITC', 'TCS', 'RELIANCE']);
    c.setMembership(id, {'RELIANCE'});
    expect(c.byId(id)!.symbols, ['RELIANCE']);
  });

  test('move, remove and undo-insert', () {
    final c = boot();
    final id = c.create('Mine').id;
    c.setMembership(id, {'RELIANCE', 'TCS', 'INFY'}); // in kStocks order
    expect(c.byId(id)!.symbols, ['RELIANCE', 'TCS', 'INFY']);

    c.move(id, 0, 2);
    expect(c.byId(id)!.symbols, ['TCS', 'INFY', 'RELIANCE']);

    c.removeSymbol(id, 'INFY');
    expect(c.byId(id)!.symbols, ['TCS', 'RELIANCE']);

    c.insertSymbol(id, 'INFY', 1);
    expect(c.byId(id)!.symbols, ['TCS', 'INFY', 'RELIANCE']);

    c.move(id, 99, 0); // out of range is ignored
    expect(c.byId(id)!.symbols, ['TCS', 'INFY', 'RELIANCE']);
  });

  test('everything survives a restart', () async {
    final c = boot();
    final id = c.create('Restart me').id;
    c.setMembership(id, {'SBIN', 'LT', 'ITC'}); // SBIN, ITC, LT
    c.move(id, 1, 0); // ITC, SBIN, LT
    c.removeSymbol(id, 'LT');
    await pumpEventQueue();

    final restarted = boot();
    expect(restarted.watchlists, c.watchlists);
    expect(restarted.byId(id)!.symbols, ['ITC', 'SBIN']);
    expect(restarted.selected!.id, id);
  });

  test('corrupt or unknown saved data is handled', () {
    store = InMemoryKeyValueStore({'watchlists.v1': '{not json'});
    expect(boot().watchlists, hasLength(1)); // treated as first launch

    store = InMemoryKeyValueStore({
      'watchlists.v1': '[{"id":"a","name":"A","symbols":["TCS","FAKE","TCS",3]},{"bad":true}]',
    });
    final c = boot();
    expect(c.watchlists, hasLength(1));
    expect(c.watchlists.single.symbols, ['TCS']);
  });
}

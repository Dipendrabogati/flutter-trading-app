import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/empty_state.dart';
import '../../market/presentation/widgets/quote_tile.dart';
import '../application/watchlist_controller.dart';
import '../domain/watchlist.dart';
import 'widgets/stock_picker_sheet.dart';
import 'widgets/watchlist_dialogs.dart';

/// Multiple watchlists shown as chips; the selected one is a reorderable,
/// swipe-to-remove list of live quotes.
class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key, this.onOpenTicket});

  /// Called when a row is tapped; opens the Buy/Sell ticket.
  final void Function(BuildContext context, String symbol)? onOpenTicket;

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WatchlistController>();
    final selected = controller.selected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Watchlist'),
        actions: [
          if (selected != null)
            IconButton(
              tooltip: 'Add stocks',
              icon: const Icon(Icons.playlist_add),
              onPressed: () => _editStocks(context, selected),
            ),
          _WatchlistMenu(selected: selected),
        ],
        bottom: controller.watchlists.isEmpty
            ? null
            : const PreferredSize(
                preferredSize: Size.fromHeight(48),
                child: _WatchlistChips(),
              ),
      ),
      body: switch (selected) {
        null => EmptyState(
          icon: Icons.bookmarks_outlined,
          title: 'No watchlists yet',
          message: 'Create a watchlist to track stocks you care about.',
          action: FilledButton.icon(
            onPressed: () => createWatchlist(context),
            icon: const Icon(Icons.add),
            label: const Text('Create watchlist'),
          ),
        ),
        Watchlist(isEmpty: true) => EmptyState(
          icon: Icons.playlist_add,
          title: '${selected.name} is empty',
          message: 'Add stocks to see their live prices here.',
          action: FilledButton.icon(
            onPressed: () => _editStocks(context, selected),
            icon: const Icon(Icons.add),
            label: const Text('Add stocks'),
          ),
        ),
        _ => _WatchlistBody(
          // A new State per list so drag/dismiss state never leaks
          // between watchlists.
          key: ValueKey(selected.id),
          list: selected,
          onOpenTicket: onOpenTicket,
        ),
      },
    );
  }

  static Future<void> _editStocks(BuildContext context, Watchlist list) async {
    final controller = context.read<WatchlistController>();
    final result = await StockPickerSheet.show(
      context,
      initial: list.symbols.toSet(),
      title: 'Stocks in ${list.name}',
    );
    if (result != null) controller.setMembership(list.id, result);
  }

  static Future<void> createWatchlist(BuildContext context) async {
    final controller = context.read<WatchlistController>();
    final name = await showWatchlistNameDialog(
      context,
      title: 'New watchlist',
      confirmLabel: 'Create',
      validate: controller.validateName,
    );
    if (name != null) controller.create(name);
  }
}

class _WatchlistChips extends StatelessWidget {
  const _WatchlistChips();

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<WatchlistController>();
    final lists = controller.watchlists;
    final selectedId = controller.selected?.id;
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        itemCount: lists.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          if (i == lists.length) {
            return ActionChip(
              avatar: const Icon(Icons.add, size: 18),
              label: const Text('New'),
              onPressed: () => WatchlistScreen.createWatchlist(context),
            );
          }
          final list = lists[i];
          return ChoiceChip(
            key: ValueKey(list.id),
            label: Text('${list.name} (${list.symbols.length})'),
            selected: list.id == selectedId,
            onSelected: (_) => controller.select(list.id),
          );
        },
      ),
    );
  }
}

enum _MenuAction { create, rename, delete }

class _WatchlistMenu extends StatelessWidget {
  const _WatchlistMenu({required this.selected});

  final Watchlist? selected;

  @override
  Widget build(BuildContext context) {
    final list = selected;
    return PopupMenuButton<_MenuAction>(
      tooltip: 'Watchlist options',
      onSelected: (action) async {
        final controller = context.read<WatchlistController>();
        switch (action) {
          case _MenuAction.create:
            await WatchlistScreen.createWatchlist(context);
          case _MenuAction.rename:
            final name = await showWatchlistNameDialog(
              context,
              title: 'Rename watchlist',
              confirmLabel: 'Rename',
              initialName: list!.name,
              validate: (n) => controller.validateName(n, exceptId: list.id),
            );
            if (name != null) controller.rename(list.id, name);
          case _MenuAction.delete:
            if (await confirmDeleteWatchlist(context, list!)) {
              controller.delete(list.id);
            }
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: _MenuAction.create,
          child: ListTile(
            leading: Icon(Icons.add),
            title: Text('New watchlist'),
          ),
        ),
        if (list != null) ...[
          const PopupMenuItem(
            value: _MenuAction.rename,
            child: ListTile(leading: Icon(Icons.edit), title: Text('Rename')),
          ),
          const PopupMenuItem(
            value: _MenuAction.delete,
            child: ListTile(
              leading: Icon(Icons.delete_outline),
              title: Text('Delete'),
            ),
          ),
        ],
      ],
    );
  }
}

class _WatchlistBody extends StatelessWidget {
  const _WatchlistBody({super.key, required this.list, this.onOpenTicket});

  final Watchlist list;
  final void Function(BuildContext context, String symbol)? onOpenTicket;

  @override
  Widget build(BuildContext context) {
    final controller = context.read<WatchlistController>();
    return ReorderableListView.builder(
      buildDefaultDragHandles: false,
      itemCount: list.symbols.length,
      // onReorderItem reports the final index (already adjusted for the
      // removed item), which is exactly what move() expects.
      onReorderItem: (from, to) => controller.move(list.id, from, to),
      itemBuilder: (context, index) {
        final symbol = list.symbols[index];
        // Keyed by symbol: when rows move, each row's element (and its
        // price subscription) moves with it, so a row can never show
        // another stock's ticks.
        return Dismissible(
          key: ValueKey('${list.id}/$symbol'),
          direction: DismissDirection.endToStart,
          background: const _RemoveBackground(),
          onDismissed: (_) => _remove(context, symbol, index),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              QuoteTile(
                key: ValueKey(symbol),
                symbol: symbol,
                onTap: onOpenTicket == null
                    ? null
                    : () => onOpenTicket!(context, symbol),
                trailing: ReorderableDragStartListener(
                  index: index,
                  child: const Padding(
                    padding: EdgeInsets.all(8),
                    child: Icon(Icons.drag_handle, semanticLabel: 'Reorder'),
                  ),
                ),
              ),
              const Divider(),
            ],
          ),
        );
      },
    );
  }

  void _remove(BuildContext context, String symbol, int index) {
    final controller = context.read<WatchlistController>();
    controller.removeSymbol(list.id, symbol);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$symbol removed from ${list.name}'),
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => controller.insertSymbol(list.id, symbol, index),
          ),
        ),
      );
  }
}

class _RemoveBackground extends StatelessWidget {
  const _RemoveBackground();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ColoredBox(
      color: scheme.errorContainer,
      child: Align(
        alignment: Alignment.centerRight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Remove', style: TextStyle(color: scheme.onErrorContainer)),
              const SizedBox(width: 8),
              Icon(Icons.delete_outline, color: scheme.onErrorContainer),
            ],
          ),
        ),
      ),
    );
  }
}

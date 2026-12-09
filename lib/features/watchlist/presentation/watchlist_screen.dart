import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Watchlist')),
      body: const EmptyState(icon: Icons.bookmark_border, title: 'Coming soon'),
    );
  }
}

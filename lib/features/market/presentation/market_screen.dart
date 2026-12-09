import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state.dart';

class MarketScreen extends StatelessWidget {
  const MarketScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Markets')),
      body: const EmptyState(icon: Icons.show_chart, title: 'Coming soon'),
    );
  }
}

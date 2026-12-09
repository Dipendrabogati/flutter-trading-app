import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state.dart';

class HoldingsScreen extends StatelessWidget {
  const HoldingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Holdings')),
      body: const EmptyState(icon: Icons.work_outline, title: 'Coming soon'),
    );
  }
}

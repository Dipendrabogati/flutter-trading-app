import 'package:flutter/material.dart';

import '../../../core/widgets/empty_state.dart';

class OrdersScreen extends StatelessWidget {
  const OrdersScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Orders')),
      body: const EmptyState(
        icon: Icons.receipt_long_outlined,
        title: 'Coming soon',
      ),
    );
  }
}

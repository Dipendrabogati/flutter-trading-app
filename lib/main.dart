import 'package:flutter/material.dart';

import 'app/app.dart';
import 'core/storage/key_value_store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await openKeyValueStore();
  runApp(TradingApp(store: store));
}

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProviderScope(child: ZhbInventoryApp()));
}

class ZhbInventoryApp extends ConsumerWidget {
  const ZhbInventoryApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp(
      title: 'ZHB Inventory',
      theme: AppTheme.light(),
      debugShowCheckedModeBanner: false,
      onGenerateRoute: ref.watch(routerProvider).onGenerateRoute,
    );
  }
}

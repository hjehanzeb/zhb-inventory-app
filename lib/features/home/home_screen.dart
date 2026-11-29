import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/api/api_client.dart' show tokenStorageProvider;
import '../inventory/screens/add_product_screen.dart';
import '../invoicing/screens/live_invoices_screen.dart';
import '../scanner/scanner_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  static const route = '/';

  @override
  Widget build(BuildContext context) {
    final navigator = Navigator.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('ZHB Inventory')),
      drawer: Drawer(
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            const DrawerHeader(
              decoration: BoxDecoration(color: Color(0xFF0F4C81)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text('ZHB Inventory',
                      style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  SizedBox(height: 4),
                  Text('Scan. Add. Invoice.', style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.qr_code_scanner),
              title: const Text('Add Inventory Product'),
              subtitle: const Text('Scan a barcode / QR to add stock'),
              onTap: () {
                navigator.pop();
                _scanThenAddProduct(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.receipt_long),
              title: const Text('Invoice Updates'),
              subtitle: const Text('Add products to live invoices'),
              onTap: () {
                navigator.pop();
                navigator.pushNamed(LiveInvoicesScreen.route);
              },
            ),
            const Divider(),
            const _TokenListTile(),
          ],
        ),
      ),
      body: const _HomeBody(),
    );
  }

  Future<void> _scanThenAddProduct(BuildContext context) async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const ScannerScreen(mode: ScannerMode.addToInventory)),
    );
    if (!context.mounted) return;
    Navigator.of(context).pushNamed(
      AddProductScreen.route,
      arguments: {'barcode': code},
    );
  }
}

class _HomeBody extends StatelessWidget {
  const _HomeBody();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.inventory_2, size: 72, color: theme.colorScheme.primary),
          const SizedBox(height: 16),
          Text('Welcome to ZHB Inventory', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('Open the drawer to add products or update invoices.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              )),
        ],
      ),
    );
  }
}

class _TokenListTile extends ConsumerStatefulWidget {
  const _TokenListTile();

  @override
  ConsumerState<_TokenListTile> createState() => _TokenListTileState();
}

class _TokenListTileState extends ConsumerState<_TokenListTile> {
  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: const Icon(Icons.vpn_key),
      title: const Text('Device token'),
      subtitle: const Text('Tap to change the shared token'),
      onTap: () async {
        final tokens = ref.read(tokenStorageProvider);
        final controller = TextEditingController(text: await tokens.read());
        if (!context.mounted) return;
        final newToken = await showDialog<String>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Device token'),
            content: TextField(
              controller: controller,
              obscureText: true,
              decoration: const InputDecoration(hintText: 'Shared device token'),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.pop(ctx, controller.text.trim()), child: const Text('Save')),
            ],
          ),
        );
        if (newToken != null && newToken.isNotEmpty && newToken != controller.text.trim()) {
          await tokens.write(newToken);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Token saved. Restarts reconnect automatically.')),
            );
          }
        }
      },
    );
  }
}

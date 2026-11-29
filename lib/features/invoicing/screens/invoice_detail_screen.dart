import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/api/api_exception.dart';
import '../../../core/config.dart';
import '../../../core/ws/ws_client.dart';
import '../../inventory/providers.dart';
import '../../inventory/screens/add_product_screen.dart';
import '../../scanner/scanner_screen.dart';
import '../models/invoice.dart';
import '../providers.dart';

class InvoiceDetailScreen extends ConsumerStatefulWidget {
  static const route = '/invoices/detail';

  const InvoiceDetailScreen({super.key, required this.invoiceId});

  final String invoiceId;

  @override
  ConsumerState<InvoiceDetailScreen> createState() =>
      _InvoiceDetailScreenState();
}

class _InvoiceDetailScreenState extends ConsumerState<InvoiceDetailScreen> {
  Timer? _pollTimer;
  Invoice? _invoice;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
    _pollTimer = Timer.periodic(AppConfig.pollInterval, (_) => _refresh(silent: true));
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final invoice =
          await ref.read(invoiceRepositoryProvider).invoice(widget.invoiceId);
      if (!mounted) return;
      setState(() {
        _invoice = invoice;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  /// Scan → lookup in inventory → POST line → UI updates via WS (single
  /// source of truth) with optimistic refresh as backup.
  Future<void> _addProductByScan() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) => const ScannerScreen(mode: ScannerMode.addToInvoice),
      ),
    );
    if (code == null || code.isEmpty || !mounted) return;
    await _addProductWithCode(code);
  }

  Future<void> _addProductWithCode(String code) async {
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(invoiceRepositoryProvider);
    final invRepo = ref.read(inventoryRepositoryProvider);

    try {
      final match = await invRepo.lookup(code);
      if (match == null) {
        if (!mounted) return;
        final goAdd = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Product not found'),
            content: Text(
                '"$code" is not in the inventory.\nAdd it to inventory first?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('No')),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Add to inventory'),
              ),
            ],
          ),
        );
        if (goAdd == true && mounted) {
          Navigator.of(context).pushNamed(AddProductScreen.route, arguments: {
            'barcode': code,
            'returnInvoiceId': widget.invoiceId,
          });
        }
        return;
      }

      final (product, matchedBy) = match;
      // Optimistic: refetch right after POST; WS event (if connected) does
      // the same. Deduped: if the product already has a line, server
      // increments its qty.
      await repo.addLine(widget.invoiceId, product.id);
      await _refresh(silent: true);
      messenger.showSnackBar(SnackBar(
        content: Text(
            '${product.name} added to invoice ${_invoice?.number ?? ''} '
            '(matched by ${matchedBy == 'smart_vision_code' ? 'smart vision code' : 'barcode'})'),
      ));
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(invoiceEventsProvider, (prev, next) {
      final event = next.value;
      if (event != null &&
          (event.invoiceId == null || event.invoiceId == widget.invoiceId)) {
        _refresh(silent: true);
      }
    });

    final invoice = _invoice;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(invoice != null ? 'Invoice ${invoice.number}' : 'Invoice')),
      floatingActionButton: invoice != null && invoice.isLive
          ? FloatingActionButton.extended(
              icon: const Icon(Icons.qr_code_scanner),
              label: const Text('Add Product'),
              onPressed: _addProductByScan,
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: _refresh, child: const Text('Retry')),
                    ],
                  ),
                )
              : invoice == null
                  ? const Center(child: Text('Invoice not found'))
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        _headerCard(invoice, theme),
                        const SizedBox(height: 16),
                        ...invoice.items.asMap().entries.map((e) =>
                            _itemTile(e.key + 1, e.value, theme)),
                        if (invoice.items.isEmpty)
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 32),
                            child: Center(
                              child: Text('No products yet.\n'
                                  'Tap "Add Product" to scan one.',
                                  textAlign: TextAlign.center),
                            ),
                          ),
                        const SizedBox(height: 16),
                        _totalTile(invoice, theme),
                      ],
                    ),
    );
  }

  Widget _headerCard(Invoice invoice, ThemeData theme) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Invoice ${invoice.number}',
                        style: theme.textTheme.titleMedium),
                  ),
                  Chip(
                    label: Text(invoice.status.toUpperCase(),
                        style: const TextStyle(fontSize: 11, color: Colors.white)),
                    backgroundColor: invoice.isLive ? Colors.green : Colors.grey,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
              if (invoice.customerName != null) ...[
                const SizedBox(height: 4),
                Text(invoice.customerName!,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
              ],
            ],
          ),
        ),
      );

  Widget _itemTile(int index, InvoiceItem item, ThemeData theme) => Card(
        child: ListTile(
          leading: Text('$index', style: theme.textTheme.titleSmall),
          title: Text(item.productName),
          subtitle: Text([
            'Qty ${item.qty}',
            'PKR ${item.unitPrice.toStringAsFixed(0)}',
            if (item.discountPercent > 0) '-${item.discountPercent.toStringAsFixed(0)}%',
          ].join(' · ')),
          trailing: Text('PKR ${item.lineTotal.toStringAsFixed(0)}',
              style: theme.textTheme.titleSmall),
        ),
      );

  Widget _totalTile(Invoice invoice, ThemeData theme) => Card(
        color: theme.colorScheme.primaryContainer,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('Total (${invoice.items.length} items)',
                  style: theme.textTheme.titleMedium),
              Text('PKR ${invoice.total.toStringAsFixed(0)}',
                  style: theme.textTheme.titleLarge),
            ],
          ),
        ),
      );
}

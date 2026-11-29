import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config.dart';
import '../../../core/ws/ws_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/invoice.dart';
import '../providers.dart';
import 'invoice_detail_screen.dart';

/// Live invoices coming from the ZHB Workshop web app.
/// Refreshed by: pull-to-refresh, 10s polling fallback, and WebSocket events.
class LiveInvoicesScreen extends ConsumerStatefulWidget {
  const LiveInvoicesScreen({super.key});

  static const route = '/invoices';

  @override
  ConsumerState<LiveInvoicesScreen> createState() => _LiveInvoicesScreenState();
}

class _LiveInvoicesScreenState extends ConsumerState<LiveInvoicesScreen> {
  Timer? _pollTimer;
  List<Invoice> _invoices = const [];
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
      final invoices = await ref.read(invoiceRepositoryProvider).liveInvoices();
      if (!mounted) return;
      setState(() {
        _invoices = invoices;
        _error = null;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
    } finally {
      if (mounted && !silent) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // WebSocket events trigger immediate refresh (polling is the fallback).
    ref.listen(invoiceEventsProvider, (prev, next) {
      final event = next.value;
      if (event != null) _refresh(silent: true);
    });

    return Scaffold(
      appBar: AppBar(title: const Text('Live Invoices')),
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
              : _invoices.isEmpty
                  ? const Center(child: Text('No live invoices right now.\n'
                      'Create one in the ZHB Workshop web app.'))
                  : RefreshIndicator(
                      onRefresh: () => _refresh(),
                      child: ListView.separated(
                        padding: const EdgeInsets.all(12),
                        itemCount: _invoices.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (context, i) {
                          final inv = _invoices[i];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: inv.isLive
                                    ? Colors.green.shade100
                                    : Colors.grey.shade300,
                                child: Icon(Icons.receipt_long,
                                    color: inv.isLive
                                        ? Colors.green.shade800
                                        : Colors.grey),
                              ),
                              title: Text('Invoice ${inv.number}'),
                              subtitle: Text([
                                if (inv.customerName != null) inv.customerName!,
                                '${inv.items.length} items',
                                'PKR ${inv.total.toStringAsFixed(0)}',
                              ].join(' · ')),
                              trailing: const Icon(Icons.chevron_right),
                              onTap: () => Navigator.of(context)
                                  .pushNamed(InvoiceDetailScreen.route,
                                      arguments: inv.id),
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

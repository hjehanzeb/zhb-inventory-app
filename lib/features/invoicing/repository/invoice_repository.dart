import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/invoice.dart';

class InvoiceRepository {
  InvoiceRepository(this._api);

  final ApiClient _api;

  Future<List<Invoice>> liveInvoices() async {
    final data = await _api.get('/invoices', query: {'status': 'live'});
    if (data is List) {
      return data
          .map((e) => Invoice.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
    }
    if (data is Map && data['data'] is List) {
      return (data['data'] as List)
          .map((e) => Invoice.fromJson((e as Map).cast<String, dynamic>()))
          .toList();
    }
    throw ApiException('Unexpected response shape from /invoices');
  }

  Future<Invoice> invoice(String id) async {
    final data = await _api.get('/invoices/$id');
    if (data is Map) {
      final inner = data['invoice'] ?? data['data'] ?? data;
      return Invoice.fromJson((inner as Map).cast<String, dynamic>());
    }
    throw ApiException('Unexpected response shape from /invoices/$id');
  }

  /// Adds a scanned product line to a live invoice.
  /// Server checks the product exists in inventory and is live-updated;
  /// the web app sees it immediately via its own WS channel.
  Future<Invoice> addLine(String invoiceId, String productId,
      {int qty = 1}) async {
    final data = await _api.post('/invoices/$invoiceId/lines', body: {
      'product_id': productId,
      'qty': qty,
    });
    if (data is Map) {
      final invoiceJson =
          data['invoice'] ?? data['data'] ?? (data['id'] != null ? data : null);
      if (invoiceJson is Map) {
        return Invoice.fromJson(invoiceJson.cast<String, dynamic>());
      }
    }
    // Server didn't echo the invoice — caller should refetch.
    return invoice(invoiceId);
  }
}

double _num(dynamic v) =>
    v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

int _int(dynamic v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

DateTime? _date(dynamic v) => v == null ? null : DateTime.tryParse(v.toString());

class Invoice {
  Invoice({
    required this.id,
    required this.number,
    required this.status,
    this.customerName,
    required this.total,
    required this.items,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String number;
  final String status; // live | finalized | ...
  final String? customerName;
  final double total;
  final List<InvoiceItem> items;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  bool get isLive => status.toLowerCase() == 'live';

  factory Invoice.fromJson(Map<String, dynamic> json) => Invoice(
        id: json['id']?.toString() ?? '',
        number:
            (json['number'] ?? json['invoice_number'] ?? json['id'] ?? '')
                .toString(),
        status: json['status']?.toString() ?? '',
        customerName: (json['customer_name'] ??
                (json['customer'] is Map ? json['customer']['name'] : null))
            ?.toString(),
        total: _num(json['total'] ?? json['grand_total']),
        items: ((json['items'] ?? json['lines']) as List? ?? const [])
            .map((e) => InvoiceItem.fromJson((e as Map).cast<String, dynamic>()))
            .toList(),
        createdAt: _date(json['created_at']),
        updatedAt: _date(json['updated_at']),
      );
}

class InvoiceItem {
  InvoiceItem({
    required this.id,
    this.productId,
    required this.productName,
    this.barcode,
    required this.qty,
    required this.unitPrice,
    this.discountPercent = 0,
    required this.lineTotal,
  });

  final String id;
  final String? productId;
  final String productName;
  final String? barcode;
  final int qty;
  final double unitPrice;
  final double discountPercent;
  final double lineTotal;

  factory InvoiceItem.fromJson(Map<String, dynamic> json) => InvoiceItem(
        id: json['id']?.toString() ?? '',
        productId: json['product_id']?.toString(),
        productName: (json['product_name'] ??
                (json['product'] is Map ? json['product']['name'] : null) ??
                '')
            .toString(),
        barcode: json['barcode']?.toString(),
        qty: _int(json['qty'] ?? json['quantity']),
        unitPrice: _num(json['unit_price'] ?? json['price']),
        discountPercent: _num(json['discount_percent'] ?? json['discount']),
        lineTotal: _num(json['line_total'] ?? json['total']),
      );
}

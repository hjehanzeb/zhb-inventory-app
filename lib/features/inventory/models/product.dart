class Product {
  Product({
    required this.id,
    required this.name,
    this.brand,
    this.category,
    this.sku,
    this.partNumber,
    this.barcode,
    this.smartVisionCode,
    this.purchasePrice = 0,
    this.sellingPrice = 0,
    this.defaultDiscountPercent = 0,
    this.stock = 0,
    this.minStockAlertLevel = 0,
    this.supplier,
    this.photos = const [],
  });

  final String id;
  final String name;
  final String? brand;
  final String? category;
  final String? sku;
  final String? partNumber;
  final String? barcode;
  final String? smartVisionCode;
  final double purchasePrice;
  final double sellingPrice;
  final double defaultDiscountPercent;
  final int stock;
  final int minStockAlertLevel;
  final String? supplier;
  final List<String> photos;

  static double _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

  static int _int(dynamic v) =>
      v is num ? v.toInt() : int.tryParse('$v') ?? 0;

  factory Product.fromJson(Map<String, dynamic> json) => Product(
        id: json['id']?.toString() ?? '',
        name: (json['name'] ?? '') as String,
        brand: json['brand']?.toString(),
        category: json['category']?.toString(),
        sku: json['sku']?.toString(),
        partNumber: json['part_number']?.toString(),
        barcode: json['barcode']?.toString(),
        smartVisionCode: json['smart_vision_code']?.toString(),
        purchasePrice: _num(json['purchase_price']),
        sellingPrice: _num(json['selling_price']),
        defaultDiscountPercent: _num(json['default_discount_percent']),
        stock: _int(json['stock'] ?? json['quantity'] ?? json['opening_quantity']),
        minStockAlertLevel: _int(json['min_stock_alert_level']),
        supplier: json['supplier']?.toString(),
        photos: ((json['photos'] ?? json['photo_urls']) as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
      );
}

/// Response of POST /inventory/products — the backend dedupes by barcode:
/// matching barcode -> stock is added to the existing product.
class AddProductResult {
  AddProductResult({
    required this.created,
    required this.productId,
    required this.quantityAdded,
    required this.stock,
  });

  final bool created;
  final String productId;
  final int quantityAdded;
  final int stock;

  factory AddProductResult.fromJson(Map<String, dynamic> json) => AddProductResult(
        created: json['created'] == true,
        productId: json['product_id']?.toString() ?? '',
        quantityAdded: Product._int(json['quantity_added']),
        stock: Product._int(json['stock']),
      );
}

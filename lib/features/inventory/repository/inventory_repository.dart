import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/product.dart';

class InventoryRepository {
  InventoryRepository(this._api);

  final ApiClient _api;

  /// Creates a product, or — when the barcode already exists — adds the
  /// opening quantity to the existing product's stock and links the barcode.
  Future<AddProductResult> createProduct(Map<String, dynamic> payload) async {
    final data = await _api.post('/inventory/products', body: payload);
    return AddProductResult.fromJson((data as Map).cast<String, dynamic>());
  }

  /// Matches by barcode OR smart vision code (4-6 digit handwritten marker).
  /// Returns null product if nothing matches.
  Future<(Product, String matchedBy)?> lookup(String code) async {
    final data = await _api
        .get('/inventory/products/lookup', query: {'code': code});
    final productJson = (data is Map ? data['product'] : data);
    if (productJson is! Map) return null;
    return (
      Product.fromJson(productJson.cast<String, dynamic>()),
      (data as Map)['matched_by']?.toString() ?? 'code',
    );
  }

  /// Supplier list for the dropdown. Falls back to the static default.
  Future<List<String>> suppliers() async {
    try {
      final data = await _api.get('/inventory/suppliers');
      if (data is List) {
        final names = data
            .map((e) => e is Map ? (e['name'] ?? e['supplier']).toString() : e.toString())
            .where((n) => n.isNotEmpty)
            .toList();
        if (names.isNotEmpty) return names;
      }
    } on ApiException {
      // Endpoint optional; fall through to default.
    }
    return const ['None / Direct'];
  }

  /// Uploads a product photo and returns its public URL.
  Future<String> uploadPhoto(String filePath) async {
    final data = await _api.upload('/inventory/uploads', filePath);
    if (data is Map) {
      final url = data['url'] ?? data['photo_url'];
      if (url != null) return url.toString();
    }
    throw ApiException('Upload response missing photo URL');
  }
}

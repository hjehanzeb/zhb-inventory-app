import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/api/api_exception.dart';
import '../../scanner/scanner_screen.dart';
import '../providers.dart';

const _categories = [
  'Oil Filter',
  'Oil',
  'Air Filter',
  'Brake Pad',
  'Spark Plug',
  'Battery',
  'Cabin Filter',
  'Belts',
  'Bulbs',
  'Other',
];

class AddProductScreen extends ConsumerStatefulWidget {
  static const route = '/inventory/new';

  const AddProductScreen({
    super.key,
    this.initialBarcode,
    this.returnInvoiceId,
  });

  final String? initialBarcode;

  /// When set (scanned from an invoice), we offer to jump back and add the
  /// newly created product to that invoice after saving.
  final String? returnInvoiceId;

  @override
  ConsumerState<AddProductScreen> createState() => _AddProductScreenState();
}

class _AddProductScreenState extends ConsumerState<AddProductScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  final _brand = TextEditingController();
  final _sku = TextEditingController();
  final _partNumber = TextEditingController();
  final _barcode = TextEditingController();
  final _smartVisionCode = TextEditingController();
  final _purchasePrice = TextEditingController(text: '0');
  final _sellingPrice = TextEditingController(text: '0');
  final _discount = TextEditingController(text: '0');
  final _openingQty = TextEditingController(text: '0');
  final _minStock = TextEditingController(text: '5');

  String _category = _categories.first;
  List<String> _suppliers = const ['None / Direct'];
  String _supplier = 'None / Direct';
  bool _submitting = false;

  final List<_PhotoEntry> _photos = [];
  final _urlController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _barcode.text = widget.initialBarcode ?? '';
    _name = TextEditingController();
    _loadSuppliers();
  }

  Future<void> _loadSuppliers() async {
    try {
      final suppliers =
          await ref.read(inventoryRepositoryProvider).suppliers();
      if (!mounted) return;
      setState(() {
        _suppliers = suppliers.contains('None / Direct')
            ? suppliers
            : ['None / Direct', ...suppliers];
      });
    } on ApiException {
      // Keep default.
    }
  }

  bool get _canAddMorePhotos => _photos.length < 10;

  Future<void> _pickImages() async {
    if (!_canAddMorePhotos) return;
    final picker = ImagePicker();
    final remaining = 10 - _photos.length;
    final picked = await picker.pickMultiImage(limit: remaining);
    setState(() => _photos.addAll(picked.map(_PhotoEntry.file)));
  }

  Future<void> _takePhoto() async {
    if (!_canAddMorePhotos) return;
    final picker = ImagePicker();
    final picked =
        await picker.pickImage(source: ImageSource.camera, maxWidth: 1920);
    if (picked != null) setState(() => _photos.add(_PhotoEntry.file(picked)));
  }

  void _addUrl() {
    final url = _urlController.text.trim();
    final uri = Uri.tryParse(url);
    if (url.isEmpty || uri == null || !uri.hasScheme) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Paste a valid https:// image link')),
      );
      return;
    }
    if (!_canAddMorePhotos) return;
    setState(() {
      _photos.add(_PhotoEntry.url(url));
      _urlController.clear();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _submitting = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final repo = ref.read(inventoryRepositoryProvider);

    try {
      // Upload gallery/camera photos first; URLs are used as-is.
      final photoUrls = <String>[];
      for (final entry in _photos.where((p) => p.file != null)) {
        photoUrls.add(await repo.uploadPhoto(entry.file!.path));
      }
      photoUrls.addAll(_photos.where((p) => p.url != null).map((p) => p.url!));

      final result = await repo.createProduct({
        'name': _name.text.trim(),
        'brand': _brand.text.trim(),
        'category': _category,
        'sku': _sku.text.trim(),
        'part_number': _partNumber.text.trim(),
        'barcode': _barcode.text.trim(),
        'smart_vision_code': _smartVisionCode.text.trim(),
        'purchase_price': num.tryParse(_purchasePrice.text) ?? 0,
        'selling_price': num.tryParse(_sellingPrice.text) ?? 0,
        'default_discount_percent': num.tryParse(_discount.text) ?? 0,
        'opening_quantity': int.tryParse(_openingQty.text) ?? 0,
        'min_stock_alert_level': int.tryParse(_minStock.text) ?? 0,
        'supplier': _supplier == 'None / Direct' ? null : _supplier,
        'photos': photoUrls,
      });

      if (!mounted) return;
      if (widget.returnInvoiceId != null && result.created) {
        // Scanned from an invoice: offer to add it right away.
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Product added'),
            content: Text(
                '${_name.text.trim()} was created. Add it to the invoice now?'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Later')),
              FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Add to invoice')),
            ],
          ),
        );
      } else {
        messenger.showSnackBar(SnackBar(
          content: Text(result.created
              ? 'Product created with stock ${result.stock}'
              : 'Barcode already exists — stock increased by '
                  '${result.quantityAdded} (now ${result.stock})'),
        ));
      }
      nav.pop();
    } on ApiException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Add New Inventory Product'),
        actions: [
          TextButton(
            onPressed: _submitting ? null : _submit,
            child: _submitting
                ? const SizedBox(
                    width: 18, height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Text('Save'),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _sectionLabel('Details'),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(
                labelText: 'Product Name *',
                hintText: 'e.g., Shell Helix Ultra 5W-30 4L',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _brand,
              decoration: const InputDecoration(
                labelText: 'Brand *',
                hintText: 'Shell / Mobil 1 / Liqui Moly',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _category,
              decoration: const InputDecoration(labelText: 'Category *'),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _category = v ?? _category),
            ),
            const SizedBox(height: 20),
            _sectionLabel('Codes'),
            TextFormField(
              controller: _sku,
              decoration: const InputDecoration(
                labelText: 'SKU *',
                hintText: 'ZHB-12925',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _partNumber,
              decoration: const InputDecoration(labelText: 'Part Number'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _barcode,
              decoration: InputDecoration(
                labelText: 'Barcode',
                helperText:
                    'Products with the same barcode share stock (deduped by barcode)',
                suffixIcon: IconButton(
                  icon: const Icon(Icons.qr_code_scanner),
                  tooltip: 'Scan barcode',
                  onPressed: () async {
                    final code = await Navigator.of(context)
                        .push<String>(MaterialPageRoute(
                      builder: (_) => const ScannerScreen(
                          mode: ScannerMode.addToInventory),
                    ));
                    if (code != null && code.isNotEmpty) {
                      _barcode.text = code;
                    }
                  },
                ),
              ),
              onFieldSubmitted: (_) {},
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _smartVisionCode,
              decoration: const InputDecoration(
                labelText: 'Smart Vision Code (4-6 Digits)',
                hintText: 'e.g. 4829',
                helperText:
                    'Handwritten marker code for camera scanning (unique per product)',
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                if (v == null || v.trim().isEmpty) return null; // optional
                final t = v.trim();
                if (int.tryParse(t) == null || t.length < 4 || t.length > 6) {
                  return 'Must be 4-6 digits';
                }
                return null;
              },
            ),
            const SizedBox(height: 20),
            _sectionLabel('Pricing'),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _purchasePrice,
                  decoration: const InputDecoration(
                      labelText: 'Purchase Price (PKR) *'),
                  keyboardType: TextInputType.number,
                  validator: (v) => (num.tryParse(v ?? '') == null)
                      ? 'Required'
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _sellingPrice,
                  decoration:
                      const InputDecoration(labelText: 'Selling Price (PKR) *'),
                  keyboardType: TextInputType.number,
                  validator: (v) => (num.tryParse(v ?? '') == null)
                      ? 'Required'
                      : null,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            TextFormField(
              controller: _discount,
              decoration:
                  const InputDecoration(labelText: 'Default Part Discount (%)'),
              keyboardType: TextInputType.number,
            ),
            const SizedBox(height: 20),
            _sectionLabel('Stock'),
            Row(children: [
              Expanded(
                child: TextFormField(
                  controller: _openingQty,
                  decoration:
                      const InputDecoration(labelText: 'Opening Quantity *'),
                  keyboardType: TextInputType.number,
                  validator: (v) => (int.tryParse(v ?? '') == null)
                      ? 'Required'
                      : null,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: _minStock,
                  decoration: const InputDecoration(
                      labelText: 'Min Stock Alert Level *'),
                  keyboardType: TextInputType.number,
                  validator: (v) => (int.tryParse(v ?? '') == null)
                      ? 'Required'
                      : null,
                ),
              ),
            ]),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _supplier,
              decoration: const InputDecoration(labelText: 'Supplier'),
              items: _suppliers
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) => setState(() => _supplier = v ?? _supplier),
            ),
            const SizedBox(height: 20),
            _sectionLabel('Product Photos (Gallery / Camera) '
                '(${_photos.length}/10)'),
            Row(
              children: [
                FilledButton.tonalIcon(
                  onPressed: _pickImages,
                  icon: const Icon(Icons.upload),
                  label: const Text('Upload Image'),
                ),
                const SizedBox(width: 12),
                OutlinedButton.icon(
                  onPressed: _takePhoto,
                  icon: const Icon(Icons.photo_camera),
                  label: const Text('Take Photo'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text('JPG, JPEG, PNG, WEBP · up to 10 photos · first photo is '
                'the main catalogue image',
                style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            if (_photos.isNotEmpty) ...[
              GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: _photos.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                  childAspectRatio: 0.85,
                ),
                itemBuilder: (context, i) {
                  final entry = _photos[i];
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: theme.colorScheme.surfaceContainerHighest,
                        ),
                        child: entry.file != null
                            ? Image.file(File(entry.file!.path), fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image))
                            : Image.network(entry.url!, fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => const Icon(Icons.broken_image)),
                      ),
                      if (i == 0)
                        Positioned(
                          left: 4, top: 4,
                          child: Chip(
                            label: const Text('Main', style: TextStyle(fontSize: 10)),
                            visualDensity: VisualDensity.compact,
                            backgroundColor:
                                theme.colorScheme.primary.withValues(alpha: 0.85),
                            labelStyle: const TextStyle(color: Colors.white),
                          ),
                        ),
                      Positioned(
                        right: 0, top: 0,
                        child: IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.cancel, color: Colors.red),
                          onPressed: () => setState(() => _photos.removeAt(i)),
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 12),
            ],
            TextFormField(
              controller: _urlController,
              decoration: InputDecoration(
                hintText: 'Or paste an https:// image link',
                suffixText: 'Add URL',
                // IconButton is not const, so InputDecoration can't be const.
                suffixIcon: IconButton(
                  icon: const Icon(Icons.add_link),
                  onPressed: _addUrl,
                ),
              ),
              onFieldSubmitted: (_) => _addUrl(),
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: _submitting ? null : _submit,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: _submitting
                    ? const SizedBox(
                        width: 20, height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Add Product'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      );
}

class _PhotoEntry {
  _PhotoEntry.file(XFile this.file) : url = null;
  _PhotoEntry.url(String this.url) : file = null;

  final XFile? file;
  final String? url;
}

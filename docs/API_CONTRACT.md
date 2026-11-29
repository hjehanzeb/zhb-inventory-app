# ZHB Inventory API Contract (consumed by the Flutter app)

The Flutter app (this repo) consumes these endpoints. The backend is a separate
project — this document is the source of truth for what the app expects.

**Auth:** all HTTP requests carry `Authorization: Bearer <device_token>` (one
shared token for all staff devices; changeable in the app's drawer → Device
token). The WebSocket connects with `?token=<device_token>`.

## HTTP Endpoints (base: `{API_BASE_URL}`)

### 1. Create inventory product (barcode-dedupe)
`POST /inventory/products`

Body:
```json
{
  "name": "Shell Helix Ultra 5W-30 4L",   // required
  "brand": "Shell",                        // required
  "category": "Oil Filter",                // required
  "sku": "ZHB-12925",                      // required
  "part_number": "",
  "barcode": "8712345678901",              // optional — KEY FOR DEDUPE
  "smart_vision_code": "4829",             // optional, 4-6 digits, unique
  "purchase_price": 5000,
  "selling_price": 6500,
  "default_discount_percent": 0,
  "opening_quantity": 10,
  "min_stock_alert_level": 5,
  "supplier": "Shell Distributor",         // null = "None / Direct"
  "photos": ["https://.../photo1.jpg"]
}
```

**Dedupe rule (barcode match):**
- If `barcode` matches an existing product → do NOT create a new product.
  Add `opening_quantity` to that product's stock and keep the barcode
  association, so invoicing always deducts from the correct product.
- If `barcode` is empty or new → create the product.
- Products without a barcode are never merged; they are matched in invoicing
  by `smart_vision_code` only.

Response:
```json
{
  "created": false,
  "product_id": "42",
  "quantity_added": 10,
  "stock": 55
}
```

### 2. Lookup a scanned code
`GET /inventory/products/lookup?code=<scanned value>`

Matches `barcode` OR `smart_vision_code`. Response (404 / `{"product": null}`
when not found):
```json
{
  "product": { "id": "42", "name": "...", "stock": 55, "selling_price": 6500, "..." : "..." },
  "matched_by": "barcode"          // or "smart_vision_code"
}
```

### 3. Suppliers (for the add-product dropdown)
`GET /inventory/suppliers` → `["None / Direct", "Shell Distributor", ...]`
(App falls back to `["None / Direct"]` if this endpoint is absent.)

### 4. Photo upload
`POST /inventory/uploads` (multipart field: `file`) → `{ "url": "https://..." }`
Public URL is stored with the product.

### 5. Live invoices
`GET /invoices?status=live`
```json
[{
  "id": "1041", "number": "INV-1041", "status": "live",
  "customer_name": "Kamran Traders",
  "total": 24300,
  "items": [{
    "id": "l1", "product_id": "42", "product_name": "Shell Helix Ultra 5W-30 4L",
    "barcode": "8712345678901", "qty": 2, "unit_price": 6500,
    "discount_percent": 0, "line_total": 13000
  }],
  "created_at": "2026-11-28T10:00:00Z", "updated_at": "2026-11-28T10:05:00Z"
}]
```

### 6. Invoice detail
`GET /invoices/{id}` → single invoice object (same shape).

### 7. Add scanned product to a live invoice
`POST /invoices/{id}/lines`
```json
{ "product_id": "42", "qty": 1 }
```
Server rules: invoice must be `live`; product must exist in inventory; if the
product already has a line, **increment qty** instead of duplicating. Stock is
deducted at invoice finalization. Respond with the updated invoice
(`{"invoice": {...}}` or the invoice object directly).

## WebSocket
`GET {WS_URL}?token=<device_token>` — server pushes JSON frames:
```json
{ "event": "invoice.line_added", "data": { "invoice_id": "1041", "line": { ... } } }
```
Events consumed by the app: `invoice.created`, `invoice.updated`,
`invoice.line_added`, `invoice.finalized`.
`invoice_id` (or `id` in data) is used to filter which screens refresh.
The app auto-reconnects and also polls every 10s as a fallback.

## Build-time config (dart-define)
```
--dart-define=API_BASE_URL=https://api.example.com/api/v1
--dart-define=WS_URL=wss://api.example.com/ws
--dart-define=DEVICE_TOKEN=<shared token>
```

## Notes
- iOS Info.plist currently allows arbitrary loads (NSAllowsArbitraryLoads) for
  http dev servers — remove before App Store release.
- Postman collection: `postman/zhb-api.postman_collection.json`

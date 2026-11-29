# ZHB Inventory App — API Contract (v1)

Contract expected by the Flutter app (`zhb-inventory-app`). The backend is a separate project — implement against this doc. A Postman collection mirrors this contract (`postman/zhb-inventory-api.postman_collection.yaml`).

Base URL: provided via app config (e.g. `https://api.example.com/v1`).

## Conventions

- All requests: `Authorization: Bearer <device_token>` (shared staff token, no login).
- All responses use Cloudflare-style envelope:

```jsonc
{ "success": true, "errors": [], "messages": [], "result": { ... } }
```

- Errors: `401` bad token, `409` conflict, `422` validation.
- Amounts: decimal PKR. Quantities: integers.

---

## 1. Inventory

### `POST /inventory/products`

Create a new product **or** add stock to an existing product. Decision is made **solely by barcode matching**. Products without a barcode are never merged.

Request: `multipart/form-data` (when photos included) or `application/json`.

| Field | Type | Required | Notes |
|---|---|---|---|
| `product_name` | string | yes | |
| `brand` | string | yes | |
| `category` | enum | yes | e.g. `oil_filter` (fixed list; expose `GET /inventory/categories`) |
| `sku` | string | yes | unique → `409` if duplicate |
| `part_number` | string | no | |
| `barcode` | string | no | scanned code; empty/null = no barcode |
| `smart_vision_code` | string | no | 4–6 digits, unique per product → `409` if taken |
| `purchase_price` | decimal | yes | >= 0 |
| `selling_price` | decimal | yes | >= 0 |
| `default_part_discount` | number | no | percent, default 0 |
| `opening_quantity` | int | yes | >= 0; increment for existing, initial stock for new |
| `min_stock_alert_level` | int | yes | default 5 |
| `supplier_id` | uuid | no | null = None/Direct |
| `photos` | files[] | no | up to 10; jpg/jpeg/png/webp; `photo_main_index` picks catalogue image |

Server logic:

1. Normalize barcode (trim; `""`/null = none) and smart vision code.
2. Lookup by barcode (`products.barcode` or `product_barcodes`):
   - **Match** → no create. `stock = old_stock + opening_quantity`. Return `200`, `created: false`.
   - **No match** → create with `stock = opening_quantity`. Return `201`, `created: true`.
3. Barcode-less → always create (skips step 2); only matchable later via smart vision code.

```jsonc
// 200 (existed — stock incremented) or 201 (created)
{ "success": true, "result": {
  "created": false,            // true when newly created
  "product_id": "uuid",
  "product_name": "Shell Helix Ultra 5W-30 4L",
  "quantity_added": 5,
  "stock": 12                  // final stock after the operation
}}
// 409 duplicate SKU or smart_vision_code
// 422 validation
```

### `GET /inventory/categories`

```jsonc
{ "result": [ { "id": "oil_filter", "label": "Oil Filter" }, ... ] }
```

### `GET /inventory/suppliers`

```jsonc
{ "result": [ { "id": "uuid", "name": "Shell Distributor" }, { "id": null, "name": "None / Direct" } ] }
```

### `GET /inventory/products?search=&page=&limit=`

Used for duplicate pre-check and manual browsing.

```jsonc
{ "result": [ { "product_id": "uuid", "product_name": "...", "brand": "...", "sku": "...", "barcode": "...", "smart_vision_code": "4829", "stock": 12, "selling_price": "4500.00", "main_photo_url": "..." } ],
  "result_info": { "page": 1, "per_page": 20, "count": 1, "total_count": 1 } }
```

### `GET /inventory/products/lookup?code=`

Exact match by **barcode OR smart vision code**. Used after a scan when adding to an invoice. `404` if not found.

```jsonc
{ "result": { "product_id": "uuid", "product_name": "...", "sku": "...", "brand": "...", "stock": 12, "selling_price": "4500.00", "default_part_discount": 0, "main_photo_url": "..." } }
```

---

## 2. Invoices

Invoices are created/finalized in the separate web app. This app only reads **live** invoices and appends product lines.

### `GET /invoices?status=live&page=&limit=`

`status` filter: `live` (being created), `finalized`.

```jsonc
{ "result": [ { "invoice_id": "uuid", "invoice_no": "INV-0142", "customer_name": "...", "status": "live", "created_at": "2026-11-29T10:00:00Z", "updated_at": "...", "lines": [ { "line_id": "uuid", "product_id": "uuid", "product_name": "...", "sku": "...", "qty": 2, "unit_price": "4500.00", "discount": 0, "line_total": "9000.00" } ], "totals": { "subtotal": "9000.00", "discount": "0.00", "grand_total": "9000.00" } } ],
  "result_info": { "page": 1, "per_page": 20, "count": 1, "total_count": 1 } }
```

### `POST /invoices/{invoice_id}/lines`

Append a scanned product to a live invoice. Only allowed while `status == live` (`409` otherwise).

```jsonc
// request
{ "product_id": "uuid", "qty": 1 }
// 201
{ "result": { "line_id": "uuid", "product_id": "uuid", "product_name": "...", "qty": 1, "unit_price": "4500.00", "discount": 0, "line_total": "4500.00", "totals": { "grand_total": "13500.00" } } }
// 404 product not found / invoice not live
// 409 invoice not live
```

Notes:

- Server applies the product's `default_part_discount` automatically; server recomputes `line_total` and invoice `totals` — the client never sends totals.
- Stock is **not** decremented per-line here; inventory is deducted when the invoice is **finalized** in the web app (finalize event also notifies this app via WS).

---

## 3. Real-time (WebSocket)

`GET /ws?token=<device_token>` → upgrade to WebSocket.

Server → client events (JSON: `{ "event": "...", "data": { ... } }`):

| Event | Data |
|---|---|
| `invoice.created` | invoice object (same shape as list item) |
| `invoice.updated` | invoice object (lines/totals changed) |
| `invoice.line_added` | `{ invoice_id, line }` — the app upserts this into the open invoice |
| `invoice.finalized` | `{ invoice_id }` — invoice leaves the live list |

Client → server: ping/pong keepalive; no other client messages.

Reliability: the app reconnects with exponential backoff and, while any invoice screen is open, falls back to polling `GET /invoices` every 10s if the socket is down.

---

## 4. Auth

- Shared **device token** per staff device (not per-user login). Backend exposes a management action (out of scope here) to issue/revoke tokens.
- All HTTP calls: `Authorization: Bearer <token>`. WS: `?token=<token>`.
- `401` → app shows "Device not authorized" and refuses actions.

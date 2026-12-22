TARGET: BACKEND (FastAPI repo)

# BLK-M6-01: Cash Register and Dashboard, one bug and three gaps

Do item 4 first: it shows a wrong number on the live Dashboard.

Rules: no migrations on the dev database, run only new/related tests (live tests only on `pakpos_test`), run `scripts/disk_check.py` first. Keep existing routes and payloads backward compatible: desktop and phone builds already use them.

## 1. Cash in / cash out cannot be recorded offline
`app/services/sync_push.py` has `shift.open` and `shift.close` but no op for a drawer movement, so the phone allows `POST /shifts/{shift_id}/cash-movement` only while online.

Wanted: a sync op `shift.cash_movement` with `{shift_id, tx_type: "cash_in" | "cash_out", amount, notes}`.
- Same permission and ownership rules as the route (`shifts.cash_movement`, your own open shift).
- Idempotent by op id, like the other ops.
- Dated at the op's `occurred_at`; a movement made before the shift closed is accepted even when it arrives after the close, and the closed shift's expected cash and difference follow (as late offline sales do).
- Add it to the demo guard's allowed sync ops (`app/demo/guard.py`).

## 2. A cashier cannot read their own shift
The Cashier role has `shifts.open`, `shifts.close`, `shifts.cash_movement` but not `shifts.view`, and `GET /shifts/{shift_id}` and `GET /shifts/{shift_id}/summary` require `shifts.view`. The phone has to compute the cashier's closing summary itself, so it misses movements made for that shift from the web or another device.

Wanted: those two routes also allow the user who opened the shift. Other people's shifts and the `GET /shifts` list stay behind `shifts.view`.

## 3. Sale lines have no product name
`SaleLineResponse` (`app/schemas/sales.py`) returns `product_id` / `variation_id` only.

Wanted: add `product_name` and `variation_name` (null for simple products). The phone currently fills them from its own catalogue, which cannot name a product the device does not have.

## 4. Bug: every simple product counts as out of stock
`_out_of_stock_count_sql` (`app/services/analytics_service.py`) builds its catalog with `INNER JOIN product_variations` and matches stock on `sb.variation_id IS NOT DISTINCT FROM c.variation_id`. Simple products have a `Default` variation row, but their stock movements can carry `variation_id = NULL`, so nothing matches and the item counts as zero stock.

Seen on 2026-12-07 in the live Pharmacy demo: `/analytics/dashboard` and `/analytics/inventory-insights` both return `out_of_stock_count: 20` with `total_products: 20` and `total_stock_value` about 292,000, while the products show stock on hand (Amoxicillin 500mg: 72).

Wanted: stock recorded under `variation_id = NULL` and under the product's default variation counts for the same item. Check the same assumption in the low-stock queries. Seen the same day: low-stock rows for simple products and the sale lines stored from the phone both have `variation_id: null`.

## Tests
One test per item: the op applied twice makes one movement and a late one updates the closed shift; a cashier reads their own shift and summary (200) and another user's (403); a sale response carries names, with `variation_name` null for a simple product; a product with a default variation and stock moved with `variation_id` null is not counted out of stock.

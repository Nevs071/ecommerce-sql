-- seed.sql
BEGIN;

-- 200 customers
INSERT INTO customer (first_name, last_name, email, phone, city, country, created_at)
SELECT
  'First' || i,
  'Last'  || i,
  'user'  || i || '@example.com',
  '+49' || (100000000 + floor(random()*900000000))::bigint,
  (ARRAY['Berlin','Hamburg','Munich','Cologne','Frankfurt','Düsseldorf','Stuttgart','Dortmund','Essen','Leipzig'])[1+floor(random()*10)::int],
  (ARRAY['Germany','Netherlands','France','Belgium','Austria'])[1+floor(random()*5)::int],
  NOW() - (INTERVAL '365 days') * random()
FROM generate_series(1,200) s(i);

-- 500 products
INSERT INTO product (sku, name, category, price, active, created_at)
SELECT
  'SKU' || LPAD(i::text,5,'0'),
  CASE WHEN i % 10 = 0 THEN 'Premium Product ' || i ELSE 'Product ' || i END,
  (ARRAY['Electronics','Home','Toys','Books','Fashion','Beauty','Sports','Grocery'])[1+floor(random()*8)::int],
  ROUND((5 + random()*195)::numeric, 2),
  TRUE,
  NOW() - (INTERVAL '400 days') * random()
FROM generate_series(1,500) s(i);

-- ~2,000 orders over last ~450 days with status distribution
INSERT INTO "order" (customer_id, order_date, status, total_amount)
SELECT
  (SELECT id FROM customer ORDER BY random() LIMIT 1),
  NOW() - (trunc(random()*450)::int || ' days')::interval
      - (trunc(random()*86400)::int || ' seconds')::interval,
  -- rough distribution: delivered 50%, shipped 20%, paid 15%, pending 10%, cancelled 3%, refunded 2%
  (CASE
     WHEN random() < 0.50 THEN 'delivered'
     WHEN random() < 0.70 THEN 'shipped'
     WHEN random() < 0.85 THEN 'paid'
     WHEN random() < 0.95 THEN 'pending'
     WHEN random() < 0.98 THEN 'cancelled'
     ELSE 'refunded'
   END)::order_status,
  0
FROM generate_series(1,2000);

-- 1–5 items per order, random product & quantity
INSERT INTO order_item (order_id, product_id, quantity, unit_price)
SELECT
  o.id,
  p.id,
  1 + floor(random()*3)::int,
  p.price
FROM "order" o
JOIN LATERAL generate_series(1, 1 + floor(random()*5)::int) AS g(n) ON TRUE
JOIN LATERAL (SELECT id, price FROM product ORDER BY random() LIMIT 1) p ON TRUE;

-- Payments for paid/shipped/delivered/refunded orders
INSERT INTO payment (order_id, amount, payment_date, method, status, transaction_ref)
SELECT
  o.id,
  o.total_amount,
  o.order_date + (trunc(random()*3)::int || ' days')::interval,
  (ARRAY['card','paypal','bank_transfer','cod'])[1+floor(random()*4)::int]::payment_method,
  (CASE WHEN o.status = 'refunded' THEN 'refunded' ELSE 'completed' END)::payment_status,
  'TX' || o.id || '-' || floor(random()*1000000)::int
FROM "order" o
WHERE o.status IN ('paid','shipped','delivered','refunded');

-- Shipments for shipped/delivered
INSERT INTO shipment (order_id, shipped_at, delivered_at, carrier, tracking_number, shipping_cost, status)
SELECT
  o.id,
  o.order_date + (trunc(random()*5)::int || ' days')::interval,
  CASE WHEN o.status='delivered'
       THEN o.order_date + (trunc(2 + random()*10)::int || ' days')::interval
       ELSE NULL END,
  (ARRAY['DHL','UPS','FedEx','DPD'])[1+floor(random()*4)::int],
  'TRK' || o.id || '-' || floor(random()*100000)::int,
  ROUND((3 + random()*12)::numeric, 2),
  CASE o.status
    WHEN 'delivered' THEN 'delivered'
    WHEN 'shipped'   THEN 'in_transit'
    ELSE 'pending'
  END::shipment_status
FROM "order" o
WHERE o.status IN ('shipped','delivered');

-- Reviews for ~30% of delivered orders (one product from that order)
INSERT INTO review (customer_id, product_id, rating, comment, created_at)
SELECT
  o.customer_id,
  oi.product_id,
  CASE WHEN random() < 0.1 THEN 3
       WHEN random() < 0.4 THEN 4
       ELSE 5 END,
  'Auto-generated review',
  o.order_date + (trunc(7 + random()*20)::int || ' days')::interval
FROM "order" o
JOIN LATERAL (
  SELECT product_id FROM order_item WHERE order_id = o.id ORDER BY random() LIMIT 1
) oi ON TRUE
WHERE o.status = 'delivered' AND random() < 0.3
ON CONFLICT (customer_id, product_id) DO NOTHING;

COMMIT;
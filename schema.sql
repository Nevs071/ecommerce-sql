-- schema.sql
BEGIN;

-- Enumerations for clean, constrained statuses/methods
DO $$ BEGIN
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'order_status') THEN
        CREATE TYPE order_status AS ENUM ('pending','paid','shipped','delivered','cancelled','refunded');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'payment_status') THEN
        CREATE TYPE payment_status AS ENUM ('pending','completed','failed','refunded');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'shipment_status') THEN
        CREATE TYPE shipment_status AS ENUM ('pending','shipped','in_transit','delivered','lost','returned');
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_type WHERE typname = 'payment_method') THEN
        CREATE TYPE payment_method AS ENUM ('card','paypal','bank_transfer','cod');
    END IF;
END $$;

-- Customers
CREATE TABLE IF NOT EXISTS customer (
  id           SERIAL PRIMARY KEY,
  first_name   VARCHAR(50)  NOT NULL,
  last_name    VARCHAR(50)  NOT NULL,
  email        VARCHAR(255) NOT NULL UNIQUE,
  phone        VARCHAR(30),
  city         VARCHAR(80),
  country      VARCHAR(80),
  created_at   TIMESTAMPTZ  NOT NULL DEFAULT NOW()
);

-- Products
CREATE TABLE IF NOT EXISTS product (
  id         SERIAL PRIMARY KEY,
  sku        VARCHAR(32)  NOT NULL UNIQUE,
  name       VARCHAR(200) NOT NULL,
  category   VARCHAR(100) NOT NULL,
  price      NUMERIC(10,2) NOT NULL CHECK (price >= 0),
  active     BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT NOW()
);
CREATE INDEX IF NOT EXISTS idx_product_category ON product(category);
CREATE INDEX IF NOT EXISTS idx_product_price ON product(price);

-- Orders (quoted because "order" is a keyword)
CREATE TABLE IF NOT EXISTS "order" (
  id            SERIAL PRIMARY KEY,
  customer_id   INT NOT NULL REFERENCES customer(id) ON DELETE RESTRICT,
  order_date    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  status        order_status NOT NULL DEFAULT 'pending',
  total_amount  NUMERIC(12,2) NOT NULL DEFAULT 0,  -- auto refreshed by trigger
  currency      CHAR(3) NOT NULL DEFAULT 'EUR'
);
CREATE INDEX IF NOT EXISTS idx_order_date     ON "order"(order_date);
CREATE INDEX IF NOT EXISTS idx_order_status   ON "order"(status);
CREATE INDEX IF NOT EXISTS idx_order_customer ON "order"(customer_id);

-- Order items
CREATE TABLE IF NOT EXISTS order_item (
  id          SERIAL PRIMARY KEY,
  order_id    INT NOT NULL REFERENCES "order"(id) ON DELETE CASCADE,
  product_id  INT NOT NULL REFERENCES product(id) ON DELETE RESTRICT,
  quantity    INT NOT NULL CHECK (quantity > 0),
  unit_price  NUMERIC(10,2) NOT NULL CHECK (unit_price >= 0),
  line_total  NUMERIC(12,2) GENERATED ALWAYS AS (quantity * unit_price) STORED
);
CREATE INDEX IF NOT EXISTS idx_order_item_order   ON order_item(order_id);
CREATE INDEX IF NOT EXISTS idx_order_item_product ON order_item(product_id);

-- Payments
CREATE TABLE IF NOT EXISTS payment (
  id              SERIAL PRIMARY KEY,
  order_id        INT NOT NULL REFERENCES "order"(id) ON DELETE CASCADE,
  amount          NUMERIC(12,2) NOT NULL CHECK (amount >= 0),
  payment_date    TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  method          payment_method NOT NULL,
  status          payment_status NOT NULL DEFAULT 'pending',
  transaction_ref VARCHAR(100)
);
CREATE INDEX IF NOT EXISTS idx_payment_order ON payment(order_id);
CREATE INDEX IF NOT EXISTS idx_payment_date  ON payment(payment_date);

-- Shipments
CREATE TABLE IF NOT EXISTS shipment (
  id              SERIAL PRIMARY KEY,
  order_id        INT NOT NULL REFERENCES "order"(id) ON DELETE CASCADE,
  shipped_at      TIMESTAMPTZ,
  delivered_at    TIMESTAMPTZ,
  carrier         VARCHAR(50),
  tracking_number VARCHAR(100),
  shipping_cost   NUMERIC(10,2) NOT NULL DEFAULT 0,
  status          shipment_status NOT NULL DEFAULT 'pending'
);
CREATE INDEX IF NOT EXISTS idx_shipment_order  ON shipment(order_id);
CREATE INDEX IF NOT EXISTS idx_shipment_status ON shipment(status);

-- Reviews
CREATE TABLE IF NOT EXISTS review (
  id           SERIAL PRIMARY KEY,
  customer_id  INT NOT NULL REFERENCES customer(id) ON DELETE CASCADE,
  product_id   INT NOT NULL REFERENCES product(id) ON DELETE CASCADE,
  rating       INT NOT NULL CHECK (rating BETWEEN 1 AND 5),
  comment      TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT NOW(),
  UNIQUE(customer_id, product_id)
);
CREATE INDEX IF NOT EXISTS idx_review_product ON review(product_id);

-- Trigger: keep order.total_amount = sum(order_item.line_total)
CREATE OR REPLACE FUNCTION refresh_order_total() RETURNS TRIGGER AS $$
DECLARE
  oid INT;
BEGIN
  oid := COALESCE(NEW.order_id, OLD.order_id);
  UPDATE "order" o
     SET total_amount = COALESCE((SELECT SUM(line_total) FROM order_item WHERE order_id = oid), 0)
   WHERE o.id = oid;
  RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_order_item_refresh ON order_item;
CREATE TRIGGER trg_order_item_refresh
AFTER INSERT OR UPDATE OR DELETE ON order_item
FOR EACH ROW EXECUTE FUNCTION refresh_order_total();

COMMIT;
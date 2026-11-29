-- Session 5 — Trigger & row locking (PostgreSQL)
-- Runs against the Session 3 e-commerce schema: ../session-3/schema.sql

-- ---------------------------------------------------------------------------
-- 1. Sale history table + trigger
--    In this schema an order's product and quantity live in order_details
--    (one row per product), not in orders. So the trigger fires when an order
--    line is inserted and copies the order date and customer from orders.
-- ---------------------------------------------------------------------------
CREATE TABLE sale_history (
  sale_id      INT            GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_id     INT            NOT NULL REFERENCES orders (order_id),
  customer_id  INT            NOT NULL REFERENCES customer (customer_id),
  product_id   INT            NOT NULL REFERENCES product (product_id),
  order_date   TIMESTAMPTZ    NOT NULL,
  quantity     INT            NOT NULL,
  total_amount NUMERIC(12, 2) NOT NULL
);

CREATE OR REPLACE FUNCTION create_sale_history()
RETURNS TRIGGER AS $$
BEGIN
  INSERT INTO sale_history (order_id, customer_id, product_id, order_date, quantity, total_amount)
  SELECT o.order_id, o.customer_id, NEW.product_id, o.order_date,
         NEW.quantity, NEW.quantity * NEW.unit_price
  FROM orders o
  WHERE o.order_id = NEW.order_id;

  RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER trg_create_sale_history
AFTER INSERT ON order_details
FOR EACH ROW
EXECUTE FUNCTION create_sale_history();

-- Try it:
--   INSERT INTO orders (customer_id, total_amount) VALUES (1, 200) RETURNING order_id;
--   INSERT INTO order_details (order_id, product_id, quantity, unit_price) VALUES (<order_id>, 1, 2, 100);
--   SELECT * FROM sale_history;

-- ---------------------------------------------------------------------------
-- 2a. Lock the quantity field of product 211 from being updated.
--     PostgreSQL locks rows, not single columns, so this locks the row too;
--     it only reads the quantity. Other sessions that try to UPDATE product 211
--     wait until this transaction ends.
-- ---------------------------------------------------------------------------
BEGIN;

SELECT stock_quantity
FROM product
WHERE product_id = 211
FOR UPDATE;

-- ... safe to work with the quantity here, e.g.:
-- UPDATE product SET stock_quantity = stock_quantity - 1 WHERE product_id = 211;

COMMIT;  -- releases the lock

-- ---------------------------------------------------------------------------
-- 2b. Lock the whole row of product 211 from being updated.
-- ---------------------------------------------------------------------------
BEGIN;

SELECT *
FROM product
WHERE product_id = 211
FOR UPDATE;

-- ... other sessions can still SELECT the row, but UPDATE / DELETE /
--     SELECT ... FOR UPDATE on it wait until COMMIT or ROLLBACK.

COMMIT;  -- releases the lock

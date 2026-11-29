# Session 5 — Trigger & Row Locking

Uses the same e-commerce database as [Session 3](../session-3/README.md) ([schema.sql](../session-3/schema.sql)).

- **Queries:** [queries.sql](queries.sql)

## 1. Trigger: create a sale history record for each new order

A `sale_history` table linked to customer and product, filled automatically by a trigger.

```sql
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
```

- In our schema, `orders` has no product or quantity. Those are in `order_details` (one row per product). So the trigger runs when an order's products are inserted, and gets the date and customer from `orders`.
- `NEW` is the row that was just inserted.
- `total_amount` = `quantity * unit_price` for that product.

## 2. Lock product 211 from being updated

The lock lasts until `COMMIT` or `ROLLBACK`. Other sessions can still read the row, but any `UPDATE` on it waits.

**a) Lock the quantity field**

```sql
BEGIN;
SELECT stock_quantity FROM product WHERE product_id = 211 FOR UPDATE;
-- work with the quantity here
COMMIT;
```

**b) Lock the whole row**

```sql
BEGIN;
SELECT * FROM product WHERE product_id = 211 FOR UPDATE;
-- work with the row here
COMMIT;
```

- PostgreSQL has no column-level lock: the smallest lock is a row. So (a) also locks the whole row; it just reads only the quantity.

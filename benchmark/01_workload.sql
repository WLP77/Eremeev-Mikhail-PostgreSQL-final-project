BEGIN;

WITH generated AS (
    SELECT n, CASE WHEN n <= 180000
                   THEN TIMESTAMPTZ '2023-01-01 09:00+00' + (n % 730) * INTERVAL '1 day'
                   ELSE TIMESTAMPTZ '2025-03-01 09:00+00' + (n % 31) * INTERVAL '1 day'
                   END AS created_at,
           CASE WHEN n % 5 = 0 THEN 'draft' ELSE 'confirmed' END AS status
    FROM generate_series(1, 180800) AS g(n)
)
INSERT INTO shop.orders (order_id, customer_id, created_at, status, confirmed_at)
SELECT 100000 + n, 1 + n % 3, created_at, status,
       CASE WHEN status = 'confirmed' THEN created_at + INTERVAL '5 minutes' END
FROM generated;

INSERT INTO shop.order_items (order_id, product_id, quantity, unit_price)
SELECT o.order_id, p.product_id, 1 + ((o.order_id + line.n) % 4)::integer, p.list_price
FROM shop.orders o
CROSS JOIN generate_series(0, 2) AS line(n)
JOIN shop.products p ON p.product_id = 1 + ((o.order_id + line.n) % 6)::integer
WHERE o.order_id > 100000;

INSERT INTO shop.payments (payment_id, order_id, method_id, attempted_at, amount, status)
SELECT o.order_id, o.order_id, 1 + (o.order_id % 2)::integer,
       o.confirmed_at - INTERVAL '1 minute', SUM(i.quantity * i.unit_price), 'captured'
FROM shop.orders o JOIN shop.order_items i USING (order_id)
WHERE o.order_id > 100000 AND o.status = 'confirmed'
GROUP BY o.order_id;

INSERT INTO shop.stock_movements (order_id, product_id, recorded_at)
SELECT i.order_id, i.product_id, o.confirmed_at
FROM shop.order_items i JOIN shop.orders o USING (order_id)
WHERE o.order_id > 100000 AND o.status = 'confirmed';

COMMIT;

VACUUM (ANALYZE) shop.orders;
VACUUM (ANALYZE) shop.order_items;
ANALYZE shop.products;

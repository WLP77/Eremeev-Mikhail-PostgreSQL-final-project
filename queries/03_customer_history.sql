WITH confirmation_totals AS (
    SELECT o.customer_id, o.order_id, o.confirmed_at,
           SUM(i.quantity * i.unit_price) AS order_amount
    FROM shop.orders o
    INNER JOIN shop.order_items i ON i.order_id = o.order_id
    WHERE o.status = 'confirmed'
    GROUP BY o.customer_id, o.order_id, o.confirmed_at
)
SELECT c.full_name, t.order_id, (t.confirmed_at AT TIME ZONE 'UTC')::date AS confirmed_on,
       t.order_amount,
       ROW_NUMBER() OVER customer_orders AS purchase_number,
       LAG(t.order_amount) OVER customer_orders AS previous_amount,
       SUM(t.order_amount) OVER (
           customer_orders ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
       ) AS running_total
FROM confirmation_totals t
INNER JOIN shop.customers c ON c.customer_id = t.customer_id
WINDOW customer_orders AS (PARTITION BY t.customer_id ORDER BY t.confirmed_at, t.order_id)
ORDER BY t.customer_id, t.confirmed_at, t.order_id;

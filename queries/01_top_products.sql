WITH product_sales AS (
    SELECT i.product_id,
           SUM(i.quantity) AS units_sold,
           SUM(i.quantity * i.unit_price) AS revenue
    FROM shop.orders o
    INNER JOIN shop.order_items i ON i.order_id = o.order_id
    WHERE o.status = 'confirmed'
      AND o.confirmed_at >= TIMESTAMPTZ '2025-03-01 00:00:00+00'
      AND o.confirmed_at <  TIMESTAMPTZ '2025-04-01 00:00:00+00'
    GROUP BY i.product_id
)
SELECT p.sku, p.product_name, s.units_sold, s.revenue
FROM product_sales s
INNER JOIN shop.products p ON p.product_id = s.product_id
ORDER BY s.revenue DESC, p.product_id
LIMIT 5;

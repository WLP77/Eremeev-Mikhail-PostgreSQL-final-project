WITH order_amounts AS (
    SELECT order_id, SUM(quantity * unit_price) AS order_amount
    FROM shop.order_items
    GROUP BY order_id
)
SELECT o.order_id, c.full_name, o.status AS order_status,
       COALESCE(a.order_amount, 0) AS order_amount,
       COALESCE(last_payment.status, 'no_attempt') AS last_payment_status,
       m.method_name AS last_payment_method
FROM shop.orders o
INNER JOIN shop.customers c ON c.customer_id = o.customer_id
LEFT JOIN order_amounts a ON a.order_id = o.order_id
LEFT JOIN LATERAL (
    SELECT p.status, p.method_id
    FROM shop.payments p
    WHERE p.order_id = o.order_id
    ORDER BY p.attempted_at DESC, p.payment_id DESC
    LIMIT 1
) last_payment ON true
LEFT JOIN shop.payment_methods m ON m.method_id = last_payment.method_id
ORDER BY o.order_id;

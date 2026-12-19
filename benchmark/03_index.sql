CREATE INDEX orders_confirmed_at_idx
    ON shop.orders (confirmed_at) INCLUDE (order_id)
    WHERE status = 'confirmed';

ANALYZE shop.orders;

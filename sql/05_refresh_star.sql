BEGIN ISOLATION LEVEL REPEATABLE READ;

TRUNCATE mart.fact_sales, mart.dim_customer, mart.dim_product, mart.dim_date;

INSERT INTO mart.dim_customer (customer_key, full_name)
SELECT customer_id, full_name FROM shop.customers;

INSERT INTO mart.dim_product (product_key, sku, product_name, brand_name, category_name)
SELECT p.product_id, p.sku, p.product_name, b.brand_name, c.category_name
FROM shop.products p
INNER JOIN shop.brands b ON b.brand_id = p.brand_id
INNER JOIN shop.categories c ON c.category_id = p.category_id;

WITH bounds AS (
    SELECT MIN((confirmed_at AT TIME ZONE 'UTC')::date) AS first_day,
           MAX((confirmed_at AT TIME ZONE 'UTC')::date) AS last_day
    FROM shop.orders WHERE status = 'confirmed'
), days AS (
    SELECT g.day::date AS day
    FROM bounds
    CROSS JOIN LATERAL generate_series(first_day::timestamp, last_day::timestamp, INTERVAL '1 day') g(day)
)
INSERT INTO mart.dim_date (date_key, calendar_year, calendar_month, calendar_quarter)
SELECT day, EXTRACT(YEAR FROM day), EXTRACT(MONTH FROM day), EXTRACT(QUARTER FROM day)
FROM days;

INSERT INTO mart.fact_sales (order_id, product_key, customer_key, date_key, quantity, unit_price)
SELECT o.order_id, i.product_id, o.customer_id,
       (o.confirmed_at AT TIME ZONE 'UTC')::date, i.quantity, i.unit_price
FROM shop.orders o
INNER JOIN shop.order_items i ON i.order_id = o.order_id
WHERE o.status = 'confirmed';

COMMIT;

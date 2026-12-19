SELECT d.calendar_year, d.calendar_month, p.category_name,
       COUNT(DISTINCT f.order_id) AS order_count,
       SUM(f.quantity) AS units_sold,
       SUM(f.revenue) AS revenue
FROM mart.fact_sales f
INNER JOIN mart.dim_date d ON d.date_key = f.date_key
INNER JOIN mart.dim_product p ON p.product_key = f.product_key
GROUP BY d.calendar_year, d.calendar_month, p.category_name
ORDER BY d.calendar_year, d.calendar_month, p.category_name;

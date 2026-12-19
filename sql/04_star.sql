BEGIN;

CREATE SCHEMA mart;

CREATE TABLE mart.dim_customer (
    customer_key bigint PRIMARY KEY,
    full_name text NOT NULL
);

CREATE TABLE mart.dim_product (
    product_key integer PRIMARY KEY,
    sku text NOT NULL UNIQUE,
    product_name text NOT NULL,
    brand_name text NOT NULL,
    category_name text NOT NULL
);

CREATE TABLE mart.dim_date (
    date_key date PRIMARY KEY,
    calendar_year smallint NOT NULL,
    calendar_month smallint NOT NULL CHECK (calendar_month BETWEEN 1 AND 12),
    calendar_quarter smallint NOT NULL CHECK (calendar_quarter BETWEEN 1 AND 4)
);

CREATE TABLE mart.fact_sales (
    order_id bigint NOT NULL,
    product_key integer NOT NULL REFERENCES mart.dim_product,
    customer_key bigint NOT NULL REFERENCES mart.dim_customer,
    date_key date NOT NULL REFERENCES mart.dim_date,
    quantity integer NOT NULL CHECK (quantity > 0),
    unit_price numeric(12, 2) NOT NULL CHECK (unit_price > 0),
    revenue numeric(22, 2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    PRIMARY KEY (order_id, product_key)
);

COMMIT;

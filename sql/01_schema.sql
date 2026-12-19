BEGIN;

CREATE SCHEMA shop;

CREATE TABLE shop.customers (
    customer_id bigint PRIMARY KEY,
    full_name text NOT NULL CHECK (btrim(full_name) <> ''),
    email text NOT NULL UNIQUE CHECK (email = lower(email) AND position('@' IN email) > 1)
);

CREATE TABLE shop.categories (
    category_id integer PRIMARY KEY,
    category_name text NOT NULL UNIQUE CHECK (btrim(category_name) <> '')
);

CREATE TABLE shop.brands (
    brand_id integer PRIMARY KEY,
    brand_name text NOT NULL UNIQUE CHECK (btrim(brand_name) <> '')
);

CREATE TABLE shop.products (
    product_id integer PRIMARY KEY,
    sku text NOT NULL UNIQUE CHECK (btrim(sku) <> ''),
    product_name text NOT NULL CHECK (btrim(product_name) <> ''),
    category_id integer NOT NULL REFERENCES shop.categories,
    brand_id integer NOT NULL REFERENCES shop.brands,
    list_price numeric(12, 2) NOT NULL CHECK (list_price > 0)
);

CREATE TABLE shop.inventory (
    product_id integer PRIMARY KEY REFERENCES shop.products,
    on_hand integer NOT NULL CHECK (on_hand >= 0)
);

CREATE TABLE shop.orders (
    order_id bigint PRIMARY KEY,
    customer_id bigint NOT NULL REFERENCES shop.customers,
    created_at timestamptz NOT NULL DEFAULT current_timestamp,
    status text NOT NULL DEFAULT 'draft' CHECK (status IN ('draft', 'confirmed', 'cancelled')),
    confirmed_at timestamptz,
    CHECK ((status = 'confirmed') = (confirmed_at IS NOT NULL)),
    CHECK (confirmed_at >= created_at)
);

CREATE TABLE shop.order_items (
    order_id bigint NOT NULL REFERENCES shop.orders,
    product_id integer NOT NULL REFERENCES shop.products,
    quantity integer NOT NULL CHECK (quantity > 0),
    unit_price numeric(12, 2) NOT NULL CHECK (unit_price > 0),
    PRIMARY KEY (order_id, product_id)
);

CREATE TABLE shop.payment_methods (
    method_id integer PRIMARY KEY,
    method_name text NOT NULL UNIQUE CHECK (btrim(method_name) <> '')
);

CREATE TABLE shop.payments (
    payment_id bigint PRIMARY KEY,
    order_id bigint NOT NULL REFERENCES shop.orders,
    method_id integer NOT NULL REFERENCES shop.payment_methods,
    attempted_at timestamptz NOT NULL DEFAULT current_timestamp,
    amount numeric(14, 2) NOT NULL CHECK (amount > 0),
    status text NOT NULL CHECK (status IN ('pending', 'failed', 'captured'))
);

CREATE UNIQUE INDEX one_captured_payment_per_order
    ON shop.payments (order_id) WHERE status = 'captured';

CREATE INDEX payments_latest_attempt_idx
    ON shop.payments (order_id, attempted_at DESC, payment_id DESC);

CREATE TABLE shop.stock_movements (
    order_id bigint NOT NULL,
    product_id integer NOT NULL,
    recorded_at timestamptz NOT NULL DEFAULT clock_timestamp(),
    PRIMARY KEY (order_id, product_id),
    FOREIGN KEY (order_id, product_id) REFERENCES shop.order_items
);

COMMIT;

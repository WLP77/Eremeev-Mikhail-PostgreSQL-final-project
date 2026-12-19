\set ON_ERROR_STOP on
BEGIN;

SET TRANSACTION ISOLATION LEVEL READ COMMITTED;

DO $$
BEGIN
    IF EXISTS (
        WITH source_sales AS (
            SELECT o.order_id, i.product_id, o.customer_id,
                   (o.confirmed_at AT TIME ZONE 'UTC')::date, i.quantity, i.unit_price,
                   i.quantity * i.unit_price
            FROM shop.orders o JOIN shop.order_items i USING (order_id)
            WHERE o.status = 'confirmed'
        ), facts AS (
            SELECT order_id, product_key, customer_key, date_key, quantity, unit_price, revenue
            FROM mart.fact_sales
        )
        (SELECT * FROM source_sales EXCEPT ALL SELECT * FROM facts)
        UNION ALL
        (SELECT * FROM facts EXCEPT ALL SELECT * FROM source_sales)
    ) THEN
        RAISE EXCEPTION 'Витрина расходится с OLTP';
    END IF;

    IF (SELECT count(*) FROM mart.fact_sales) <> 9
       OR (SELECT SUM(revenue) FROM mart.fact_sales) <> 141980
       OR (SELECT SUM(revenue) FROM mart.fact_sales
           WHERE date_key >= DATE '2025-03-01' AND date_key < DATE '2025-04-01') <> 96990 THEN
        RAISE EXCEPTION 'Неверные контрольные суммы продаж';
    END IF;

    BEGIN
        UPDATE shop.inventory SET on_hand = -1 WHERE product_id = 1;
        RAISE EXCEPTION 'Отрицательный остаток принят';
    EXCEPTION WHEN check_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO shop.orders (order_id, customer_id) VALUES (9000, 999999);
        RAISE EXCEPTION 'Несуществующий покупатель принят';
    EXCEPTION WHEN foreign_key_violation THEN
        NULL;
    END;

    BEGIN
        INSERT INTO shop.customers VALUES (9000, 'Проверка', 'anna@example.test');
        RAISE EXCEPTION 'Повторяющийся email принят';
    EXCEPTION WHEN unique_violation THEN
        NULL;
    END;
END;
$$;

INSERT INTO shop.orders (order_id, customer_id) VALUES (9001, 1), (9002, 1);
INSERT INTO shop.order_items VALUES
    (9001, 1, 1, 44990), (9002, 1, 1, 44990), (9002, 2, 999, 6990);
INSERT INTO shop.payments (payment_id, order_id, method_id, amount, status) VALUES
    (9001, 9001, 1, 44990, 'captured'),
    (9002, 9002, 1, 44990 + 999 * 6990, 'captured');

DO $$
DECLARE
    initial_stock integer;
    error_message text;
BEGIN
    SELECT on_hand INTO initial_stock FROM shop.inventory WHERE product_id = 1;

    BEGIN
        INSERT INTO shop.payments (payment_id, order_id, method_id, amount, status)
        VALUES (9003, 9001, 1, 44990, 'captured');
        RAISE EXCEPTION 'Принята вторая успешная оплата';
    EXCEPTION WHEN unique_violation THEN
        NULL;
    END;

    BEGIN
        PERFORM shop.confirm_order(105);
        RAISE EXCEPTION 'Принят заказ без оплаты';
    EXCEPTION WHEN raise_exception THEN
        GET STACKED DIAGNOSTICS error_message = MESSAGE_TEXT;
        IF error_message NOT LIKE 'Оплата заказа %' THEN RAISE; END IF;
    END;

    BEGIN
        PERFORM shop.confirm_order(9002);
        RAISE EXCEPTION 'Принят заказ с нехваткой товара';
    EXCEPTION WHEN raise_exception THEN
        GET STACKED DIAGNOSTICS error_message = MESSAGE_TEXT;
        IF error_message NOT LIKE 'Недостаточно товара 2%' THEN RAISE; END IF;
    END;

    IF (SELECT on_hand FROM shop.inventory WHERE product_id = 1) <> initial_stock
       OR (SELECT status FROM shop.orders WHERE order_id = 9002) <> 'draft'
       OR EXISTS (SELECT 1 FROM shop.stock_movements WHERE order_id = 9002) THEN
        RAISE EXCEPTION 'Не все изменения неудачного подтверждения откатились';
    END IF;

    IF NOT shop.confirm_order(9001) THEN
        RAISE EXCEPTION 'Заказ не подтвержден';
    END IF;
    IF shop.confirm_order(9001) THEN
        RAISE EXCEPTION 'Повторный вызов снова подтвердил заказ';
    END IF;
    IF (SELECT on_hand FROM shop.inventory WHERE product_id = 1) <> initial_stock - 1
       OR (SELECT status FROM shop.orders WHERE order_id = 9001) <> 'confirmed'
       OR (SELECT count(*) FROM shop.stock_movements WHERE order_id = 9001) <> 1 THEN
        RAISE EXCEPTION 'Некорректное списание';
    END IF;

    BEGIN
        UPDATE shop.order_items SET quantity = 2 WHERE order_id = 9001;
        RAISE EXCEPTION 'Изменен состав подтвержденного заказа';
    EXCEPTION WHEN raise_exception THEN
        GET STACKED DIAGNOSTICS error_message = MESSAGE_TEXT;
        IF error_message NOT LIKE 'Изменять позиции и оплаты%' THEN RAISE; END IF;
    END;
END;
$$;

ROLLBACK;
\echo 'OK: constraints, reconciliation, checkout rollback and repeat call.'

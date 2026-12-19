BEGIN;

CREATE FUNCTION shop.require_draft_order() RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    target_order bigint;
    order_status text;
BEGIN
    IF TG_OP = 'UPDATE' AND NEW.order_id IS DISTINCT FROM OLD.order_id THEN
        RAISE EXCEPTION 'Нельзя перенести запись в другой заказ';
    END IF;

    IF TG_OP = 'DELETE' THEN
        target_order := OLD.order_id;
    ELSE
        target_order := NEW.order_id;
    END IF;

    SELECT status INTO order_status FROM shop.orders
    WHERE order_id = target_order FOR NO KEY UPDATE;
    IF order_status IS DISTINCT FROM 'draft' THEN
        RAISE EXCEPTION 'Изменять позиции и оплаты можно только у черновика заказа %', target_order;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER order_items_draft_only
    BEFORE INSERT OR UPDATE OR DELETE ON shop.order_items
    FOR EACH ROW EXECUTE FUNCTION shop.require_draft_order();

CREATE TRIGGER payments_draft_only
    BEFORE INSERT OR UPDATE OR DELETE ON shop.payments
    FOR EACH ROW EXECUTE FUNCTION shop.require_draft_order();

CREATE FUNCTION shop.confirm_order(target_order bigint) RETURNS boolean
LANGUAGE plpgsql AS $$
DECLARE
    order_status text;
    order_created_at timestamptz;
    total numeric;
    paid numeric;
    line record;
BEGIN
    SELECT status, created_at INTO order_status, order_created_at
    FROM shop.orders WHERE order_id = target_order FOR NO KEY UPDATE;

    IF NOT FOUND THEN
        RAISE EXCEPTION 'Заказ % не найден', target_order;
    END IF;
    IF order_status = 'confirmed' THEN
        RETURN false;
    END IF;
    IF order_status <> 'draft' THEN
        RAISE EXCEPTION 'Подтверждать можно только черновик заказа %', target_order;
    END IF;

    SELECT SUM(quantity * unit_price) INTO total FROM shop.order_items
    WHERE order_id = target_order;
    IF total IS NULL THEN
        RAISE EXCEPTION 'В заказе % нет позиций', target_order;
    END IF;

    SELECT amount INTO paid FROM shop.payments
    WHERE order_id = target_order AND status = 'captured';
    IF paid IS DISTINCT FROM total THEN
        RAISE EXCEPTION 'Оплата заказа % не совпадает с суммой позиций', target_order;
    END IF;

    IF clock_timestamp() < order_created_at THEN
        RAISE EXCEPTION 'Заказ % датирован будущим', target_order;
    END IF;

    FOR line IN
        SELECT product_id, quantity FROM shop.order_items
        WHERE order_id = target_order ORDER BY product_id
    LOOP
        UPDATE shop.inventory SET on_hand = on_hand - line.quantity
        WHERE product_id = line.product_id AND on_hand >= line.quantity;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Недостаточно товара % для заказа %', line.product_id, target_order;
        END IF;

        INSERT INTO shop.stock_movements (order_id, product_id) VALUES (target_order, line.product_id);
    END LOOP;

    UPDATE shop.orders SET status = 'confirmed', confirmed_at = clock_timestamp()
    WHERE order_id = target_order;
    RETURN true;
END;
$$;

COMMIT;

BEGIN;

INSERT INTO shop.customers VALUES
    (1, 'Анна Орлова', 'anna@example.test'),
    (2, 'Иван Соколов', 'ivan@example.test'),
    (3, 'Мария Белова', 'maria@example.test');

INSERT INTO shop.categories VALUES
    (1, 'Игровые устройства'), (2, 'Накопители'), (3, 'Периферия');

INSERT INTO shop.brands VALUES (1, 'Orbit'), (2, 'Northbyte'), (3, 'Vector');

INSERT INTO shop.products VALUES
    (1, 'CON-001', 'Игровая консоль', 1, 1, 44990),
    (2, 'PAD-001', 'Беспроводной геймпад', 1, 1, 6990),
    (3, 'SSD-001', 'SSD 1 ТБ', 2, 2, 8990),
    (4, 'AUD-001', 'Игровая гарнитура', 3, 3, 5490),
    (5, 'HDM-001', 'Кабель HDMI', 3, 3, 1490),
    (6, 'DCK-001', 'Док-станция', 3, 2, 3990);

INSERT INTO shop.inventory VALUES
    (1, 8), (2, 14), (3, 12), (4, 9), (5, 24), (6, 6);

INSERT INTO shop.payment_methods VALUES (1, 'Карта'), (2, 'СБП');

INSERT INTO shop.orders (order_id, customer_id, created_at, status, confirmed_at) VALUES
    (101, 1, '2025-03-03 10:00+00', 'confirmed', '2025-03-03 10:05+00'),
    (102, 2, '2025-03-05 11:00+00', 'confirmed', '2025-03-05 11:03+00'),
    (103, 1, '2025-03-07 12:00+00', 'confirmed', '2025-03-07 12:02+00'),
    (104, 3, '2025-03-09 09:00+00', 'confirmed', '2025-03-09 09:04+00'),
    (105, 2, '2025-03-10 10:00+00', 'draft', NULL),
    (106, 3, '2025-03-11 11:00+00', 'draft', NULL),
    (107, 1, '2025-04-01 10:00+00', 'confirmed', '2025-04-01 10:04+00');

INSERT INTO shop.order_items VALUES
    (101, 1, 1, 44990), (101, 2, 1, 6490),
    (102, 3, 2, 8990), (102, 5, 1, 1490),
    (103, 4, 1, 5490), (103, 6, 1, 3990),
    (104, 2, 2, 6990), (104, 5, 2, 1290),
    (105, 3, 1, 8990), (106, 4, 1, 5490),
    (107, 1, 1, 44990);

INSERT INTO shop.payments VALUES
    (1, 101, 1, '2025-03-03 10:01+00', 51480, 'failed'),
    (2, 101, 2, '2025-03-03 10:04+00', 51480, 'captured'),
    (3, 102, 1, '2025-03-05 11:02+00', 19470, 'captured'),
    (4, 103, 2, '2025-03-07 12:01+00', 9480, 'captured'),
    (5, 104, 1, '2025-03-09 09:03+00', 16560, 'captured'),
    (6, 106, 1, '2025-03-11 11:02+00', 5490, 'failed'),
    (7, 107, 2, '2025-04-01 10:03+00', 44990, 'captured');

INSERT INTO shop.stock_movements (order_id, product_id, recorded_at)
SELECT i.order_id, i.product_id, o.confirmed_at
FROM shop.order_items i JOIN shop.orders o USING (order_id)
WHERE o.status = 'confirmed';

COMMIT;

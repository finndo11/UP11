\pset pager off

\echo '>>> D01: создание заказа + позиций в одной транзакции (COMMIT)'

DELETE FROM sc.order_items WHERE order_id IN (
    SELECT order_id FROM sc.orders WHERE order_number = 'TEST-D01-0001');
DELETE FROM sc.orders WHERE order_number = 'TEST-D01-0001';

BEGIN;

INSERT INTO sc.orders
(order_number, device_id, status_id, received_date,
    planned_completion_date, actual_completion_date, employee_id, description)
VALUES
('TEST-D01-0001', 3, 1, now(),
    now() + INTERVAL '5 days', NULL, 2,
    'Тестовый заказ D01: атомарное создание с позициями')
RETURNING order_id AS new_order_id;

INSERT INTO sc.order_items (order_id, service_id, quantity, unit_price)
SELECT
(SELECT order_id FROM sc.orders WHERE order_number = 'TEST-D01-0001'),
s.service_id,
CASE WHEN s.service_id = 8 THEN 2 ELSE 1 END,
s.current_price
FROM sc.services s
WHERE s.name IN ('Диагностика ноутбука', 'Апгрейд ОЗУ (8 ГБ)');

SELECT o.order_number, os.name AS status, COUNT(oi.order_item_id) AS items,
SUM(oi.line_total) AS total
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
LEFT JOIN sc.order_items oi ON oi.order_id = o.order_id
WHERE o.order_number = 'TEST-D01-0001'
GROUP BY o.order_number, os.name;

COMMIT;

\echo '>>> D01: COMMIT выполнен — заказ и позиции сохранены атомарно.'

SELECT 'после_COMMIT' AS stage, COUNT(*) AS positions
FROM sc.order_items oi
JOIN sc.orders o ON o.order_id = oi.order_id
WHERE o.order_number = 'TEST-D01-0001';

\echo '>>> D02: изменение статуса заказа на «завершён» + фактическая дата'

BEGIN;

UPDATE sc.orders
SET status_id = 3,
actual_completion_date = now(),
description = 'Тестовый заказ D01 завершён (D02)'
WHERE order_number = 'TEST-D01-0001';

SELECT o.order_number, os.name AS status,
o.actual_completion_date, o.planned_completion_date
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
WHERE o.order_number = 'TEST-D01-0001';

COMMIT;

\echo '>>> D02: COMMIT — заказ завершён, фактическая дата проставлена.'

\echo '>>> D03: удаление тестового заказа со ссылочной целостностью'

BEGIN;

DELETE FROM sc.order_items
WHERE order_id = (SELECT order_id FROM sc.orders WHERE order_number = 'TEST-D01-0001');

DELETE FROM sc.orders WHERE order_number = 'TEST-D01-0001';

SELECT
(SELECT COUNT(*) FROM sc.orders WHERE order_number = 'TEST-D01-0001') AS orders_left,
(SELECT COUNT(*) FROM sc.order_items oi
    JOIN sc.orders o ON o.order_id = oi.order_id
    WHERE o.order_number = 'TEST-D01-0001') AS items_left;

COMMIT;

\echo '>>> D03: COMMIT — тестовый заказ удалён, ссылочная целостность соблюдена.'

\echo '>>> D04: транзакция с ROLLBACK — исходные данные сохранены'

INSERT INTO sc.orders
(order_number, device_id, status_id, received_date,
    planned_completion_date, actual_completion_date, employee_id, description)
VALUES
('TEST-D04-0001', 5, 1, now(),
    now() + INTERVAL '3 days', NULL, 1,
    'Тестовый заказ D04: исходное состояние')
ON CONFLICT (order_number) DO UPDATE
SET description = EXCLUDED.description;

\echo '--- исходное состояние TEST-D04-0001 ---'
SELECT o.order_number, os.name AS status, o.description
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
WHERE o.order_number = 'TEST-D04-0001';

BEGIN;
UPDATE sc.orders
SET status_id = 4,
description = 'ИЗМЕНЕНО В ТРАНЗАКЦИИ (должно быть откачено)'
WHERE order_number = 'TEST-D04-0001';

\echo '--- состояние внутри транзакции (до ROLLBACK) ---'
SELECT o.order_number, os.name AS status, o.description
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
WHERE o.order_number = 'TEST-D04-0001';

ROLLBACK;

\echo '>>> D04: ROLLBACK выполнен.'

\echo '--- состояние после ROLLBACK (должно совпадать с исходным) ---'
SELECT o.order_number, os.name AS status, o.description
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
WHERE o.order_number = 'TEST-D04-0001';

DELETE FROM sc.order_items WHERE order_id IN (
    SELECT order_id FROM sc.orders WHERE order_number = 'TEST-D04-0001');
DELETE FROM sc.orders WHERE order_number = 'TEST-D04-0001';

\echo '>>> D04: тестовая запись очищена. Основной набор не затронут.'

SELECT 'clients' AS t, COUNT(*) FROM sc.clients UNION ALL
SELECT 'devices', COUNT(*) FROM sc.devices UNION ALL
SELECT 'orders', COUNT(*) FROM sc.orders UNION ALL
SELECT 'order_items', COUNT(*) FROM sc.order_items;

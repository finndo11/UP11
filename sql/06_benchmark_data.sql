\set ON_ERROR_STOP on
BEGIN;

SELECT setseed(0.42);

INSERT INTO sc.orders
(order_number, device_id, status_id, received_date,
    planned_completion_date, actual_completion_date, employee_id, description)
SELECT
'BM-2024-' || lpad(g::text, 6, '0'),
(g % 30) + 1,
CASE
WHEN r < 0.40 THEN 3
WHEN r < 0.65 THEN 2
WHEN r < 0.85 THEN 1
ELSE 4
END,
received_ts,
CASE WHEN r2 > 0.10 THEN received_ts + (random() * INTERVAL '12 days') + INTERVAL '2 days'
ELSE NULL END,
CASE WHEN r < 0.40 THEN received_ts + (random() * INTERVAL '10 days') + INTERVAL '1 day'
ELSE NULL END,
(g % 4) + 1,
'Нагрузочный заказ #' || g
FROM (
    SELECT
    g,
    random() AS r,
    random() AS r2,

    TIMESTAMP '2024-12-08 09:00:00'
    + (g % 730) * INTERVAL '1 day'
    + (random() * INTERVAL '10 hours') AS received_ts
    FROM generate_series(1, 12000) AS g
) s;

INSERT INTO sc.order_items (order_id, service_id, quantity, unit_price)
SELECT
o.order_id,
s.service_id,
1 AS quantity,
s.current_price AS unit_price
FROM sc.orders o
CROSS JOIN LATERAL (
    SELECT service_id, current_price
    FROM sc.services
    WHERE is_active
    ORDER BY service_id
    OFFSET (floor(random() * 10))::int
    LIMIT 1
) s
WHERE o.order_number LIKE 'BM-%'
LIMIT 12000;

INSERT INTO sc.order_items (order_id, service_id, quantity, unit_price)
SELECT
o.order_id,
s2.service_id,
CASE WHEN s2.service_id = 8 THEN 2 ELSE 1 END,
s2.current_price
FROM sc.orders o
CROSS JOIN LATERAL (
    SELECT service_id, current_price
    FROM sc.services
    WHERE is_active
    ORDER BY service_id
    OFFSET ((floor(random() * 9))::int + 1)
    LIMIT 1
) s2
WHERE o.order_number LIKE 'BM-%'
AND NOT EXISTS (
    SELECT 1 FROM sc.order_items oi
    WHERE oi.order_id = o.order_id AND oi.service_id = s2.service_id
)
LIMIT 12000;

COMMIT;

\echo '=== Нагрузочный набор загружен ==='
SELECT 'orders_total' AS t, COUNT(*) FROM sc.orders
UNION ALL SELECT 'orders_benchmark', COUNT(*) FROM sc.orders WHERE order_number LIKE 'BM-%'
UNION ALL SELECT 'order_items_total', COUNT(*) FROM sc.order_items;

SELECT 'completed_without_date' AS check_name, COUNT(*) AS n
FROM sc.orders WHERE status_id = 3 AND actual_completion_date IS NULL
UNION ALL
SELECT 'noncompleted_with_date', COUNT(*)
FROM sc.orders WHERE status_id <> 3 AND actual_completion_date IS NOT NULL;

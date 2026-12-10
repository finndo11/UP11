\pset pager off
\pset title 'Q01 — Активные заказы за период (WHERE, ORDER BY)'

SELECT
o.order_number,
os.name AS status,
o.received_date,
o.planned_completion_date,
c.last_name || ' ' || c.first_name AS client_name,
d.brand || ' ' || d.model AS device_name,
e.last_name || ' ' || e.first_name AS employee_name
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
JOIN sc.devices d ON d.device_id = o.device_id
JOIN sc.clients c ON c.client_id = d.client_id
JOIN sc.employees e ON e.employee_id= o.employee_id
WHERE os.is_active_state
AND o.received_date >= TIMESTAMP '2026-09-01 00:00:00'
AND o.received_date < TIMESTAMP '2026-12-08 00:00:00'
ORDER BY o.received_date DESC, o.order_number;

\pset title 'Q02 — Поиск клиента/устройства по части имени (ILIKE)'

SELECT
c.client_id,
c.last_name || ' ' || c.first_name AS client_name,
c.phone,
d.device_id,
d.category,
d.brand || ' ' || d.model AS device_name,
d.serial_number
FROM sc.clients c
JOIN sc.devices d ON d.client_id = c.client_id
WHERE c.last_name ILIKE '%ов%'
OR c.first_name ILIKE '%анн%'
OR d.model ILIKE '%thinkpad%'
ORDER BY c.last_name, c.first_name, d.device_id;

\pset title 'Q03 — Заказы с клиентом, устройством и сотрудником (JOIN 3+ таблиц)'

SELECT
o.order_number,
o.received_date,
os.name AS status,
c.last_name || ' ' || c.first_name AS client_name,
c.phone AS client_phone,
d.category || ' ' || d.brand || ' ' || d.model AS device,
e.last_name || ' ' || e.first_name AS employee_name,
e.position AS employee_position
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
JOIN sc.devices d ON d.device_id = o.device_id
JOIN sc.clients c ON c.client_id = d.client_id
JOIN sc.employees e ON e.employee_id= o.employee_id
WHERE o.order_number NOT LIKE 'BM-%'
ORDER BY o.received_date DESC
LIMIT 15;

\pset title 'Q04 — Все клиенты, включая без заказов, с количеством заказов (LEFT JOIN, COUNT, GROUP BY)'

SELECT
c.client_id,
c.last_name || ' ' || c.first_name AS client_name,
COUNT(o.order_id) AS orders_count,
COUNT(o.order_id) FILTER (WHERE os.name = 'завершён') AS completed_count
FROM sc.clients c
LEFT JOIN sc.devices d ON d.client_id = c.client_id
LEFT JOIN sc.orders o ON o.device_id = d.device_id
LEFT JOIN sc.order_statuses os ON os.status_id = o.status_id
GROUP BY c.client_id, c.last_name, c.first_name
ORDER BY orders_count DESC, c.last_name;

\pset title 'Q05 — Стоимость каждого заказа по позициям (SUM, GROUP BY)'

SELECT
o.order_number,
os.name AS status,
COUNT(oi.order_item_id) AS items_count,
SUM(oi.line_total) AS total_amount
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
LEFT JOIN sc.order_items oi ON oi.order_id = o.order_id
WHERE o.order_number NOT LIKE 'BM-%'
GROUP BY o.order_number, os.name
ORDER BY total_amount DESC NULLS LAST;

\pset title 'Q06 — Сотрудники с >= заданного числа завершённых заказов (GROUP BY, HAVING)'

SELECT
e.employee_id,
e.last_name || ' ' || e.first_name AS employee_name,
e.position,
COUNT(o.order_id) AS completed_orders
FROM sc.employees e
JOIN sc.orders o ON o.employee_id = e.employee_id
JOIN sc.order_statuses os ON os.status_id = o.status_id AND os.name = 'завершён'
GROUP BY e.employee_id, e.last_name, e.first_name, e.position
HAVING COUNT(o.order_id) >= 2
ORDER BY completed_orders DESC;

\pset title 'Q07 — Заказы дороже средней стоимости (подзапрос/CTE, агрегирование)'

WITH order_totals AS (
    SELECT
    o.order_id,
    o.order_number,
    o.status_id,
    SUM(oi.line_total) AS total_amount
    FROM sc.orders o
    JOIN sc.order_items oi ON oi.order_id = o.order_id
    GROUP BY o.order_id, o.order_number, o.status_id
)
SELECT
ot.order_number,
os.name AS status,
ot.total_amount,
(SELECT ROUND(AVG(total_amount), 2) FROM order_totals) AS avg_amount
FROM order_totals ot
JOIN sc.order_statuses os ON os.status_id = ot.status_id
WHERE ot.total_amount > (SELECT AVG(total_amount) FROM order_totals)
ORDER BY ot.total_amount DESC
LIMIT 15;

\pset title 'Q08 — Просроченные незавершённые заказы (сравнение дат, фильтр по статусу)'

SELECT
o.order_number,
os.name AS status,
c.last_name || ' ' || c.first_name AS client_name,
d.brand || ' ' || d.model AS device_name,
o.received_date,
o.planned_completion_date,
(CURRENT_DATE - o.planned_completion_date::date) AS days_overdue
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
JOIN sc.devices d ON d.device_id = o.device_id
JOIN sc.clients c ON c.client_id = d.client_id
WHERE os.is_active_state
AND o.planned_completion_date IS NOT NULL
AND o.planned_completion_date < now()
ORDER BY o.planned_completion_date
LIMIT 15;

\pset title 'Q09 — Наиболее востребованные услуги (JOIN, GROUP BY, ORDER BY, LIMIT)'

SELECT
s.service_id,
s.name AS service_name,
sc_cat.name AS category,
s.current_price,
COUNT(oi.order_item_id) AS times_used,
SUM(oi.quantity) AS total_quantity,
SUM(oi.line_total) AS total_revenue
FROM sc.services s
JOIN sc.order_items oi ON oi.service_id = s.service_id
LEFT JOIN sc.service_categories sc_cat ON sc_cat.category_id = s.category_id
GROUP BY s.service_id, s.name, sc_cat.name, s.current_price
ORDER BY times_used DESC, total_revenue DESC
LIMIT 10;

\pset title 'Q10 — Сводка за месяц: кол-во по статусам и стоимость завершённых (CASE/FILTER)'

SELECT
TO_CHAR(o.received_date, 'YYYY-MM') AS month,
COUNT(*) AS orders_total,
COUNT(*) FILTER (WHERE os.name = 'принят') AS accepted,
COUNT(*) FILTER (WHERE os.name = 'выполняется') AS in_progress,
COUNT(*) FILTER (WHERE os.name = 'завершён') AS completed,
COUNT(*) FILTER (WHERE os.name = 'отменён') AS cancelled,
SUM(oi.line_total) FILTER (WHERE os.name = 'завершён') AS completed_revenue
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
LEFT JOIN sc.order_items oi ON oi.order_id = o.order_id
WHERE o.received_date >= TIMESTAMP '2026-11-01 00:00:00'
AND o.received_date < TIMESTAMP '2026-12-01 00:00:00'
GROUP BY TO_CHAR(o.received_date, 'YYYY-MM')
ORDER BY month;

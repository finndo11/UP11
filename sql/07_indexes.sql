DROP INDEX IF EXISTS sc.idx_order_items_order_cover;
CREATE INDEX idx_order_items_order_cover
ON sc.order_items (order_id)
INCLUDE (service_id, quantity, line_total);

DROP INDEX IF EXISTS sc.idx_orders_received_date;
CREATE INDEX idx_orders_received_date ON sc.orders (received_date);

DROP INDEX IF EXISTS sc.idx_orders_status_planned_partial;
CREATE INDEX idx_orders_status_planned_partial
ON sc.orders (status_id, planned_completion_date)
WHERE planned_completion_date IS NOT NULL;

ANALYZE sc.orders;
ANALYZE sc.order_items;

\echo '=== Индексы схемы sc после создания I01–I03 ==='
SELECT
tablename AS table_name,
indexname AS index_name,
CASE WHEN indexdef LIKE '%USING btree%' THEN 'btree' ELSE 'other' END AS method,
indexdef
FROM pg_indexes
WHERE schemaname = 'sc'
ORDER BY tablename, indexname;

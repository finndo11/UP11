# Таблица приёмочных проверок (критерии A01–A13)

**Проект:** База данных сервисного центра по ремонту техники
**СУБД:** PostgreSQL 17.12 (Debian 17.12-0+deb13u1)
**БД:** `service_center`, схема `sc`
**Дата проверок:** 2026-12-08

Все проверки выполнены на развёрнутой базе с реальными данными (основной набор +
нагрузочный набор: 12 050 заказов, 24 133 позиции). Сообщения об ошибках — реальные
ответы PostgreSQL. Негативные проверки изолированы от основного набора и не повредили
данные (см. `constraint_checks.txt`, `role_checks.txt`).

---

| Код | Действие (проверка) | Ожидаемый результат | Фактический результат | Статус | Материал |
|---|---|---|---|---|---|
| **A01** | ER-диаграмма и словарь данных соответствуют фактической схеме | 8 таблиц схемы `sc`, все PK/FK/связи совпадают с БД | ER-диаграмма содержит 8 таблиц (`clients`, `devices`, `employees`, `service_categories`, `services`, `order_statuses`, `orders`, `order_items`), 7 связей 1:N; словарь `data_dictionary.md` сгенерирован из live-схемы (196 строк) — поля, типы, ключи, ограничения совпадают с `information_schema` | ✅ PASS | `design/erd.png`, `design/erd.pdf`, `design/data_dictionary.md` |
| **A02** | База и схема создаются SQL с нуля; ≥6 связанных таблиц | `CREATE DATABASE` + `CREATE SCHEMA` + ≥6 таблиц со связями | `01_create_database.sql` создаёт БД `service_center` и схему `sc` (к `postgres`, вне транзакции); `02_schema.sql` создаёт 8 таблиц, 7 FK, 3 представления. Повторный запуск на чистой БД эквивалентен | ✅ PASS | `sql/01_create_database.sql`, `sql/02_schema.sql` |
| **A03** | Нельзя добавить запись с несуществующим обязательным FK | Отказ с `violates foreign key constraint` | `INSERT INTO orders(device_id=99999)` → `ERROR: insert or update on table "orders" violates foreign key constraint "fk_orders_device"`. Аналогично для `order_items(order_id=999999)` | ✅ PASS | `evidence/constraint_checks.txt` |
| **A04** | Дубликат UNIQUE и нарушение CHECK отклоняются; обязательные поля проверены | Отказ по UNIQUE/CHECK/NOT NULL | Дубликат `phone` → `uq_clients_phone`; дубликат `order_number` → `uq_orders_number`; завершён без даты → `chk_orders_completed_has_date`; незавершён с датой → `chk_orders_date_only_completed`; план < приёма → `chk_orders_planned`; quantity≤0 → `chk_order_items_qty`; phone=NULL → NOT NULL; email без `@` → `chk_clients_email` | ✅ PASS | `evidence/constraint_checks.txt` |
| **A05** | Основной и нагрузочный наборы соответствуют минимальным объёмам | ≥20 клиентов, ≥30 устройств, ≥5 сотрудников, ≥10 услуг, ≥50 заказов, ≥100 позиций; нагрузка ≥10000 заказов; клиент без заказов; сотрудник без заказов; все статусы; просроченные | Основной: 20 клиентов, 30 устройств, 5 сотрудников, 10 услуг, 50 заказов, 133 позиции. Нагрузка: +12000 заказов, +24000 позиций (итого 12050/24133). Клиент без заказов: 4 шт. Сотрудник без заказов: `Лебедев` (employee_id=5, 0 заказов). Статусы: принят 12, выполняется 10, завершён 20, отменён 8. Просроченных активных: 18 | ✅ PASS | `sql/03_seed.sql`, `sql/06_benchmark_data.sql` |
| **A06** | Выполнены Q01–Q10; результаты соответствуют задачам | 10 запросов выполняются и возвращают осмысленные данные | Все 10 запросов выполнены без ошибок: Q01 (711 строк активных за период), Q02 (25 по ILIKE), Q03 (15 с JOIN 5 таблиц), Q04 (20 клиентов с COUNT, включая без заказов), Q05 (50 стоимостей), Q06 (4 сотрудника с ≥2 завершённых), Q07 (15 заказов дороже среднего), Q08 (просроченные), Q09 (топ-10 услуг), Q10 (сводка за месяц с FILTER) | ✅ PASS | `sql/04_queries.sql` |
| **A07** | Создание заказа и позиций атомарно; D02 и D03 выполняются корректно | D01 COMMIT сохраняет заказ+позиции; D02 меняет статус; D03 удаляет тестовую запись | D01: создан `TEST-D01-0001` + 2 позиции в одной транзакции, COMMIT, подтверждено 2 позиции после. D02: статус → «завершён», `actual_completion_date` проставлена, CHECK прошёл. D03: удалены позиции и заказ, `orders_left=0, items_left=0` | ✅ PASS | `sql/05_dml_transactions.sql` |
| **A08** | ROLLBACK отменяет тестовое изменение | После ROLLBACK данные вернулись к исходным | D04: внутри транзакции статус изменён на «отменён», после ROLLBACK статус остался «принят», описание исходное. Объёмы после всех DML: 12050 заказов, 24133 позиции (не изменились) | ✅ PASS | `sql/05_dml_transactions.sql` |
| **A09** | 3 обоснованных индекса; сохранены 2 сравнения планов до/после | I01–I03 созданы и обоснованы; `plans_before.txt`, `plans_after.txt` | I01 `idx_order_items_order_cover` (INCLUDE), I02 `idx_orders_received_date`, I03 `idx_orders_status_planned_partial` (составной частичный). Запрос A: Seq Scan → Index Scan Backward, 2.647→0.285 мс (×9.3). Запрос B: Seq Scan сохранён (селективность 88% — корректно, ТЗ запрещает отключать seq scan) | ✅ PASS | `sql/07_indexes.sql`, `evidence/plans_before.txt`, `evidence/plans_after.txt`, `evidence/plan_comparison.md` |
| **A10** | Оператор читает, добавляет, изменяет заказы/позиции, но не удаляет, не меняет справочники/структуру | SELECT/INSERT/UPDATE на orders/order_items — OK; DELETE/DDL/изменение справочников — отказ | `sc_operator`: SELECT clients(20)/orders(12050) OK; INSERT orders OK; UPDATE orders OK; INSERT order_items OK. DELETE order_items → `permission denied`; INSERT clients → `permission denied`; UPDATE services → `permission denied`; CREATE TABLE → `permission denied for schema sc`; CREATE ROLE → `permission denied to create role` | ✅ PASS | `sql/08_roles.sql`, `evidence/role_checks.txt` |
| **A11** | Наблюдатель читает, но не может изменять данные или структуру | SELECT — OK; INSERT/UPDATE/DELETE/DDL — отказ | `sc_observer`: SELECT orders(12050)/v_order_total OK. INSERT orders → `permission denied for table orders`; UPDATE orders → `permission denied`; DELETE orders → `permission denied`; DROP TABLE → `must be owner of table` | ✅ PASS | `sql/08_roles.sql`, `evidence/role_checks.txt` |
| **A12** | Резервная копия восстановлена в отдельную базу; результаты сверкены | `pg_dump` → восстановление в `service_center_test` → совпадение таблиц/данных/индексов/ограничений | `database.dump` (593K, custom format) восстановлен в `service_center_test`. Сверка: 8 таблиц — OK (20/30/5/10/6/4/12050/24133), 11 таблиц, 27 индексов, 79 ограничений, 3 представления — все совпали. Сумма line_total: 222 501 155.00 — совпала | ✅ PASS | `backup/database.dump`, `evidence/backup_verify.txt` |
| **A13** | Комплект воспроизводим; отчёт отражает выполненное; секретов нет | Полнотью воспроизводимые SQL-скрипты; паролей в файлах нет | Все 8 SQL-файлов выполняются последовательно на чистой БД (проверено на `service_center_test`). Пароли ролей не публикуются — назначаются локально `ALTER ROLE ... PASSWORD` (см. README, раздел «Назначение паролей»). В `database.dump` паролей нет (роли выгружаются отдельным `08_roles.sql`) | ✅ PASS | `README.md`, все файлы `sql/` |

---

## Итог

**Все 13 критериев приёмки (A01–A13) — PASS.**

Дополнительные замечания:
- Все SQL-скрипты прошли валидацию на реальном PostgreSQL 17.12 (не на эмуляторе).
- Планы выполнения `EXPLAIN (ANALYZE, BUFFERS)` — реальные, сняты на нагрузочном наборе.
- Проверки прав выполнены отдельными TCP-подключениями под `sc_operator` и `sc_observer` с парольной аутентификацией (md5).
- Негативные проверки ограничений и прав изолированы — основной и нагрузочный наборы не повреждены (объёмы после всех тестов: 12050 заказов, 24133 позиции).

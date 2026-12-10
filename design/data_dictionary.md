# Словарь данных базы данных `service_center` (схема `sc`)

**СУБД:** PostgreSQL 17+  
**Нормализация:** 3НФ  
**Способ генерации:** построен напрямую из исходных SQL-файлов `sql/02_schema.sql` и `sql/03_seed.sql`.

**Условные обозначения:**

| Метка | Значение |
|---|---|
| PK | Первичный ключ |
| FK | Внешний ключ (с указанием ссылочной таблицы) |
| UQ | Уникальное ограничение |
| G | `GENERATED ALWAYS AS IDENTITY` (суррогатный ключ) |
| S | `GENERATED ALWAYS AS (...) STORED` (вычисляемое поле) |

**Объёмы данных** (после `03_seed.sql` + `06_benchmark_data.sql`): 20 клиентов, 30 устройств, 5 сотрудников, 6 категорий услуг, 10 услуг, 4 статуса, 12 050 заказов, 24 133 позиции заказов.

---

## 1. Таблица `sc.clients`

**Назначение.** Клиенты сервисного центра. У клиента может быть несколько устройств; связь с устройствами 1:N реализована в таблице `devices`.

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `client_id` | bigint | NOT NULL | PK, G | — | Суррогатный ПК (IDENTITY) |
| `last_name` | varchar(50) | NOT NULL |  | — | Фамилия |
| `first_name` | varchar(50) | NOT NULL |  | — | Имя |
| `middle_name` | varchar(50) | NULL |  | — | Отчество |
| `phone` | varchar(20) | NOT NULL | UQ | — | Контактный телефон, уникальный |
| `email` | varchar(100) | NULL | UQ | — | Электронная почта, уникальная, может быть NULL |
| `address` | text | NULL |  | — | Адрес проживания/доставки |
| `created_at` | timestamp | NOT NULL |  | now() | Дата-время регистрации клиента |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `clients_pkey` | PRIMARY KEY | `PRIMARY KEY (client_id)` |
| `uq_clients_phone` | UNIQUE | `UNIQUE (phone)` |
| `uq_clients_email` | UNIQUE | `UNIQUE (email)` |
| `chk_clients_email` | CHECK | `email IS NULL OR email ~* '^[^@]+@[^@]+\.[^@]+$'` (формат e-mail, регистронезависимо) |

---

## 2. Таблица `sc.devices`

**Назначение.** Устройства клиентов. Связь M:1 с `clients` — у одного клиента несколько устройств. На устройство ссылается заказ (`orders.device_id`).

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `device_id` | bigint | NOT NULL | PK, G | — | Суррогатный ПК (IDENTITY) |
| `client_id` | bigint | NOT NULL | FK→clients | — | Владелец устройства (FK → clients) |
| `category` | varchar(50) | NOT NULL |  | — | Категория устройства из справочника (см. CHECK) |
| `brand` | varchar(50) | NOT NULL |  | — | Производитель |
| `model` | varchar(100) | NOT NULL |  | — | Модель устройства |
| `serial_number` | varchar(100) | NULL | UQ | — | Серийный номер, уникальный (NULL допустим) |
| `imei` | varchar(20) | NULL |  | — | IMEI для мобильных устройств (NULL для прочих) |
| `defect_description` | text | NULL |  | — | Заявленная клиентом неисправность |
| `created_at` | timestamp | NOT NULL |  | now() | Дата-время внесения устройства в базу |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `devices_pkey` | PRIMARY KEY | `PRIMARY KEY (device_id)` |
| `fk_devices_client` | FOREIGN KEY | `FOREIGN KEY (client_id) REFERENCES clients(client_id) ON DELETE CASCADE` |
| `uq_devices_serial` | UNIQUE | `UNIQUE (serial_number)` |
| `chk_devices_category` | CHECK | `category IN ('ноутбук','смартфон','планшет','моноблок','монитор','принтер','МФУ','телевизор','игровая консоль','другое')` |

---

## 3. Таблица `sc.employees`

**Назначение.** Сотрудники сервисного центра (мастера, приёмщики, инженеры). На сотрудника ссылается заказ (`orders.employee_id`) как на ответственного исполнителя.

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `employee_id` | bigint | NOT NULL | PK, G | — | Суррогатный ПК (IDENTITY) |
| `last_name` | varchar(50) | NOT NULL |  | — | Фамилия |
| `first_name` | varchar(50) | NOT NULL |  | — | Имя |
| `middle_name` | varchar(50) | NULL |  | — | Отчество |
| `position` | varchar(50) | NOT NULL |  | — | Должность из справочника (см. CHECK) |
| `phone` | varchar(20) | NOT NULL | UQ | — | Контактный телефон, уникальный |
| `hire_date` | date | NOT NULL |  | — | Дата приёма на работу (не позже сегодняшней) |
| `is_active` | boolean | NOT NULL |  | TRUE | TRUE — сотрудник работает сейчас |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `employees_pkey` | PRIMARY KEY | `PRIMARY KEY (employee_id)` |
| `uq_employees_phone` | UNIQUE | `UNIQUE (phone)` |
| `chk_employees_position` | CHECK | `position IN ('мастер','приёмщик','администратор','старший мастер','инженер')` |
| `chk_employees_hire` | CHECK | `hire_date <= CURRENT_DATE` |

---

## 4. Таблица `sc.service_categories`

**Назначение.** Справочник категорий услуг. Заполнен в `03_seed.sql` шестью записями (см. ниже).

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `category_id` | smallint | NOT NULL | PK, G | — | Суррогатный ПК (IDENTITY) |
| `name` | varchar(50) | NOT NULL | UQ | — | Название категории, уникальное |
| `description` | text | NULL |  | — | Описание категории |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `service_categories_pkey` | PRIMARY KEY | `PRIMARY KEY (category_id)` |
| `uq_service_categories_name` | UNIQUE | `UNIQUE (name)` |

**Данные справочника (seed):**

| category_id | name | description |
|---|---|---|
| 1 | Диагностика | Проверка работоспособности и выявление неисправностей |
| 2 | Ремонт железа | Замена или пайка компонентов, ремонт плат |
| 3 | Ремонт экранов | Замена дисплеев, тачскринов, стёкол |
| 4 | Программный ремонт | Переустановка ОС, восстановление данных, прошивка |
| 5 | Модификация | Апгрейд комплектующих: память, накопитель, батарея |
| 6 | Обслуживание | Чистка, замена термопасты, профилактика |

> *Значения `category_id` присваиваются IDENTITY по порядку вставки; в случае повторного наполнения могут отличаться — ориентиром служит поле `name`.*

---

## 5. Таблица `sc.services`

**Назначение.** Каталог услуг с текущей стоимостью. Связь M:1 с `service_categories`. Текущая цена `current_price` может меняться во времени; в момент оформления заказа её копия фиксируется в `order_items.unit_price`.

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `service_id` | bigint | NOT NULL | PK, G | — | Суррогатный ПК (IDENTITY) |
| `category_id` | smallint | NOT NULL | FK→service_categories | — | Категория услуги (FK → service_categories) |
| `name` | varchar(150) | NOT NULL | UQ | — | Название услуги, уникальное |
| `description` | text | NULL |  | — | Подробное описание услуги |
| `current_price` | numeric(12,2) | NOT NULL |  | — | ТЕКУЩАЯ стоимость (меняется во времени). В заказе фиксируется копия в `order_items.unit_price` |
| `estimated_hours` | numeric(5,1) | NULL |  | — | Нормативная трудоёмкость, часов |
| `is_active` | boolean | NOT NULL |  | TRUE | TRUE — услуга доступна для заказа |
| `created_at` | timestamp | NOT NULL |  | now() | Дата-время внесения услуги в каталог |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `services_pkey` | PRIMARY KEY | `PRIMARY KEY (service_id)` |
| `fk_services_category` | FOREIGN KEY | `FOREIGN KEY (category_id) REFERENCES service_categories(category_id) ON DELETE RESTRICT` |
| `uq_services_name` | UNIQUE | `UNIQUE (name)` |
| `chk_services_price` | CHECK | `current_price >= 0` |
| `chk_services_hours` | CHECK | `estimated_hours IS NULL OR estimated_hours > 0` |

---

## 6. Таблица `sc.order_statuses`

**Назначение.** Справочник статусов заказа с фиксированными кодами. Коды заданы в `03_seed.sql` и на них завязана бизнес-логика CHECK-ограничений таблицы `orders`.

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `status_id` | smallint | NOT NULL | PK | — | Код статуса (1–4), фиксирован |
| `name` | varchar(30) | NOT NULL | UQ | — | Название статуса, уникальное |
| `is_final` | boolean | NOT NULL |  | — | TRUE — конечный статус (завершён/отменён) |
| `is_active_state` | boolean | NOT NULL |  | — | TRUE — заказ в работе (принят/выполняется) |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `order_statuses_pkey` | PRIMARY KEY | `PRIMARY KEY (status_id)` |
| `uq_order_statuses_name` | UNIQUE | `UNIQUE (name)` |

**Данные справочника (seed):**

| status_id | name | is_final | is_active_state | Семантика |
|---|---|---|---|---|
| 1 | принят | FALSE | TRUE | Устройство принято в ремонт |
| 2 | выполняется | FALSE | TRUE | Ремонт в работе |
| 3 | завершён | TRUE | FALSE | Ремонт закончен, есть `actual_completion_date` |
| 4 | отменён | TRUE | FALSE | Заказ отменён клиентом/центром |

> *Коды статусов жёстко зафиксированы: на `status_id = 3` («завершён») опираются CHECK-ограничения `chk_orders_completed_has_date` и `chk_orders_date_only_completed` таблицы `orders`. Менять коды нельзя.*

---

## 7. Таблица `sc.orders`

**Назначение.** Заказы на ремонт. Каждый заказ относится к одному устройству (через него — к клиенту), имеет статус, ответственного сотрудника и набор позиций (`order_items`).

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `order_id` | bigint | NOT NULL | PK, G | — | Суррогатный ПК (IDENTITY) |
| `order_number` | varchar(30) | NOT NULL | UQ | — | Человекочитаемый номер (напр. SC-2026-0001), уникальный |
| `device_id` | bigint | NOT NULL | FK→devices | — | Ремонтируемое устройство (FK → devices), через него — владелец-клиент |
| `status_id` | smallint | NOT NULL | FK→order_statuses | 1 | Статус заказа (FK → order_statuses) |
| `received_date` | timestamp | NOT NULL |  | now() | Дата и время приёма устройства |
| `planned_completion_date` | timestamp | NULL |  | — | Плановая дата завершения (NULL — ещё неизвестна) |
| `actual_completion_date` | timestamp | NULL |  | — | Фактическая дата завершения. Обязательна при статусе «завершён» |
| `employee_id` | bigint | NOT NULL | FK→employees | — | Ответственный сотрудник (FK → employees) |
| `description` | text | NULL |  | — | Комментарий к заказу |
| `created_at` | timestamp | NOT NULL |  | now() | Дата-время создания записи заказа |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `orders_pkey` | PRIMARY KEY | `PRIMARY KEY (order_id)` |
| `uq_orders_number` | UNIQUE | `UNIQUE (order_number)` |
| `fk_orders_device` | FOREIGN KEY | `FOREIGN KEY (device_id) REFERENCES devices(device_id) ON DELETE RESTRICT` |
| `fk_orders_status` | FOREIGN KEY | `FOREIGN KEY (status_id) REFERENCES order_statuses(status_id) ON DELETE RESTRICT` |
| `fk_orders_employee` | FOREIGN KEY | `FOREIGN KEY (employee_id) REFERENCES employees(employee_id) ON DELETE RESTRICT` |
| `chk_orders_planned` | CHECK | `planned_completion_date IS NULL OR planned_completion_date >= received_date` |
| `chk_orders_actual` | CHECK | `actual_completion_date IS NULL OR actual_completion_date >= received_date` |
| `chk_orders_completed_has_date` | CHECK | `(status_id = 3 AND actual_completion_date IS NOT NULL) OR status_id <> 3` — у завершённого заказа обязателен `actual_completion_date` |
| `chk_orders_date_only_completed` | CHECK | `actual_completion_date IS NULL OR status_id = 3` — дата завершения возможна только у завершённого заказа |

**Бизнес-правила статусов (вытекают из CHECK):**
- Заказ со статусом «завершён» (`status_id = 3`) обязан иметь заполненный `actual_completion_date`.
- Обратное: заполнить `actual_completion_date` можно только для статуса «завершён».
- Обе даты завершения не могут быть раньше `received_date`.

---

## 8. Таблица `sc.order_items`

**Назначение.** Позиции заказа — реализует связь M:N между `orders` и `services`. Фиксирует цену услуги на момент оформления заказа (копия `services.current_price` → `unit_price`), чтобы история заказов не зависела от изменения прайса.

| Поле | Тип | Обяз. | Ключ | По умолч. | Описание |
|---|---|---|---|---|---|
| `order_item_id` | bigint | NOT NULL | PK, G | — | Суррогатный ПК (IDENTITY) |
| `order_id` | bigint | NOT NULL | FK→orders | — | Заказ, в который входит позиция (FK → orders) |
| `service_id` | bigint | NOT NULL | FK→services | — | Услуга позиции (FK → services) |
| `quantity` | smallint | NOT NULL |  | — | Количество услуг в позиции (≥ 1) |
| `unit_price` | numeric(12,2) | NOT NULL |  | — | Стоимость услуги, зафиксированная на момент оформления (копия `services.current_price`) |
| `line_total` | numeric(12,2) | NOT NULL | S | — | Сумма по позиции = `quantity × unit_price` (вычисляемое STORED-поле) |
| `created_at` | timestamp | NOT NULL |  | now() | Дата-время создания позиции |

**Ограничения:**

| Имя | Тип | Определение |
|---|---|---|
| `order_items_pkey` | PRIMARY KEY | `PRIMARY KEY (order_item_id)` |
| `fk_order_items_order` | FOREIGN KEY | `FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE` |
| `fk_order_items_service` | FOREIGN KEY | `FOREIGN KEY (service_id) REFERENCES services(service_id) ON DELETE RESTRICT` |
| `uq_order_items` | UNIQUE | `UNIQUE (order_id, service_id)` — одна услуга в одном заказе только один раз |
| `chk_order_items_qty` | CHECK | `quantity > 0` |
| `chk_order_items_price` | CHECK | `unit_price >= 0` |

---

## 9. Индексы

**Вспомогательные индексы на внешние ключи** (создаются в `sql/02_schema.sql`):

| Имя | Таблица | Колонка(и) | Назначение |
|---|---|---|---|
| `idx_devices_client` | devices | (client_id) | Ускорение JOIN устройств с клиентами |
| `idx_orders_device` | orders | (device_id) | Ускорение JOIN заказов с устройствами |
| `idx_orders_status` | orders | (status_id) | Фильтрация заказов по статусу |
| `idx_orders_employee` | orders | (employee_id) | Выборка заказов сотрудника |
| `idx_order_items_order` | order_items | (order_id) | JOIN позиций с заказом |
| `idx_order_items_service` | order_items | (service_id) | JOIN позиций с услугами |
| `idx_services_category` | services | (category_id) | Фильтрация услуг по категории |

**Оптимизирующие индексы** (создаются в `sql/07_indexes.sql`):

| Имя | Таблица | Колонка(и) | Тип | Назначение |
|---|---|---|---|---|
| `idx_order_items_order_cover` | order_items | (order_id) INCLUDE (service_id, quantity, line_total) | btree, покрывающий | Запрос сумм по позициям заказа без обращения к таблице |
| `idx_orders_received_date` | orders | (received_date) | btree | Сортировка/фильтр по дате приёма (Q01) |
| `idx_orders_status_planned_partial` | orders | (status_id, planned_completion_date) WHERE planned_completion_date IS NOT NULL | btree, частичный | Поиск заказов с просроченной плановой датой (Q08) |

После создания индексов выполняется `ANALYZE` по таблицам `orders` и `order_items` для актуализации статистики планировщика.

---

## 10. Представления (VIEW)

| Имя | Тип | Назначение |
|---|---|---|
| `sc.v_order_total` | `CREATE OR REPLACE VIEW` | Стоимость каждого заказа по позициям (`total_amount`, `items_count`) + сведения о клиенте, устройстве, статусе и мастере. Группировка по заказу с `LEFT JOIN` позиций. |
| `sc.v_active_orders` | `CREATE OR REPLACE VIEW` | Активные заказы (статусы «принят» и «выполняется», т.е. `is_active_state = TRUE`), отбирается из `v_order_total`, сортировка по `received_date`. |
| `sc.v_completed_orders` | `CREATE OR REPLACE VIEW` | Завершённые заказы (`name = 'завершён'`), отбирается из `v_order_total`, сортировка по `actual_completion_date DESC`. |

Все три представления определены в `sql/02_schema.sql` после создания таблиц.

---

## 11. Связи между таблицами

| Дочерняя таблица | Колонка | → | Родительская таблица | Колонка | Кратность | ON DELETE |
|---|---|---|---|---|---|---|
| `devices` | `client_id` | → | `clients` | `client_id` | 1:N | CASCADE |
| `services` | `category_id` | → | `service_categories` | `category_id` | 1:N | RESTRICT |
| `orders` | `device_id` | → | `devices` | `device_id` | 1:N | RESTRICT |
| `orders` | `status_id` | → | `order_statuses` | `status_id` | 1:N | RESTRICT |
| `orders` | `employee_id` | → | `employees` | `employee_id` | 1:N | RESTRICT |
| `order_items` | `order_id` | → | `orders` | `order_id` | 1:N | CASCADE |
| `order_items` | `service_id` | → | `services` | `service_id` | 1:N | RESTRICT |

**Семантика связей:**
- **1:N** `clients → devices` — у клиента несколько устройств.
- **1:N** `devices → orders` — у устройства несколько заказов в разные даты.
- **1:N** `employees → orders` — сотрудник ведёт несколько заказов.
- **1:N** `order_statuses → orders` — статус справочный, коды фиксированы.
- **1:N** `service_categories → services` — категория справочная.
- **M:N** `orders ↔ services` реализована через таблицу связи `order_items` (1:N `orders → order_items` и 1:N `services → order_items`), с уникальностью пары `(order_id, service_id)` — одна услуга в одном заказе вносится один раз с количеством.

**Политика удаления:**
- `CASCADE` — только при удалении клиента (удаляются его устройства) и при удалении заказа (удаляются его позиции).
- `RESTRICT` — для всех справочников (`service_categories`, `order_statuses`, `services`, `devices`, `employees`): нельзя удалить запись, на которую есть ссылки, пока не будут удалены/переназначены зависимые записи.

---

## 12. Роли и права доступа

Роли создаются в `sql/08_roles.sql`. Пароли назначаются отдельно (вне SQL-файлов) администратором.

| Роль | Назначение | Права на таблицы схемы `sc` | Права на последовательности |
|---|---|---|---|
| `sc_operator` | Оператор-приёмщик: оформляет заказы и их позиции | `SELECT` на все таблицы; `INSERT`, `UPDATE` на `orders` и `order_items` | `USAGE`, `SELECT` на все последовательности |
| `sc_observer` | Наблюдатель/аналитик: только чтение | `SELECT` на все таблицы | нет |

**Явные запреты для `sc_operator`** (настроены через `REVOKE`): нельзя изменять справочники `clients`, `devices`, `employees`, `services`, `service_categories`, `order_statuses`; нельзя удалять (`DELETE`, `TRUNCATE`) записи в `orders` и `order_items`. Это не даёт оператору «затереть» историю и справочники, оставляя только легитимный ввод новых заказов.

---

*Словарь сгенерирован из SQL-исходников проекта. Источники: `sql/02_schema.sql` (структура), `sql/03_seed.sql` (справочники), `sql/07_indexes.sql` (индексы), `sql/08_roles.sql` (роли).*

CREATE SCHEMA IF NOT EXISTS sc AUTHORIZATION postgres;
COMMENT ON SCHEMA sc IS 'Пользовательская схема БД «Сервисный центр»';

DROP VIEW IF EXISTS sc.v_completed_orders CASCADE;
DROP VIEW IF EXISTS sc.v_active_orders CASCADE;
DROP VIEW IF EXISTS sc.v_order_total CASCADE;
DROP TABLE IF EXISTS sc.order_items CASCADE;
DROP TABLE IF EXISTS sc.orders CASCADE;
DROP TABLE IF EXISTS sc.services CASCADE;
DROP TABLE IF EXISTS sc.service_categories CASCADE;
DROP TABLE IF EXISTS sc.order_statuses CASCADE;
DROP TABLE IF EXISTS sc.employees CASCADE;
DROP TABLE IF EXISTS sc.devices CASCADE;
DROP TABLE IF EXISTS sc.clients CASCADE;

CREATE TABLE sc.clients (
    client_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    last_name VARCHAR(50) NOT NULL,
    first_name VARCHAR(50) NOT NULL,
    middle_name VARCHAR(50),
    phone VARCHAR(20) NOT NULL,
    email VARCHAR(100),
    address TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT now(),
    CONSTRAINT uq_clients_phone UNIQUE (phone),
    CONSTRAINT uq_clients_email UNIQUE (email),
    CONSTRAINT chk_clients_email CHECK (
        email IS NULL OR email ~* '^[^@]+@[^@]+\.[^@]+$'
    )
);
COMMENT ON TABLE sc.clients IS 'Клиенты сервисного центра';
COMMENT ON COLUMN sc.clients.client_id IS 'Суррогатный ПК (IDENTITY)';
COMMENT ON COLUMN sc.clients.phone IS 'Контактный телефон, уникальный';
COMMENT ON COLUMN sc.clients.email IS 'Электронная почта, уникальная, может быть NULL';
COMMENT ON COLUMN sc.clients.created_at IS 'Дата-время регистрации клиента';

CREATE TABLE sc.devices (
    device_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    client_id BIGINT NOT NULL,
    category VARCHAR(50) NOT NULL,
    brand VARCHAR(50) NOT NULL,
    model VARCHAR(100) NOT NULL,
    serial_number VARCHAR(100),
    imei VARCHAR(20),
    defect_description TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT now(),
    CONSTRAINT fk_devices_client FOREIGN KEY (client_id)
    REFERENCES sc.clients(client_id) ON DELETE CASCADE,
    CONSTRAINT uq_devices_serial UNIQUE (serial_number),
    CONSTRAINT chk_devices_category CHECK (category IN (
            'ноутбук','смартфон','планшет','моноблок','монитор',
            'принтер','МФУ','телевизор','игровая консоль','другое'))
);
COMMENT ON TABLE sc.devices IS 'Устройства клиентов (у клиента может быть несколько)';
COMMENT ON COLUMN sc.devices.client_id IS 'Владелец устройства (FK → clients)';
COMMENT ON COLUMN sc.devices.serial_number IS 'Серийный номер, уникальный (NULL допустим)';
COMMENT ON COLUMN sc.devices.imei IS 'IMEI для мобильных устройств (NULL для прочих)';
COMMENT ON COLUMN sc.devices.defect_description IS 'Заявленная клиентом неисправность';

CREATE TABLE sc.employees (
    employee_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    last_name VARCHAR(50) NOT NULL,
    first_name VARCHAR(50) NOT NULL,
    middle_name VARCHAR(50),
    position VARCHAR(50) NOT NULL,
    phone VARCHAR(20) NOT NULL,
    hire_date DATE NOT NULL,
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    CONSTRAINT uq_employees_phone UNIQUE (phone),
    CONSTRAINT chk_employees_position CHECK (position IN (
            'мастер','приёмщик','администратор','старший мастер','инженер')),
    CONSTRAINT chk_employees_hire CHECK (hire_date <= CURRENT_DATE)
);
COMMENT ON TABLE sc.employees IS 'Сотрудники сервисного центра';
COMMENT ON COLUMN sc.employees.position IS 'Должность';
COMMENT ON COLUMN sc.employees.hire_date IS 'Дата приёма на работу (не позже сегодняшней)';
COMMENT ON COLUMN sc.employees.is_active IS 'TRUE — сотрудник работает сейчас';

CREATE TABLE sc.service_categories (
    category_id SMALLINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    name VARCHAR(50) NOT NULL,
    description TEXT,
    CONSTRAINT uq_service_categories_name UNIQUE (name)
);
COMMENT ON TABLE sc.service_categories IS 'Справочник категорий услуг';

CREATE TABLE sc.services (
    service_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    category_id SMALLINT NOT NULL,
    name VARCHAR(150) NOT NULL,
    description TEXT,
    current_price NUMERIC(12,2) NOT NULL,
    estimated_hours NUMERIC(5,1),
    is_active BOOLEAN NOT NULL DEFAULT TRUE,
    created_at TIMESTAMP NOT NULL DEFAULT now(),
    CONSTRAINT fk_services_category FOREIGN KEY (category_id)
    REFERENCES sc.service_categories(category_id) ON DELETE RESTRICT,
    CONSTRAINT uq_services_name UNIQUE (name),
    CONSTRAINT chk_services_price CHECK (current_price >= 0),
    CONSTRAINT chk_services_hours CHECK (estimated_hours IS NULL OR estimated_hours > 0)
);
COMMENT ON TABLE sc.services IS 'Каталог услуг';
COMMENT ON COLUMN sc.services.current_price IS 'ТЕКУЩАЯ стоимость (меняется во времени). В заказе фиксируется копия в order_items.unit_price';
COMMENT ON COLUMN sc.services.estimated_hours IS 'Нормативная трудоёмкость, часов';

CREATE TABLE sc.order_statuses (
    status_id SMALLINT PRIMARY KEY,
    name VARCHAR(30) NOT NULL,
    is_final BOOLEAN NOT NULL,
    is_active_state BOOLEAN NOT NULL,
    CONSTRAINT uq_order_statuses_name UNIQUE (name)
);
COMMENT ON TABLE sc.order_statuses IS 'Справочник статусов заказа (коды фиксированы: 1=принят, 2=выполняется, 3=завершён, 4=отменён)';
COMMENT ON COLUMN sc.order_statuses.is_final IS 'TRUE — конечный статус (завершён/отменён)';
COMMENT ON COLUMN sc.order_statuses.is_active_state IS 'TRUE — заказ в работе (принят/выполняется)';

CREATE TABLE sc.orders (
    order_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_number VARCHAR(30) NOT NULL,
    device_id BIGINT NOT NULL,
    status_id SMALLINT NOT NULL DEFAULT 1,
    received_date TIMESTAMP NOT NULL DEFAULT now(),
    planned_completion_date TIMESTAMP,
    actual_completion_date TIMESTAMP,
    employee_id BIGINT NOT NULL,
    description TEXT,
    created_at TIMESTAMP NOT NULL DEFAULT now(),
    CONSTRAINT fk_orders_device FOREIGN KEY (device_id)
    REFERENCES sc.devices(device_id) ON DELETE RESTRICT,
    CONSTRAINT fk_orders_status FOREIGN KEY (status_id)
    REFERENCES sc.order_statuses(status_id) ON DELETE RESTRICT,
    CONSTRAINT fk_orders_employee FOREIGN KEY (employee_id)
    REFERENCES sc.employees(employee_id) ON DELETE RESTRICT,
    CONSTRAINT uq_orders_number UNIQUE (order_number),

    CONSTRAINT chk_orders_planned CHECK (
        planned_completion_date IS NULL OR planned_completion_date >= received_date
    ),

    CONSTRAINT chk_orders_actual CHECK (
        actual_completion_date IS NULL OR actual_completion_date >= received_date
    ),

    CONSTRAINT chk_orders_completed_has_date CHECK (
        (status_id = 3 AND actual_completion_date IS NOT NULL)
        OR status_id <> 3
    ),

    CONSTRAINT chk_orders_date_only_completed CHECK (
        actual_completion_date IS NULL OR status_id = 3
    )
);
COMMENT ON TABLE sc.orders IS 'Заказы на ремонт. Каждый заказ относится к одному устройству';
COMMENT ON COLUMN sc.orders.order_number IS 'Человекочитаемый номер (напр. SC-2026-0001), уникальный';
COMMENT ON COLUMN sc.orders.device_id IS 'Ремонтируемое устройство (FK → devices), через него — владелец-клиент';
COMMENT ON COLUMN sc.orders.status_id IS 'Статус заказа (FK → order_statuses)';
COMMENT ON COLUMN sc.orders.received_date IS 'Дата и время приёма устройства';
COMMENT ON COLUMN sc.orders.planned_completion_date IS 'Плановая дата завершения (NULL — ещё неизвестна)';
COMMENT ON COLUMN sc.orders.actual_completion_date IS 'Фактическая дата завершения. Обязательна при статусе «завершён»';
COMMENT ON COLUMN sc.orders.employee_id IS 'Ответственный сотрудник (FK → employees)';
COMMENT ON COLUMN sc.orders.created_at IS 'Дата-время создания записи заказа';

CREATE TABLE sc.order_items (
    order_item_id BIGINT GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
    order_id BIGINT NOT NULL,
    service_id BIGINT NOT NULL,
    quantity SMALLINT NOT NULL,
    unit_price NUMERIC(12,2) NOT NULL,
    line_total NUMERIC(12,2) GENERATED ALWAYS AS (quantity * unit_price) STORED,
    created_at TIMESTAMP NOT NULL DEFAULT now(),
    CONSTRAINT fk_order_items_order FOREIGN KEY (order_id)
    REFERENCES sc.orders(order_id) ON DELETE CASCADE,
    CONSTRAINT fk_order_items_service FOREIGN KEY (service_id)
    REFERENCES sc.services(service_id) ON DELETE RESTRICT,
    CONSTRAINT uq_order_items UNIQUE (order_id, service_id),
    CONSTRAINT chk_order_items_qty CHECK (quantity > 0),
    CONSTRAINT chk_order_items_price CHECK (unit_price >= 0)
);
COMMENT ON TABLE sc.order_items IS 'Позиции заказа: перечень услуг с количеством и зафиксированной ценой';
COMMENT ON COLUMN sc.order_items.unit_price IS 'Стоимость услуги, зафиксированная на момент оформления (копия services.current_price)';
COMMENT ON COLUMN sc.order_items.line_total IS 'Сумма по позиции = quantity × unit_price (вычисляемое STORED-поле)';

CREATE INDEX idx_devices_client ON sc.devices(client_id);
CREATE INDEX idx_orders_device ON sc.orders(device_id);
CREATE INDEX idx_orders_status ON sc.orders(status_id);
CREATE INDEX idx_orders_employee ON sc.orders(employee_id);
CREATE INDEX idx_order_items_order ON sc.order_items(order_id);
CREATE INDEX idx_order_items_service ON sc.order_items(service_id);
CREATE INDEX idx_services_category ON sc.services(category_id);

CREATE OR REPLACE VIEW sc.v_order_total AS
SELECT
o.order_id,
o.order_number,
o.status_id,
os.name AS status_name,
o.received_date,
o.planned_completion_date,
o.actual_completion_date,
o.device_id,
d.brand || ' ' || d.model AS device_name,
d.client_id,
c.last_name || ' ' || c.first_name AS client_name,
o.employee_id,
e.last_name || ' ' || e.first_name AS employee_name,
COALESCE(SUM(oi.line_total), 0) AS total_amount,
COUNT(oi.service_id) AS items_count
FROM sc.orders o
JOIN sc.order_statuses os ON os.status_id = o.status_id
JOIN sc.devices d ON d.device_id = o.device_id
JOIN sc.clients c ON c.client_id = d.client_id
JOIN sc.employees e ON e.employee_id= o.employee_id
LEFT JOIN sc.order_items oi ON oi.order_id = o.order_id
GROUP BY o.order_id, o.order_number, o.status_id, os.name,
o.received_date, o.planned_completion_date, o.actual_completion_date,
o.device_id, d.brand, d.model, d.client_id, c.last_name, c.first_name,
o.employee_id, e.last_name, e.first_name;
COMMENT ON VIEW sc.v_order_total IS 'Стоимость каждого заказа по позициям + сведения о клиенте, устройстве, статусе и мастере';

CREATE OR REPLACE VIEW sc.v_active_orders AS
SELECT * FROM sc.v_order_total
WHERE status_id IN (SELECT status_id FROM sc.order_statuses WHERE is_active_state = TRUE)
ORDER BY received_date;
COMMENT ON VIEW sc.v_active_orders IS 'Активные заказы (статусы «принят» и «выполняется»)';

CREATE OR REPLACE VIEW sc.v_completed_orders AS
SELECT * FROM sc.v_order_total
WHERE status_id = (SELECT status_id FROM sc.order_statuses WHERE name = 'завершён')
ORDER BY actual_completion_date DESC;
COMMENT ON VIEW sc.v_completed_orders IS 'Завершённые заказы с фактической датой завершения';

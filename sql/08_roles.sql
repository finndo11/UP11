REVOKE ALL ON SCHEMA sc FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA sc FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA sc FROM PUBLIC;

DROP ROLE IF EXISTS sc_operator;
DROP ROLE IF EXISTS sc_observer;

CREATE ROLE sc_operator LOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE;
CREATE ROLE sc_observer LOGIN NOINHERIT NOSUPERUSER NOCREATEDB NOCREATEROLE;

GRANT USAGE ON SCHEMA sc TO sc_operator, sc_observer;

GRANT CONNECT ON DATABASE service_center TO sc_operator, sc_observer;

GRANT SELECT ON ALL TABLES IN SCHEMA sc TO sc_observer;

ALTER DEFAULT PRIVILEGES IN SCHEMA sc GRANT SELECT ON TABLES TO sc_observer;

REVOKE INSERT, UPDATE, DELETE, TRUNCATE, REFERENCES, TRIGGER
ON ALL TABLES IN SCHEMA sc FROM sc_observer;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA sc FROM sc_observer;

GRANT SELECT ON ALL TABLES IN SCHEMA sc TO sc_operator;

GRANT INSERT, UPDATE ON sc.orders, sc.order_items TO sc_operator;

GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA sc TO sc_operator;

ALTER DEFAULT PRIVILEGES IN SCHEMA sc GRANT SELECT ON TABLES TO sc_operator;

REVOKE DELETE, TRUNCATE ON ALL TABLES IN SCHEMA sc FROM sc_operator;
REVOKE INSERT, UPDATE, DELETE, TRUNCATE
ON sc.clients, sc.devices, sc.employees, sc.services,
sc.service_categories, sc.order_statuses
FROM sc_operator;

\echo '=== Матрица прав на таблицы схемы sc ==='
SELECT
grantee,
table_name,
string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM information_schema.role_table_grants
WHERE table_schema = 'sc'
AND grantee IN ('sc_operator', 'sc_observer')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;

\echo '=== Атрибуты ролей ==='
SELECT rolname, rolcanlogin, rolsuper, rolcreatedb, rolcreaterole, rolinherit
FROM pg_roles
WHERE rolname IN ('sc_operator', 'sc_observer')
ORDER BY rolname;

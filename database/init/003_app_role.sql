\set ON_ERROR_STOP on
BEGIN;

\getenv app_password FAMILYGRID_APP_PASSWORD
\getenv database_name POSTGRES_DB

SELECT format(
    'CREATE ROLE familygrid_app LOGIN PASSWORD %L NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS',
    :'app_password'
)
WHERE NOT EXISTS (
    SELECT 1 FROM pg_roles WHERE rolname = 'familygrid_app'
)
\gexec

SELECT format(
    'ALTER ROLE familygrid_app WITH LOGIN PASSWORD %L NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS',
    :'app_password'
)
\gexec

GRANT CONNECT ON DATABASE :"database_name" TO familygrid_app;
GRANT USAGE ON SCHEMA public TO familygrid_app;
GRANT SELECT ON families, family_members, measurements, brands, sizes, purchases, notes
    TO familygrid_app;
GRANT SELECT (id, email, display_name, created_at, updated_at)
    ON users TO familygrid_app;

COMMIT;

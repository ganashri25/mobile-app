\set ON_ERROR_STOP on
\getenv database_name POSTGRES_DB
BEGIN;

ALTER TABLE family_members
    ADD COLUMN IF NOT EXISTS membership_role TEXT NOT NULL DEFAULT 'member';

DO $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM pg_constraint
        WHERE conname = 'family_members_membership_role_ck'
          AND conrelid = 'family_members'::regclass
    ) THEN
        ALTER TABLE family_members
            ADD CONSTRAINT family_members_membership_role_ck
            CHECK (membership_role IN ('owner', 'member'));
    END IF;
END;
$$;

CREATE INDEX IF NOT EXISTS family_members_user_id_idx
    ON family_members (user_id)
    WHERE user_id IS NOT NULL;

ALTER ROLE familygrid_app
    WITH LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS;

GRANT CONNECT ON DATABASE :"database_name" TO familygrid_app;
GRANT USAGE ON SCHEMA public TO familygrid_app;
GRANT SELECT, INSERT, UPDATE, DELETE
    ON families, family_members, measurements, brands, sizes, purchases, notes
    TO familygrid_app;
GRANT SELECT (id, email, display_name, password_hash, created_at, updated_at)
    ON users TO familygrid_app;
GRANT INSERT (email, display_name, password_hash) ON users TO familygrid_app;
GRANT UPDATE (display_name) ON users TO familygrid_app;
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO familygrid_app;

COMMIT;

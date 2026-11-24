-- =============================================================
-- dbscripts/shared/V7__db_roles_and_permissions.sql
--
-- PURPOSE : Database-level security — roles, privileges, and
--           least-privilege enforcement for the application.
--
-- ROLES CREATED:
--   app_user  — runtime role for the Spring Boot application
--   app_admin — elevated role for admin operations and audit
--   app_readonly — read-only role for reporting / BI tools
--
-- PRINCIPLE OF LEAST PRIVILEGE:
--   app_user can only do what the application needs.
--   It cannot DROP tables, TRUNCATE, or modify schema.
--   The audit log table is INSERT-only for app_user.
-- =============================================================


-- ── Create roles ──────────────────────────────────────────────────────────────
-- Note: passwords should be set via environment variable in production,
-- not hardcoded here. This script creates the role structure;
-- password assignment happens in the deployment pipeline.

DO $$
BEGIN
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_user') THEN
        CREATE ROLE app_user LOGIN PASSWORD 'CHANGE_IN_DEPLOYMENT';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_admin') THEN
        CREATE ROLE app_admin LOGIN PASSWORD 'CHANGE_IN_DEPLOYMENT';
    END IF;
    IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'app_readonly') THEN
        CREATE ROLE app_readonly LOGIN PASSWORD 'CHANGE_IN_DEPLOYMENT';
    END IF;
END $$;

-- app_admin bypasses RLS (Row Level Security)
ALTER ROLE app_admin BYPASSRLS;


-- ── Schema USAGE grants ───────────────────────────────────────────────────────
-- Without USAGE on the schema, roles cannot see any objects inside it.

GRANT USAGE ON SCHEMA usr TO app_user, app_admin, app_readonly;
GRANT USAGE ON SCHEMA txn TO app_user, app_admin, app_readonly;
GRANT USAGE ON SCHEMA bgt TO app_user, app_admin, app_readonly;
GRANT USAGE ON SCHEMA ntf TO app_user, app_admin, app_readonly;
GRANT USAGE ON SCHEMA rpt TO app_user, app_admin, app_readonly;


-- ── app_user privileges (Spring Boot application) ─────────────────────────────

-- usr schema
GRANT SELECT, INSERT, UPDATE ON usr.users         TO app_user;
GRANT SELECT, INSERT, UPDATE, DELETE ON usr.refresh_tokens TO app_user;
-- Note: no DELETE on usr.users — soft delete only (sets deleted_at).
-- Hard deletes are performed by app_admin via scheduled GDPR job.

-- txn schema
GRANT SELECT, INSERT, UPDATE ON txn.transactions  TO app_user;
GRANT SELECT ON txn.categories                    TO app_user;
-- No DELETE on transactions — soft delete only.
-- No INSERT/UPDATE on categories — they are managed by migrations.

-- bgt schema
GRANT SELECT, INSERT, UPDATE, DELETE ON bgt.budgets        TO app_user;
GRANT INSERT ON bgt.budget_audit_log                       TO app_user;
-- CRITICAL: no UPDATE or DELETE on budget_audit_log — it is append-only.
REVOKE UPDATE, DELETE ON bgt.budget_audit_log FROM app_user;

-- ntf schema
GRANT SELECT, INSERT, UPDATE ON ntf.notifications TO app_user;
-- UPDATE allowed: only for flipping is_read flag.

-- rpt schema
GRANT SELECT, INSERT, UPDATE ON rpt.monthly_report_cache TO app_user;
GRANT SELECT, INSERT, UPDATE ON rpt.spending_trends       TO app_user;


-- ── app_admin privileges ──────────────────────────────────────────────────────
-- Full access to all tables for admin operations and scheduled jobs.

GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA usr TO app_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA txn TO app_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA bgt TO app_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA ntf TO app_admin;
GRANT ALL PRIVILEGES ON ALL TABLES IN SCHEMA rpt TO app_admin;


-- ── app_readonly privileges ───────────────────────────────────────────────────
-- Read-only access for BI tools, Metabase, analytics dashboards.

GRANT SELECT ON ALL TABLES IN SCHEMA usr TO app_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA txn TO app_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA bgt TO app_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA ntf TO app_readonly;
GRANT SELECT ON ALL TABLES IN SCHEMA rpt TO app_readonly;


-- ── Sequence grants ───────────────────────────────────────────────────────────
-- Required for auto-generated IDs (even UUID-based tables use sequences internally)
GRANT USAGE ON ALL SEQUENCES IN SCHEMA usr TO app_user, app_admin;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA txn TO app_user, app_admin;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA bgt TO app_user, app_admin;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA ntf TO app_user, app_admin;
GRANT USAGE ON ALL SEQUENCES IN SCHEMA rpt TO app_user, app_admin;


-- ── Future-proof: apply same grants to new objects created later ──────────────
ALTER DEFAULT PRIVILEGES IN SCHEMA usr GRANT SELECT, INSERT, UPDATE ON TABLES TO app_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA txn GRANT SELECT, INSERT, UPDATE ON TABLES TO app_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA bgt GRANT SELECT, INSERT, UPDATE ON TABLES TO app_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA ntf GRANT SELECT, INSERT, UPDATE ON TABLES TO app_user;
ALTER DEFAULT PRIVILEGES IN SCHEMA rpt GRANT SELECT, INSERT, UPDATE ON TABLES TO app_user;

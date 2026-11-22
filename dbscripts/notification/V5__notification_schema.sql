-- =============================================================
-- dbscripts/notification/V5__notification_schema.sql
--
-- MODULE  : Notification
-- SCHEMA  : ntf
--
-- TABLES  : ntf.notifications
--
-- DESIGN DECISIONS:
--   - Write-heavy on INSERT (every budget event creates a notification),
--     read-heavy on "unread notifications for user" — indexes reflect this.
--   - metadata JSONB column: flexible payload for different notification types.
--     e.g. BUDGET_ALERT carries { budgetId, category, usagePct, limitAmount }
--          EXCEEDED carries    { budgetId, category, spentAmount }
--     This avoids a rigid schema that needs migration for every new alert type.
--   - No FK to usr.users — cross-module boundary.
--   - No UPDATE allowed on core fields — notifications are immutable facts.
--     Only is_read can be updated (via PATCH /notifications/{id}/read).
--   - Partial index on (user_id, is_read) WHERE is_read = FALSE is the hot path:
--     the unread-count badge query runs on every page load.
--   - Retention policy: notifications older than 90 days are purged by a
--     scheduled job (defined in report/V6 scheduler section).
-- =============================================================

SET search_path TO ntf, public;


-- ── ntf.notifications ─────────────────────────────────────────────────────────

CREATE TABLE ntf.notifications (
    -- ── Identity ────────────────────────────────────────────
    id              UUID            NOT NULL DEFAULT gen_random_uuid(),

    -- ── Ownership ───────────────────────────────────────────
    user_id         UUID            NOT NULL,   -- no FK, cross-module boundary

    -- ── Classification ──────────────────────────────────────
    type            VARCHAR(50)     NOT NULL,   -- BUDGET_ALERT | EXCEEDED | SYSTEM

    -- ── Content ─────────────────────────────────────────────
    title           VARCHAR(255)    NOT NULL,
    message         TEXT            NOT NULL,

    -- Flexible structured payload — avoids rigid schema per notification type.
    -- GIN indexed for future filtering by payload fields.
    -- Example: '{"budgetId":"...", "category":"FOOD", "usagePct":85.0}'
    metadata        JSONB           NULL DEFAULT '{}',

    -- ── State ───────────────────────────────────────────────
    is_read         BOOLEAN         NOT NULL DEFAULT FALSE,
    read_at         TIMESTAMPTZ     NULL,

    -- ── Delivery tracking (for email simulation / future channels) ──
    email_sent      BOOLEAN         NOT NULL DEFAULT FALSE,
    email_sent_at   TIMESTAMPTZ     NULL,

    -- ── Audit ───────────────────────────────────────────────
    created_at      TIMESTAMPTZ     NOT NULL DEFAULT NOW(),

    -- ── Constraints ─────────────────────────────────────────
    CONSTRAINT pk_notifications PRIMARY KEY (id),

    CONSTRAINT chk_notification_type
        CHECK (type IN ('BUDGET_ALERT', 'EXCEEDED', 'SYSTEM')),

    -- read_at must be set when is_read = true and vice versa
    CONSTRAINT chk_notification_read_consistency
        CHECK (
            (is_read = FALSE AND read_at IS NULL) OR
            (is_read = TRUE  AND read_at IS NOT NULL)
        )
);

-- ── Indexes ───────────────────────────────────────────────────────────────────

-- 1. Unread count badge — runs on every page load, must be extremely fast
--    Partial index: only unread rows — keeps the index tiny
CREATE INDEX idx_ntf_user_unread
    ON ntf.notifications (user_id)
    WHERE is_read = FALSE;

-- 2. Notification list, ordered newest-first (paginated)
CREATE INDEX idx_ntf_user_created
    ON ntf.notifications (user_id, created_at DESC);

-- 3. JSONB metadata search — for admin queries or future filtering
--    e.g. "show all alerts for category=FOOD"
CREATE INDEX idx_ntf_metadata_gin
    ON ntf.notifications USING GIN (metadata);

-- 4. Retention cleanup job — find old notifications to purge
CREATE INDEX idx_ntf_created_at_retention
    ON ntf.notifications (created_at)
    WHERE is_read = TRUE;   -- only purge read notifications

-- ── Trigger: stamp read_at when is_read flips to true ────────────────────────
CREATE OR REPLACE FUNCTION ntf.stamp_read_at()
RETURNS TRIGGER
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.is_read = TRUE AND OLD.is_read = FALSE THEN
        NEW.read_at = NOW();
    END IF;
    IF NEW.is_read = FALSE THEN
        NEW.read_at = NULL;
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_notifications_read_at
    BEFORE UPDATE OF is_read ON ntf.notifications
    FOR EACH ROW EXECUTE FUNCTION ntf.stamp_read_at();

-- ── Row-Level Security ────────────────────────────────────────────────────────
ALTER TABLE ntf.notifications ENABLE ROW LEVEL SECURITY;

CREATE POLICY ntf_user_isolation ON ntf.notifications
    USING (user_id = current_setting('app.current_user_id', TRUE)::UUID
           OR current_user = 'app_admin');

-- ── Comments ──────────────────────────────────────────────────────────────────
COMMENT ON TABLE  ntf.notifications           IS 'User notification inbox. Write-heavy on INSERT, read-heavy for unread count.';
COMMENT ON COLUMN ntf.notifications.metadata   IS 'JSONB payload — flexible per notification type. GIN indexed for future filtering.';
COMMENT ON COLUMN ntf.notifications.is_read    IS 'Only mutable field post-insert. read_at is auto-stamped by trigger.';
COMMENT ON COLUMN ntf.notifications.type       IS 'BUDGET_ALERT=approaching threshold, EXCEEDED=over limit, SYSTEM=platform messages.';

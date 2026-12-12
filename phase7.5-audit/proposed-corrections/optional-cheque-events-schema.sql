-- ============================================================================
-- LedgerDesk — Optional Migration Extension: Cheque Lifecycle Events
-- Apply ONLY when cheque bounce/clearing lifecycle is approved in v1 client scope.
-- Fixes: AUD-SCOPE-01 (prevents shipping unapproved optional tables in core DDL)
-- ============================================================================

PRAGMA foreign_keys = ON;

CREATE TABLE payment_events (
    payment_event_id        INTEGER PRIMARY KEY AUTOINCREMENT,
    payment_id              INTEGER NOT NULL REFERENCES payments(payment_id),
    event_type              TEXT    NOT NULL CHECK (event_type IN ('Issued', 'Deposited', 'Cleared', 'Bounced', 'Cancelled')),
    event_date              TEXT    NOT NULL CHECK (event_date GLOB '[0-9][0-9][0-9][0-9]-[0-1][0-9]-[0-3][0-9]'),
    reference_number        TEXT    NULL,
    remarks                 TEXT    NOT NULL DEFAULT '',
    created_at              TEXT    NOT NULL
);

CREATE INDEX idx_payment_events_payment ON payment_events(payment_id, event_date);

CREATE TRIGGER trg_payment_events_no_delete
BEFORE DELETE ON payment_events
FOR EACH ROW
BEGIN
    SELECT RAISE(ABORT, 'AUDIT_IMMUTABLE: payment_events rows are append-only and cannot be deleted.');
END;


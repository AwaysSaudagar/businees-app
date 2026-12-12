-- ============================================================================
-- LedgerDesk — Proposed Corrected Registry Schema (registry.db)
-- Fixes: AUD-DB-01 (standalone executable DDL), AUD-DB-09 (DB-level path guard)
-- ============================================================================

PRAGMA foreign_keys = ON;
PRAGMA journal_mode = WAL;
PRAGMA synchronous = FULL;
PRAGMA busy_timeout = 5000;
PRAGMA temp_store = MEMORY;

CREATE TABLE schema_migrations (
    version         INTEGER PRIMARY KEY,
    name            TEXT    NOT NULL,
    sha256_checksum TEXT    NOT NULL,
    app_version     TEXT    NOT NULL,
    applied_at      TEXT    NOT NULL
);

CREATE TABLE companies (
    company_id      TEXT    PRIMARY KEY CHECK (length(trim(company_id)) >= 8),
    company_name    TEXT    NOT NULL CHECK (length(trim(company_name)) >= 1),
    -- Relative path strictly inside Companies/ (defense-in-depth alongside canonical OS path validation)
    database_path   TEXT    NOT NULL UNIQUE
                    CHECK (
                        length(trim(database_path)) >= 5
                        AND database_path NOT LIKE '%..%'
                        AND database_path NOT LIKE '/%'
                        AND database_path NOT LIKE '\%'
                        AND database_path NOT LIKE '%:%'
                        AND database_path LIKE 'Companies/%/company.db'
                    ),
    created_at      TEXT    NOT NULL,
    updated_at      TEXT    NOT NULL,
    is_active       INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
    last_opened_at  TEXT    NULL
);

CREATE TABLE workspace_operations_log (
    operation_id    INTEGER PRIMARY KEY AUTOINCREMENT,
    company_id      TEXT    NULL REFERENCES companies(company_id),
    operation_type  TEXT    NOT NULL CHECK (operation_type IN ('Backup', 'RestoreStart', 'RestoreCommit', 'RestoreRollback')),
    status          TEXT    NOT NULL CHECK (status IN ('Pending', 'Completed', 'RolledBack', 'Failed')),
    archive_sha256  TEXT    NULL,
    details_json    TEXT    NOT NULL DEFAULT '{}',
    occurred_at     TEXT    NOT NULL
);


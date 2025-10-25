-- Pulse Log encrypted SQLite schema (SQLCipher compatible)
-- schema_version: 1

PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS sessions (
    id TEXT PRIMARY KEY,
    timestamp INTEGER NOT NULL,
    partner_label TEXT NOT NULL,
    partner_gender TEXT NOT NULL,
    relationship_type TEXT NOT NULL,
    protection TEXT NOT NULL,
    ejaculation INTEGER,
    orgasm INTEGER,
    pain INTEGER,
    mood_before INTEGER NOT NULL,
    mood_after INTEGER NOT NULL,
    satisfaction INTEGER NOT NULL,
    notes TEXT,
    location_type TEXT NOT NULL,
    created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
    updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
);

CREATE TRIGGER IF NOT EXISTS sessions_updated_at_trigger
AFTER UPDATE ON sessions
FOR EACH ROW
BEGIN
    UPDATE sessions SET updated_at = strftime('%s','now') WHERE id = old.id;
END;

CREATE TABLE IF NOT EXISTS partners (
    id TEXT PRIMARY KEY,
    label TEXT NOT NULL UNIQUE,
    display_name TEXT,
    color_hex TEXT,
    gender_override TEXT,
    relationship_type_override TEXT,
    notes TEXT,
    created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
    updated_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
);

CREATE TRIGGER IF NOT EXISTS partners_updated_at_trigger
AFTER UPDATE ON partners
FOR EACH ROW
BEGIN
    UPDATE partners SET updated_at = strftime('%s','now') WHERE id = old.id;
END;

CREATE TABLE IF NOT EXISTS session_partners (
    session_id TEXT NOT NULL,
    partner_id TEXT NOT NULL,
    PRIMARY KEY (session_id, partner_id),
    FOREIGN KEY (session_id) REFERENCES sessions(id) ON DELETE CASCADE,
    FOREIGN KEY (partner_id) REFERENCES partners(id) ON DELETE CASCADE
);

CREATE TABLE IF NOT EXISTS custom_enums (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    category TEXT NOT NULL,
    value TEXT NOT NULL,
    is_default INTEGER NOT NULL DEFAULT 0,
    UNIQUE (category, value)
);

CREATE TABLE IF NOT EXISTS weekly_reports (
    id TEXT PRIMARY KEY,
    week_start INTEGER NOT NULL,
    week_end INTEGER NOT NULL,
    summary_json TEXT NOT NULL,
    generated_at INTEGER NOT NULL
);

CREATE TABLE IF NOT EXISTS audit_log (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    event_type TEXT NOT NULL,
    details TEXT,
    created_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
);

CREATE INDEX IF NOT EXISTS idx_sessions_timestamp ON sessions(timestamp);
CREATE INDEX IF NOT EXISTS idx_sessions_partner_label ON sessions(partner_label);
CREATE INDEX IF NOT EXISTS idx_session_partners_partner ON session_partners(partner_id);
CREATE INDEX IF NOT EXISTS idx_custom_enums_category ON custom_enums(category);
CREATE INDEX IF NOT EXISTS idx_weekly_reports_range ON weekly_reports(week_start, week_end);


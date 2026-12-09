"""Ordered SQLite migrations. Called inside the store's startup transaction."""

import sqlite3

MIGRATIONS = (
    (
        """CREATE TABLE projects (
            project_id TEXT PRIMARY KEY, name TEXT NOT NULL, config TEXT NOT NULL,
            active_run TEXT NOT NULL REFERENCES runs, version INTEGER NOT NULL,
            speed INTEGER NOT NULL, playing INTEGER NOT NULL)""",
        """CREATE TABLE runs (
            run_id TEXT PRIMARY KEY, project_id TEXT NOT NULL REFERENCES projects
            DEFERRABLE INITIALLY DEFERRED,
            parent_run_id TEXT REFERENCES runs, snapshot_id TEXT REFERENCES snapshots,
            fork_tick INTEGER NOT NULL, label TEXT NOT NULL, head_tick INTEGER NOT NULL DEFAULT 0,
            head_frame INTEGER NOT NULL DEFAULT -1, head_sequence INTEGER NOT NULL DEFAULT 0,
            head_hash TEXT NOT NULL)""",
        """CREATE TABLE frames (
            run_id TEXT NOT NULL REFERENCES runs, frame_no INTEGER NOT NULL, tick INTEGER NOT NULL,
            document TEXT NOT NULL, state_hash TEXT NOT NULL, PRIMARY KEY(run_id,frame_no))""",
        "CREATE INDEX frames_by_tick ON frames(run_id,tick,frame_no)",
        """CREATE TABLE events (
            run_id TEXT NOT NULL, sequence INTEGER NOT NULL, event_id TEXT NOT NULL UNIQUE,
            tick INTEGER NOT NULL, frame_no INTEGER NOT NULL,
            agent_id TEXT, event_type TEXT NOT NULL,
            payload TEXT NOT NULL, previous_hash TEXT NOT NULL, state_hash TEXT NOT NULL,
            event_hash TEXT NOT NULL, PRIMARY KEY(run_id,sequence),
            FOREIGN KEY(run_id,frame_no) REFERENCES frames)""",
        """CREATE TABLE snapshots (
            snapshot_id TEXT PRIMARY KEY, run_id TEXT NOT NULL, frame_no INTEGER NOT NULL,
            tick INTEGER NOT NULL, schema_version INTEGER NOT NULL, scenario_version TEXT NOT NULL,
            state_hash TEXT NOT NULL, created_at TEXT NOT NULL, metadata_hash TEXT NOT NULL,
            FOREIGN KEY(run_id,frame_no) REFERENCES frames)""",
        """CREATE TABLE commands (
            request_id TEXT PRIMARY KEY, request TEXT NOT NULL, receipt TEXT NOT NULL)""",
        """CREATE TABLE interventions (
            run_id TEXT NOT NULL REFERENCES runs, kind TEXT NOT NULL,
            request_id TEXT NOT NULL REFERENCES commands DEFERRABLE INITIALLY DEFERRED,
            PRIMARY KEY(run_id,kind))""",
        *(
            f"""CREATE TRIGGER immutable_{table}_{op.lower()} BEFORE {op} ON {table}
                BEGIN SELECT RAISE(ABORT,'immutable record'); END"""
            for table in ("frames", "events", "snapshots", "commands", "interventions")
            for op in ("UPDATE", "DELETE")
        ),
    ),
    (
        "CREATE TABLE studio (slot INTEGER PRIMARY KEY CHECK(slot=1), project_id TEXT NOT NULL)",
        "INSERT INTO studio SELECT 1,project_id FROM projects ORDER BY rowid LIMIT 1",
        "ALTER TABLE projects ADD COLUMN last_saved TEXT",
        """CREATE TRIGGER project_saved AFTER UPDATE OF version ON projects BEGIN
           UPDATE projects SET last_saved=strftime('%Y-%m-%dT%H:%M:%fZ','now')
           WHERE project_id=NEW.project_id; END""",
    ),
)


def migrate(db: sqlite3.Connection) -> None:
    version = db.execute("PRAGMA user_version").fetchone()[0]
    if version > len(MIGRATIONS):
        raise ValueError(f"Versi database {version} lebih baru dari aplikasi.")
    for index in range(version, len(MIGRATIONS)):
        for statement in MIGRATIONS[index]:
            db.execute(statement)
        db.execute(f"PRAGMA user_version={index + 1}")

import sqlite3
from dataclasses import replace
from uuid import uuid4

import pytest

from skenaloka_sim.application.session import Command, Session, SessionError
from skenaloka_sim.infrastructure.sqlite_store import MissingRecord


def send(session, kind, **fields):
    view = session.view()
    cmd = Command(uuid4().hex, view.world.run_id, view.version, kind, **fields)
    return session.execute(cmd)


def test_project_isolation_restart_and_retry(tmp_path):
    db = tmp_path / "studio.sqlite3"
    s = Session(database=db)
    first = s.projects()["projects"][0]
    send(s, "step")
    checkpoint = send(s, "checkpoint").details["snapshot_id"]
    before = s.view()
    cmd = Command(
        "new",
        before.world.run_id,
        before.version,
        "create_project",
        name="Desa Uji",
        template="village_food",
    )
    made = s.execute(cmd)
    assert made == s.execute(cmd)
    with pytest.raises(SessionError):
        s.execute(replace(cmd, name="Berbeda"))
    listing = s.projects()
    assert len(listing["projects"]) == 2
    assert listing["active_project_id"] == made.details["project_id"]
    assert s.view().world.tick == 0 and s.catalog()["snapshots"] == []
    with pytest.raises(MissingRecord):
        s.snapshot(checkpoint)
    send(s, "open_project", project_id=first["project_id"])
    assert s.view().world == before.world
    rows = {r["project_id"]: r for r in s.projects()["projects"]}
    assert rows[first["project_id"]]["tick"] == 1
    assert rows[made.details["project_id"]]["agent_count"] == 6
    assert rows[made.details["project_id"]]["last_saved"]
    s.close()
    s = Session(database=db)
    assert s.view().world == before.world and s.execute(cmd) == made
    s.close()


def test_upgrade_existing_phase_four_archive(tmp_path):
    path = tmp_path / "old.sqlite3"
    s = Session(database=path)
    send(s, "step")
    world = s.view().world
    metadata = s.snapshot(send(s, "checkpoint").details["snapshot_id"])
    pid = s.store.project_id
    s.close()
    with sqlite3.connect(path) as db:
        db.execute("DROP TRIGGER project_saved")
        db.execute("DROP TABLE studio")
        db.execute("ALTER TABLE projects DROP COLUMN last_saved")
        db.execute("PRAGMA user_version=1")
    s = Session(database=path)
    assert s.store.project_id == pid and s.view().world == world
    assert s.snapshot(metadata["snapshot_id"]) == metadata
    assert s.projects()["projects"][0]["last_saved"] is None
    with pytest.raises(MissingRecord):
        send(s, "open_project", project_id="unknown")
    assert s.store.project_id == pid
    send(s, "step")
    assert s.projects()["projects"][0]["last_saved"]
    s.close()

import sqlite3
from dataclasses import replace

import pytest

from skenaloka_sim.application.session import Command, Session
from skenaloka_sim.infrastructure.sqlite_store import RecordError


@pytest.mark.parametrize(
    ("target", "sql"),
    [
        ("events_update", "UPDATE events SET payload='{}' WHERE sequence=2"),
        ("events_update", "UPDATE events SET previous_hash='bad' WHERE sequence=2"),
        ("events_delete", "DELETE FROM events WHERE sequence=7"),
        ("frames_update", "UPDATE frames SET document='{' WHERE frame_no=0"),
        ("snapshots_update", "UPDATE snapshots SET tick=tick+1"),
    ],
)
def test_immutable_and_corruption_detected_offline(tmp_path, target, sql):
    path = tmp_path / "audit.db"
    s = Session(database=path)
    rid = s.view().world.run_id
    s.execute(Command("step", rid, 0, "step"))
    snap = s.execute(Command("save", rid, 1, "checkpoint")).details["snapshot_id"]
    # The normal write path cannot edit or delete archive records.
    with pytest.raises(sqlite3.IntegrityError, match="immutable"):
        s.store.db.execute(sql)
    s.close()
    with sqlite3.connect(path) as db:
        db.execute(f"DROP TRIGGER immutable_{target}")
        db.execute(sql)
    if target.startswith("snapshots"):
        s = Session(database=path)
        with pytest.raises(RecordError):
            s.snapshot(snap)
        s.close()
    else:
        with pytest.raises(RecordError):
            Session(database=path)


def test_active_journey_and_stateful_resume_after_restore(tmp_path):
    s = Session(database=tmp_path / "travel.db")
    start = s.view()
    rid = start.world.run_id
    for i in range(14):
        s.execute(Command(f"s{i}", rid, i, "step"))
    moving = s.view().world.agent("warga-04")
    assert moving.current_action == "move" and moving.location_id != moving.destination_id
    sid = s.execute(Command("save", rid, 14, "checkpoint")).details["snapshot_id"]
    for i in range(4):
        s.execute(Command(f"parent-{i}", rid, 15 + i, "step"))
    original = s.view().world
    child = s.execute(Command("restore", rid, 19, "restore", snapshot_id=sid)).run_id
    assert s.view().world.agent("warga-04") == moving
    for i in range(4):
        s.execute(Command(f"child-{i}", child, 20 + i, "step"))
    assert replace(s.view().world, run_id=rid) == original
    s.close()


def test_forward_schema_refused_and_single_clock_per_file(tmp_path):
    path = tmp_path / "schema.db"
    s = Session(database=path)
    with pytest.raises(sqlite3.OperationalError, match="locked"):
        Session(database=path)
    view = s.view()
    s.execute(Command("play", view.world.run_id, 0, "play"))
    s.close()
    s = Session(database=path)
    assert not s.view().playing and s.view().version == 2
    assert s.store.db.execute("PRAGMA user_version").fetchone()[0] == 2
    s.close()
    with sqlite3.connect(path) as db:
        db.execute("PRAGMA user_version=3")
    with pytest.raises(ValueError, match="lebih baru"):
        Session(database=path)
    with sqlite3.connect(path) as db:
        assert db.execute("PRAGMA user_version").fetchone()[0] == 3

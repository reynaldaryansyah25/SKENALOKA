import json
import sqlite3
from dataclasses import replace
from pathlib import Path
from uuid import uuid4

import pytest

from skenaloka_sim.application.session import Command, Session, SessionError


def send(s, kind, **params):
    view = s.view()
    return s.execute(Command(uuid4().hex, view.world.run_id, view.version, kind, **params))


def logical(world):
    return replace(world, run_id="comparison")


def test_restart_retry_rollback_and_replay(tmp_path, monkeypatch):
    path = tmp_path / "village.db"
    s = Session(database=path)
    base = s.view()
    cmd = Command("step-one", base.world.run_id, 0, "step")
    s.store.db.execute("""CREATE TRIGGER fail_head BEFORE UPDATE OF head_frame ON runs
        BEGIN SELECT RAISE(ABORT, 'test rollback'); END""")
    with pytest.raises(sqlite3.DatabaseError):
        s.execute(cmd)
    assert s.view() == base
    assert not s.store.db.execute("SELECT 1 FROM commands").fetchone()
    assert s.store.db.execute("SELECT COUNT(*) FROM frames").fetchone()[0] == 1
    assert s.store.db.execute("SELECT COUNT(*) FROM events").fetchone()[0] == 1
    s.store.db.execute("DROP TRIGGER fail_head")
    receipt = s.execute(cmd)
    at_one = s.view()
    snap = send(s, "checkpoint").details["snapshot_id"]
    meta = s.snapshot(snap)
    send(s, "step")
    head = s.view()
    s.close()
    s = Session(database=path, seed=5)
    assert head == s.view()
    assert s.execute(cmd) == receipt
    with pytest.raises(SessionError, match="idempotency_conflict"):
        s.execute(replace(cmd, command="play"))
    with pytest.raises(SessionError, match="version_conflict"):
        s.execute(replace(cmd, request_id="stale"))
    monkeypatch.setattr("skenaloka_sim.application.session.step", lambda *_: pytest.fail("policy"))
    assert s.history(cmd.run_id, 1).world == at_one.world
    assert s.snapshot(snap) == meta
    assert s.view() == head
    send(s, "restore", snapshot_id=snap)
    assert logical(s.view().world) == logical(at_one.world)
    assert s.history(cmd.run_id).world == head.world
    s.close()


def test_experiment_and_control_twins(tmp_path):
    fixture = json.loads(
        (Path(__file__).resolve().parents[2] / "scenarios/village_food/experiment.json").read_text()
    )
    s = Session(seed=fixture["seed"], database=tmp_path / "experiment.db")
    for _ in range(fixture["checkpoint_tick"]):
        send(s, "step")
    origin = s.view().world
    snap = send(s, "checkpoint").details["snapshot_id"]
    for intervene in (False, True):
        branches = send(s, "fork_ab", snapshot_id=snap).details
        ends = {}
        for label in ("A", "B"):
            rid = branches[label]
            send(s, "switch_run", target_run_id=rid)
            assert logical(s.view().world) == logical(origin)
            if label == "B" and intervene:
                view = s.view()
                cmd = Command("food", rid, view.version, "add_food_12")
                assert s.execute(cmd) == s.execute(cmd)
                with pytest.raises(SessionError, match="already_applied"):
                    send(s, "add_food_12")
                assert s.view().world.facility_at("gudang").food_stock == (
                    origin.facility_at("gudang").food_stock + fixture["food_delta"]
                )
            for _ in range(fixture["horizon_ticks"]):
                send(s, "step")
            ends[label] = s.view().world
            assert ends[label].tick == fixture["end_tick"]
        assert (
            logical(ends["A"]) == logical(ends["B"])
            if not intervene
            else (logical(ends["A"]) != logical(ends["B"]))
        )
        assert s.history(branches["A"]).world == ends["A"]
        assert s.history(origin.run_id).world == origin
        events = s.audit(branches["B"], 0)["events"]
        assert [e["sequence"] for e in events] == list(range(1, len(events) + 1))
        assert sum(e["event_type"] == "add_food_12" for e in events) == int(intervene)
        print(
            "Eksperimen",
            intervene,
            "tick",
            ends["A"].tick,
            "stok gudang A/B",
            [w.facility_at("gudang").food_stock for w in ends.values()],
        )
    s.close()

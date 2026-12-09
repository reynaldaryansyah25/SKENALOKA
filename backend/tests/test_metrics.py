from dataclasses import replace
from uuid import uuid4

import pytest

from skenaloka_sim import step
from skenaloka_sim.application import metrics
from skenaloka_sim.application.session import Command, Session


def send(s, kind, **args):
    v = s.view()
    return s.execute(Command(uuid4().hex, v.world.run_id, v.version, kind, **args)).details


def test_empty_and_rejected():
    assert metrics.counters([]) == {"accepted": 0, "rejected": 0, "consumed": 0, "purchases": 0}
    assert metrics.counters([{"agent_id": "a", "event_type": "rejected"}])["rejected"] == 1


def test_ab_against_independent_domain(tmp_path):
    s = Session(database=tmp_path / "metrics.db")
    for _ in range(4):
        send(s, "step")
    original = s.view().world
    snap = send(s, "checkpoint")["snapshot_id"]
    pair = send(s, "fork_ab", snapshot_id=snap)
    references = {}
    for label, n in [("A", 12), ("B", 13)]:
        send(s, "switch_run", target_run_id=pair[label])
        world = original
        if label == "B":
            send(s, "add_food_12")
            world = replace(
                world,
                facilities=tuple(
                    replace(f, food_stock=f.food_stock + 12) if f.facility_id == "gudang" else f
                    for f in world.facilities
                ),
            )
        eats = buys = 0
        for i in range(n):
            send(s, "step")
            result = step(world)
            world = result.world
            eats += sum(
                e.result.accepted and e.result.proposal.kind == "eat" for e in result.events
            )
            buys += sum(
                e.result.accepted and e.result.proposal.kind == "buy_food" for e in result.events
            )
            if i == 11:
                references[label] = (
                    world.facility_at("gudang").food_stock,
                    eats,
                    buys,
                    sum(a.hunger >= 6 for a in world.agents),
                )
    before = s.view()
    changes = s.store.db.total_changes
    data = s.analytics("compare", pair["A"], other=pair["B"])
    assert data["end_tick"] == 16 and data["limited"] and data["snapshot_id"] == snap
    for label in ("A", "B"):
        actual = data[label]["metrics"]
        assert (
            tuple(actual[k] for k in ("warehouse", "consumed", "purchases", "hungry"))
            == references[label]
        )
    assert data["status"] == "common_horizon"
    assert data["absolute_delta"]["warehouse"] == 12
    assert data["B"]["interventions"][0]["delta"] == 12 and not data["A"]["interventions"]
    with pytest.raises(ValueError):
        s.analytics("compare", original.run_id, other=pair["A"])
    report = s.analytics("overview", pair["A"])
    assert [p["tick"] for p in report["history"]] == list(range(4, 17))
    agent = s.analytics("timeline", pair["A"], agent="warga-04")
    assert agent["accepted"] + agent["rejected"] == 12
    assert all(e["agent_id"] == "warga-04" for e in agent["events"])
    event = s.analytics("event", pair["A"], sequence=agent["events"][0]["sequence"])
    assert event["event"]["payload"]["agent_after"]["hunger"] == agent["events"][0]["hunger_after"]
    assert s.store.db.total_changes == changes and s.view() == before
    s.close()


def test_pages_and_intervention_after_common_horizon(tmp_path):
    s = Session(database=tmp_path / "pages.db")
    origin = s.view().world.run_id
    for _ in range(8):
        send(s, "step")
    top = s.analytics("timeline", origin)
    older = s.analytics("timeline", origin, before=top["older_before"])
    seq = [e["sequence"] for e in top["events"] + older["events"]]
    assert seq == list(range(49, 0, -1)) and older["older_before"] is None
    snap = send(s, "checkpoint")["snapshot_id"]
    pair = send(s, "fork_ab", snapshot_id=snap)
    assert s.analytics("compare", pair["A"], other=pair["B"])["status"] == "at_checkpoint"
    send(s, "switch_run", target_run_id=pair["B"])
    send(s, "step")
    send(s, "add_food_12")
    result = s.analytics("compare", pair["A"], other=pair["B"])
    assert result["end_tick"] == 8 and not result["B"]["interventions"]
    assert all(v == 0 for v in result["absolute_delta"].values())
    s.close()

"""Read-only metrics. Flow counters start with the first decision made in this run."""

from skenaloka_sim.domain.village import GATHER_SITES, SHOP
from skenaloka_sim.infrastructure.sqlite_store import MissingRecord

HUNGRY_THRESHOLD = 6
FOOD_SITES = {*GATHER_SITES, SHOP}


def counters(events):
    result = {"accepted": 0, "rejected": 0, "consumed": 0, "purchases": 0}
    for event in events:
        if event["agent_id"] is None:
            continue
        kind = event["event_type"]
        result["rejected" if kind == "rejected" else "accepted"] += 1
        result["consumed"] += int(kind == "eat")
        result["purchases"] += int(kind == "buy_food")
    return result


def at_tick(world, events):
    stocks = {f["facility_id"]: f["food_stock"] for f in world["facilities"]}
    return {
        "agents": len(world["agents"]),
        "hungry": sum(a["hunger"] >= HUNGRY_THRESHOLD for a in world["agents"]),
        "warehouse": stocks["gudang"],
        "food": sum(stocks[site] for site in FOOD_SITES),
        **counters(events),
    }


def overview(store, rid, tick=None):
    store.verify(rid)
    run = store.run(rid)
    end = run["head_tick"] if tick is None else tick
    world = store.recorded_frame(rid, end)["world"]
    events = store.event_index(rid, end)
    project = store.project()
    return {
        "run": run,
        "project_name": project["name"],
        "scenario": world["village_name"],
        "active_run_id": project["active_run"],
        "tick": end,
        "elapsed_minutes": world["elapsed_minutes"],
        "metrics": at_tick(world, events),
        "agents": world["agents"],
        "history": store.stock_history(rid, end),
    }


def compare(store, left, right):
    a, b = store.run(left), store.run(right)
    if (
        (a["label"], b["label"]) != ("A", "B")
        or not a["snapshot_id"]
        or a["snapshot_id"] != b["snapshot_id"]
    ):
        raise ValueError("Pilih A dan B dari checkpoint yang sama.")
    end = min(a["head_tick"], b["head_tick"])
    out = {
        "snapshot_id": a["snapshot_id"],
        "parent_run_id": a["parent_run_id"],
        "start_tick": a["fork_tick"],
        "end_tick": end,
        "limited": a["head_tick"] != b["head_tick"],
    }
    if out["limited"]:
        out["status"] = "common_horizon"
    elif end == a["fork_tick"]:
        out["status"] = "at_checkpoint"
    else:
        out["status"] = "comparable"
    for label, run in (("A", a), ("B", b)):
        rid = run["run_id"]
        store.verify(rid)
        events = store.event_index(rid, end)
        out[label] = {
            "run_id": rid,
            "head_tick": run["head_tick"],
            "metrics": at_tick(store.recorded_frame(rid, end)["world"], events),
            "interventions": [
                {
                    **store.event_detail(rid, e["sequence"])["payload"],
                    "tick": e["tick"],
                    "event_id": e["event_id"],
                }
                for e in events
                if e["event_type"] == "add_food_12"
            ],
        }
    out["absolute_delta"] = {
        k: abs(v - out["A"]["metrics"][k]) for k, v in out["B"]["metrics"].items()
    }
    return out


def timeline(store, rid, agent=None, before=None, tick=None):
    store.verify(rid)
    run = store.run(rid)
    world = store.recorded_frame(rid, tick)["world"]
    actor = next((a for a in world["agents"] if a["agent_id"] == agent), None)
    if agent is not None and actor is None:
        raise MissingRecord("Warga tidak ditemukan pada run ini.")
    events = store.event_index(rid, world["tick"], agent)
    totals = counters(events)
    page = [e for e in reversed(events) if before is None or e["sequence"] < before][:41]
    return {
        "run_id": rid,
        "head_tick": run["head_tick"],
        "tick": world["tick"],
        "agent": actor,
        **totals,
        "events": page[:40],
        "older_before": page[39]["sequence"] if len(page) > 40 else None,
    }

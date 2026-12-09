"""Recorded point-in-time state and pure branch transformations."""

from dataclasses import replace

from skenaloka_sim.application.records import world_state_v1
from skenaloka_sim.domain.actions import ActionProposal, ActionResult
from skenaloka_sim.domain.rules import ENERGY_COST, HARVEST, PRICE, WAGE
from skenaloka_sim.domain.world import Agent, Facility, Memory, Sighting, WorldState

CONFIG = {
    "schema_version": 1,
    "scenario_version": "1",
    "rules_version": "village-rules-v1",
    "policy_id": "utility-v1",
    "minutes_per_tick": WorldState.MINUTES_PER_TICK,
    "rng": {"algorithm": "blake2s-seed-agent-goal-destination", "state": None},
    "rules": {"price": PRICE, "wage": WAGE, "harvest": HARVEST, "energy_cost": ENERGY_COST},
}


def load_world(raw: dict) -> WorldState:
    agents = []
    for data in raw["agents"]:
        fields = {k: v for k, v in data.items() if k not in {"position", "memory"}}
        mem = data["memory"]
        result = mem["last_result"]
        if result is not None:
            result = ActionResult(**{**result, "proposal": ActionProposal(**result["proposal"])})
        memory = Memory(tuple(Sighting(**s) for s in mem["sightings"]), result)
        agents.append(Agent(**fields, memory=memory))
    world = WorldState(
        raw["run_id"],
        raw["scenario_id"],
        raw["village_name"],
        raw["seed"],
        raw["tick"],
        tuple(agents),
        tuple(Facility(**f) for f in raw["facilities"]),
        raw["event_sequence"],
    )
    if world_state_v1(world) != raw:
        raise ValueError("State tersimpan tidak cocok dengan versi peta atau model waktu.")
    return world


def summary(record: dict) -> dict:
    result = record["result"]
    return {
        **{k: record[k] for k in ("event_id", "sequence", "tick", "agent_id")},
        "action": result["proposal"]["kind"],
        "accepted": result["accepted"],
        "reason": result["reason"],
        "location_id": record["agent_after"]["location_id"],
    }


def frame(world: WorldState, latest: list, recent: list) -> dict:
    return {"config": CONFIG, "world": world_state_v1(world), "latest": latest, "recent": recent}


def child_frame(source: dict, run_id: str) -> dict:
    latest = [
        {
            **r,
            "run_id": run_id,
            "event_id": f"{run_id}/{r['sequence']}",
            "source_event_id": r.get("source_event_id", r["event_id"]),
        }
        for r in source["latest"]
    ]
    return {
        **source,
        "world": {**source["world"], "run_id": run_id},
        "latest": latest,
        "recent": [summary(r) for r in latest],
    }


def add_warehouse_food(world: WorldState) -> WorldState:
    facilities = tuple(
        replace(f, food_stock=f.food_stock + 12) if f.facility_id == "gudang" else f
        for f in world.facilities
    )
    return replace(world, facilities=facilities)

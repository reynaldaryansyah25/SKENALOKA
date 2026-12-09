import json
from pathlib import Path

import pytest
from jsonschema import Draft202012Validator

from skenaloka_sim import create_initial_world, step
from skenaloka_sim.api.inspection import inspection_record
from skenaloka_sim.api.world_state import world_state_v1

SCHEMA = Path(__file__).resolve().parents[2] / "contracts/v1/world_state.schema.json"


@pytest.fixture(scope="module")
def validator():
    schema = json.loads(SCHEMA.read_text(encoding="utf-8"))
    Draft202012Validator.check_schema(schema)
    return Draft202012Validator(schema)


def test_serialized_initial_world_matches_v1(validator):
    world = create_initial_world(run_id="kontrak", seed=0)
    payload = json.loads(json.dumps(world_state_v1(world), allow_nan=False))
    validator.validate(payload)
    assert payload["schema_version"] == 1
    assert [a["agent_id"] for a in payload["agents"]] == [a.agent_id for a in world.agents]
    assert [f["food_stock"] for f in payload["facilities"]] == [
        f.food_stock for f in world.facilities
    ]


def test_schema_rejects_missing_fields_unknown_version_and_illegal_values(validator):
    payload = world_state_v1(create_initial_world(run_id="kontrak", seed=0))
    assert not validator.is_valid({k: v for k, v in payload.items() if k != "tick"})
    assert not validator.is_valid({**payload, "schema_version": 2})
    assert not validator.is_valid({**payload, "tick": -1})
    payload["agents"][0]["credits"] = -1
    assert not validator.is_valid(payload)
    payload["agents"][0]["credits"] = 0
    payload["facilities"][0]["food_stock"] = -1
    assert not validator.is_valid(payload)


def test_evolved_state_and_inspector_read_recorded_data(validator):
    tick = step(create_initial_world(run_id="trace", seed=42))
    payload = world_state_v1(tick.world)
    validator.validate(payload)
    assert payload["agents"][0]["position"] == {"x": -10, "y": 0, "z": 4.6}
    event = inspection_record(tick.events[0])
    assert json.loads(json.dumps(event, allow_nan=False)) == event
    assert event["agent_after"] == payload["agents"][0]
    assert event["memory_used"]["sightings"] == [
        {"location_id": "ladang", "tick": 0, "food_stock": 6}
    ]
    assert event["facility_before"]["food_stock"] == 6
    assert event["facility_after"]["food_stock"] == 5
    winner = event["decision"]["candidates"][event["decision"]["chosen_index"]]
    assert event["result"]["proposal"] == winner["proposal"]
    assert winner["score"] == sum(f["points"] for f in winner["factors"])
    payload["agents"][0]["energy"] = 13
    assert not validator.is_valid(payload)


def test_phase_zero_payload_remains_valid(validator):
    payload = {
        "schema_version": 1,
        "scenario_id": "village_food",
        "village_name": "Desa Lembah",
        "run_id": "old",
        "tick": 0,
        "seed": 0,
        "agents": [
            {
                "agent_id": "warga-01",
                "name": "Sari",
                "role": "petani",
                "location_id": "ladang",
                "hunger": 2,
                "food_inventory": 1,
                "credits": 3,
            }
        ],
        "facilities": [{"facility_id": "ladang", "food_stock": 6}],
    }
    validator.validate(payload)

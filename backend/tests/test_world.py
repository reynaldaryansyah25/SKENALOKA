import pytest

from skenaloka_sim import create_initial_world


def test_desa_lembah_starts_at_tick_zero_with_known_residents_and_facilities():
    world = create_initial_world(run_id="uji-1", seed=17)

    assert (world.scenario_id, world.village_name) == ("village_food", "Desa Lembah")
    assert (world.tick, world.run_id, world.seed) == (0, "uji-1", 17)
    assert [agent.agent_id for agent in world.agents] == [f"warga-{i:02}" for i in range(1, 7)]
    facilities = {facility.facility_id: facility for facility in world.facilities}
    assert len(world.facilities) == len(facilities) == 4
    assert {key: facility.food_stock for key, facility in facilities.items()} == {
        "ladang": 6,
        "gudang": 8,
        "kios": 4,
        "bengkel": 0,
    }
    assert all(agent.location_id in facilities for agent in world.agents)
    assert all(0 <= agent.hunger <= 12 for agent in world.agents)
    assert all(agent.food_inventory >= 0 and agent.credits >= 0 for agent in world.agents)


def test_same_configuration_recreates_world_and_run_id_is_independent_of_seed():
    initial = create_initial_world(run_id="asal", seed=42)
    assert initial == create_initial_world(run_id="asal", seed=42)
    other = create_initial_world(run_id="ulangan", seed=42)
    assert other.run_id != initial.run_id
    assert (other.agents, other.facilities) == (initial.agents, initial.facilities)


@pytest.mark.parametrize("seed", [-1, 2**32, True, 1.5])
def test_invalid_seed_is_rejected(seed):
    with pytest.raises(ValueError, match="seed"):
        create_initial_world(run_id="uji", seed=seed)


@pytest.mark.parametrize("run_id", ["", "  "])
def test_empty_run_id_is_rejected(run_id):
    with pytest.raises(ValueError, match="run_id"):
        create_initial_world(run_id=run_id, seed=0)

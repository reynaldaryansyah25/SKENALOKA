from collections import Counter
from dataclasses import replace

import pytest

from skenaloka_sim import create_initial_world, step
from skenaloka_sim.domain.actions import ActionProposal, Candidate, Decision, Factor
from skenaloka_sim.domain.perception import observe, update_memory
from skenaloka_sim.domain.policy import UtilityPolicy
from skenaloka_sim.domain.rules import PRICE, WAGE, resolve_action
from skenaloka_sim.domain.world import Memory, Sighting


@pytest.fixture
def world():
    return create_initial_world(run_id="uji-agen", seed=42)


def test_remote_stock_does_not_leak_into_observation_memory_or_scores(world):
    agent = world.agents[0]
    remote = replace(world.facilities[1], food_stock=999)
    altered = replace(world, facilities=(world.facilities[0], remote, *world.facilities[2:]))
    local = observe(world, agent)
    assert local == observe(altered, agent)
    memory = update_memory(agent.memory, local)
    assert [(s.location_id, s.food_stock, s.tick) for s in memory.sightings] == [("ladang", 6, 0)]
    policy = UtilityPolicy()
    assert policy.decide(local, memory, world.seed) == policy.decide(
        observe(altered, agent), memory, altered.seed
    )
    moved = replace(agent, location_id="gudang", memory=memory)
    later = observe(replace(altered, tick=7), moved)
    remembered = update_memory(memory, later)
    assert [(s.location_id, s.food_stock, s.tick) for s in remembered.sightings] == [
        ("gudang", 999, 7),
        ("ladang", 6, 0),
    ]
    assert agent.memory.sightings == ()


@pytest.mark.parametrize(
    ("changes", "expected"),
    [
        ({"hunger": 12, "food_inventory": 1}, "eat"),
        ({"hunger": 1, "energy": 0}, "wait"),
        ({"hunger": 10, "food_inventory": 0}, "collect_food"),
        ({"hunger": 10, "food_inventory": 0, "location_id": "kios"}, "buy_food"),
        ({"food_inventory": 2, "credits": 0, "hunger": 0}, "work"),
        ({"hunger": 10, "food_inventory": 0, "location_id": "simpang"}, "move"),
    ],
)
def test_utility_responds_to_personal_needs_and_local_opportunities(world, changes, expected):
    agent = replace(world.agents[0], **changes)
    observation = observe(world, agent)
    memory = update_memory(agent.memory, observation)
    decision = UtilityPolicy().decide(observation, memory, world.seed)
    assert decision.chosen.proposal.kind == expected
    assert decision.chosen.score == max(c.score for c in decision.candidates)
    assert all(c.score == sum(f.points for f in c.factors) for c in decision.candidates)


@pytest.mark.parametrize(
    ("location", "resources", "action", "reason"),
    [
        ("ladang", {}, ActionProposal("move", "kios"), "not_adjacent"),
        ("barat", {}, ActionProposal("collect_food", "ladang"), "not_at_target"),
        ("kios", {"credits": PRICE - 1}, ActionProposal("buy_food", "kios"), "insufficient_credit"),
        ("ladang", {"food_inventory": 0}, ActionProposal("eat"), "no_food"),
        ("ladang", {"energy": 0}, ActionProposal("work", "ladang"), "insufficient_energy"),
        ("ladang", {}, ActionProposal("wait", "gudang"), "unexpected_target"),
        ("ladang", {}, ActionProposal("invented_action"), "unknown_action"),
    ],
)
def test_rejected_proposal_is_atomic(world, location, resources, action, reason):
    actor = replace(world.agents[0], location_id=location, **resources)
    initial = replace(world, agents=(actor,))
    after, result = resolve_action(initial, actor.agent_id, action)
    assert after is initial
    assert not result.accepted and result.reason == reason


@pytest.mark.parametrize(
    ("site", "kind", "price"), [("ladang", "collect_food", 0), ("kios", "buy_food", PRICE)]
)
def test_two_agents_see_same_last_unit_only_one_gets_it(world, site, kind, price):
    agents = tuple(
        replace(a, location_id=site, hunger=12, food_inventory=0, energy=9)
        for a in world.agents[:2]
    )
    facilities = tuple(
        replace(f, food_stock=1) if f.facility_id == site else f for f in world.facilities
    )
    initial = replace(world, agents=agents[::-1], facilities=facilities)
    tick = step(initial)
    assert [e.agent_id for e in tick.events] == ["warga-01", "warga-02"]
    assert [e.observation.local_facility.food_stock for e in tick.events] == [1, 1]
    assert [e.decision.chosen.proposal.kind for e in tick.events] == [kind] * 2
    assert [e.result.reason for e in tick.events] == ["ok", "out_of_stock"]
    assert [a.food_inventory for a in tick.world.agents] == [1, 0]
    assert [a.credits for a in tick.world.agents] == [agents[0].credits - price, agents[1].credits]
    assert tick.world.facility_at(site).food_stock == 0
    assert tick.world.facility_at(site).credits == price
    assert tick.events[1].agent_after.memory.last_result == tick.events[1].result
    assert initial.facility_at(site).food_stock == 1


def test_remembered_stock_selects_a_neighbor_and_stale_stock_is_reconsidered(world):
    actor = replace(world.agents[0], location_id="simpang", hunger=12, food_inventory=0, credits=0)
    observation = observe(replace(world, tick=15), actor)
    memory = Memory((Sighting("ladang", 14, 0), Sighting("gudang", 14, 2)))
    policy = UtilityPolicy()
    chosen = policy.decide(observation, memory, world.seed).chosen
    assert chosen.destination == "gudang" and chosen.proposal == ActionProposal("move", "timur")
    assert update_memory(memory, observation) == memory
    later = replace(observation, tick=26)
    assert "ladang" in {
        c.destination
        for c in policy.decide(later, memory, world.seed).candidates
        if c.goal == "obtain_food"
    }


def test_equal_score_uses_reproducible_seeded_tie_break(world):
    actor = replace(world.agents[0], location_id="simpang", hunger=12, food_inventory=0, credits=0)
    observation = observe(world, actor)
    memory = Memory((Sighting("ladang", 0, 2), Sighting("gudang", 0, 2)))
    choices = set()
    for seed in range(16):
        policy = UtilityPolicy()
        decision = policy.decide(observation, memory, seed)
        first, second = decision.candidates[:2]
        assert first.score == second.score and first.tie_key < second.tie_key
        assert decision == policy.decide(
            observation, replace(memory, sightings=memory.sightings[::-1]), seed
        )
        choices.add(first.destination)
    assert choices == {"ladang", "gudang"}


def test_paid_purchase_balances_both_accounts_and_records_actual_outcome(world):
    buyer = replace(world.agents[2], hunger=11, food_inventory=0)
    initial = replace(world, agents=(buyer,))
    (event,) = step(initial).events
    assert event.result.accepted and event.result.proposal == ActionProposal("buy_food", "kios")
    assert event.agent_after.credits == buyer.credits - PRICE
    assert event.agent_after.food_inventory == 1
    assert event.facility_after.credits == event.facility_before.credits + PRICE
    assert event.facility_after.food_stock == event.facility_before.food_stock - 1
    assert event.agent_after.memory.last_result == event.result


def test_substituted_policy_cannot_commit_a_remote_transaction(world):
    class RemoteBuyer:
        def decide(self, observation, memory, seed):
            choice = Candidate(
                "obtain_food",
                "kios",
                ActionProposal("buy_food", "kios"),
                (Factor("external_priority", 1000),),
            )
            return Decision("test-policy", (choice,))

    actor = world.agents[0]
    initial = replace(world, agents=(actor,), tick=2)
    tick = step(initial, policy=RemoteBuyer())
    (event,) = tick.events
    assert event.decision.policy_id == "test-policy"
    assert not event.result.accepted and event.result.reason == "not_at_target"
    assert event.agent_after.current_action == "idle"
    assert event.agent_after.hunger == actor.hunger + 1  # Scheduled metabolism at tick 3.
    assert (
        event.agent_after.credits,
        event.agent_after.energy,
        event.agent_after.food_inventory,
    ) == (actor.credits, actor.energy, actor.food_inventory)
    assert tick.world.facility_at("kios") == initial.facility_at("kios")
    assert step(initial, policy=RemoteBuyer()) == tick


def test_reference_first_tick_seed_42(world):
    assert [e.result.proposal.kind for e in step(world).events] == [
        "collect_food",
        "wait",
        "work",
        "wait",
        "collect_food",
        "collect_food",
    ]


def test_200_ticks_stable_order_trace_and_resource_accounting(world):
    other = replace(world, agents=world.agents[::-1], facilities=world.facilities[::-1])
    decisions = Counter()
    kinds = set()
    event_ids = set()
    for t in range(1, 201):
        previous = world
        tick = step(previous)
        reference = step(other)
        assert tick == reference
        world, other = tick.world, reference.world
        assert world.tick == t and world.elapsed_minutes == t * world.MINUTES_PER_TICK
        stock = sum(f.food_stock for f in previous.facilities) + sum(
            a.food_inventory for a in previous.agents
        )
        credits = sum(a.credits for a in previous.agents) + sum(
            f.credits for f in previous.facilities
        )
        for event in tick.events:
            decisions[event.agent_id] += 1
            assert event.event_id not in event_ids
            event_ids.add(event.event_id)
            assert event.tick == t and event.run_id == world.run_id
            assert event.observation.tick == t - 1
            assert event.agent_after == world.agent(event.agent_id)
            proposal = event.decision.chosen.proposal
            if event.result.accepted:
                kinds.add(proposal.kind)
                if proposal.kind == "eat":
                    stock -= 1
                if proposal.kind == "work":
                    credits += WAGE
                    if proposal.target_id == "ladang":
                        stock += 2
        assert stock == sum(f.food_stock for f in world.facilities) + sum(
            a.food_inventory for a in world.agents
        )
        assert credits == sum(a.credits for a in world.agents) + sum(
            f.credits for f in world.facilities
        )
        assert all(0 <= a.hunger <= 12 and 0 <= a.energy <= 12 for a in world.agents)
        assert all(min(a.credits, a.food_inventory) >= 0 for a in world.agents)
        assert all(min(f.food_stock, f.credits) >= 0 for f in world.facilities)
    assert len(decisions) == 6 and set(decisions.values()) == {200}
    assert kinds == {"move", "eat", "collect_food", "work", "buy_food", "wait"}
    assert len(event_ids) == world.event_sequence == 1200

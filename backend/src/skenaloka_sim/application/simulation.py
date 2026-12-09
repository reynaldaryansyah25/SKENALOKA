from dataclasses import dataclass, replace

from skenaloka_sim.domain.actions import ActionResult, Decision
from skenaloka_sim.domain.perception import Observation, observe, update_memory
from skenaloka_sim.domain.policy import Policy, UtilityPolicy
from skenaloka_sim.domain.rules import resolve_action
from skenaloka_sim.domain.world import Agent, Facility, Memory, WorldState


@dataclass(frozen=True, slots=True)
class WorldEvent:
    event_id: str
    run_id: str
    sequence: int
    tick: int
    agent_id: str
    observation: Observation
    memory_used: Memory
    decision: Decision
    result: ActionResult
    agent_after: Agent
    facility_before: Facility | None
    facility_after: Facility | None


@dataclass(frozen=True, slots=True)
class TickResult:
    world: WorldState
    events: tuple[WorldEvent, ...]


def step(world: WorldState, policy: Policy | None = None) -> TickResult:
    """Pure advancement: all observations use the input tick and all commits use live balances."""
    if policy is None:
        policy = UtilityPolicy()
    ordered = sorted(world.agents, key=lambda a: a.agent_id)
    plans = []
    for actor in ordered:
        observation = observe(world, actor)
        memory = update_memory(actor.memory, observation)
        decision = policy.decide(observation, memory, world.seed)
        plans.append((observation, memory, decision))

    head = replace(
        world,
        tick=world.tick + 1,
        agents=tuple(ordered),
        facilities=tuple(sorted(world.facilities, key=lambda f: f.facility_id)),
    )
    events = []
    for observation, memory, decision in plans:
        actor = observation.actor
        chosen = decision.chosen
        before = head.facility_at(actor.location_id)
        head, result = resolve_action(head, actor.agent_id, chosen.proposal)
        updated = head.agent(actor.agent_id)
        updated = replace(
            updated,
            hunger=min(12, updated.hunger + int(head.tick % 3 == 0)),
            current_goal=chosen.goal,
            destination_id=chosen.destination,
            current_action=chosen.proposal.kind if result.accepted else "idle",
            memory=replace(memory, last_result=result),
        )
        sequence = head.event_sequence + 1
        head = replace(head.with_agent(updated), event_sequence=sequence)
        events.append(
            WorldEvent(
                event_id=f"{head.run_id}/{sequence}",
                run_id=head.run_id,
                sequence=sequence,
                tick=head.tick,
                agent_id=actor.agent_id,
                observation=observation,
                memory_used=memory,
                decision=decision,
                result=result,
                agent_after=updated,
                facility_before=before,
                facility_after=head.facility_at(actor.location_id),
            )
        )
    return TickResult(head, tuple(events))

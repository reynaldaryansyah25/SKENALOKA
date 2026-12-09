from dataclasses import asdict

from skenaloka_sim.application.simulation import WorldEvent
from skenaloka_sim.domain.world import Agent, Memory, WorldState


def memory_payload(memory: Memory) -> dict:
    return {
        "sightings": [asdict(sighting) for sighting in memory.sightings],
        "last_result": asdict(memory.last_result) if memory.last_result is not None else None,
    }


def agent_payload(agent: Agent) -> dict:
    x, y, z = agent.position
    return {
        "agent_id": agent.agent_id,
        "name": agent.name,
        "role": agent.role,
        "location_id": agent.location_id,
        "position": {"x": x, "y": y, "z": z},
        "hunger": agent.hunger,
        "energy": agent.energy,
        "food_inventory": agent.food_inventory,
        "credits": agent.credits,
        "current_goal": agent.current_goal,
        "destination_id": agent.destination_id,
        "current_action": agent.current_action,
        "memory": memory_payload(agent.memory),
    }


def world_state_v1(world: WorldState) -> dict:
    """Proyeksikan state domain ke payload JSON v1."""
    return {
        "schema_version": 1,
        "scenario_id": world.scenario_id,
        "village_name": world.village_name,
        "run_id": world.run_id,
        "seed": world.seed,
        "tick": world.tick,
        "elapsed_minutes": world.elapsed_minutes,
        "event_sequence": world.event_sequence,
        "agents": [agent_payload(agent) for agent in world.agents],
        "facilities": [asdict(facility) for facility in world.facilities],
    }


def inspection_record(event: WorldEvent) -> dict:
    """Read the recorded decision and its execution without calling the policy."""
    observation = event.observation
    return {
        "schema_version": 1,
        "event_id": event.event_id,
        "run_id": event.run_id,
        "sequence": event.sequence,
        "tick": event.tick,
        "agent_id": event.agent_id,
        "observation": {
            "tick": observation.tick,
            "actor": agent_payload(observation.actor),
            "local_facility": asdict(observation.local_facility)
            if observation.local_facility
            else None,
        },
        "memory_used": memory_payload(event.memory_used),
        "decision": {
            "policy_id": event.decision.policy_id,
            "chosen_index": 0,
            "candidates": [
                {
                    "goal": c.goal,
                    "destination": c.destination,
                    "proposal": asdict(c.proposal),
                    "score": c.score,
                    "factors": [asdict(f) for f in c.factors],
                    "tie_key": c.tie_key,
                }
                for c in event.decision.candidates
            ],
        },
        "result": asdict(event.result),
        "agent_after": agent_payload(event.agent_after),
        "facility_before": asdict(event.facility_before) if event.facility_before else None,
        "facility_after": asdict(event.facility_after) if event.facility_after else None,
    }

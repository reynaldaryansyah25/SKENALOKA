from dataclasses import dataclass, replace

from .world import Agent, Facility, Memory, Sighting, WorldState


@dataclass(frozen=True, slots=True)
class Observation:
    tick: int
    actor: Agent
    local_facility: Facility | None


def observe(world: WorldState, agent: Agent) -> Observation:
    return Observation(world.tick, agent, world.facility_at(agent.location_id))


def update_memory(memory: Memory, observation: Observation) -> Memory:
    facility = observation.local_facility
    if facility is None:
        return memory
    sightings = {s.location_id: s for s in memory.sightings}
    sightings[facility.facility_id] = Sighting(
        facility.facility_id, observation.tick, facility.food_stock
    )
    return replace(memory, sightings=tuple(sightings[key] for key in sorted(sightings)))

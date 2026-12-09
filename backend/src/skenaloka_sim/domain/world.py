from dataclasses import dataclass, field, replace
from typing import ClassVar

from .actions import ActionResult
from .village import POINTS


def _check_count(name: str, value: int, maximum: int | None = None) -> None:
    if type(value) is not int or value < 0 or (maximum is not None and value > maximum):
        raise ValueError(f"Invalid {name}: {value!r}")


@dataclass(frozen=True, slots=True)
class Sighting:
    location_id: str
    tick: int
    food_stock: int


@dataclass(frozen=True, slots=True)
class Memory:
    sightings: tuple[Sighting, ...] = ()
    last_result: ActionResult | None = None

    def last_seen(self, location_id: str) -> Sighting | None:
        return next((s for s in self.sightings if s.location_id == location_id), None)


@dataclass(frozen=True, slots=True)
class Agent:
    agent_id: str
    name: str
    role: str
    location_id: str
    hunger: int = 2
    food_inventory: int = 1
    credits: int = 3
    energy: int = 8
    current_goal: str = "orient"
    current_action: str = "idle"
    destination_id: str | None = None
    memory: Memory = field(default_factory=Memory)

    def __post_init__(self) -> None:
        if self.location_id not in POINTS:
            raise ValueError(f"Unknown location: {self.location_id}")
        _check_count("energy", self.energy, 12)
        _check_count("hunger", self.hunger, 12)
        _check_count("food_inventory", self.food_inventory)
        _check_count("credits", self.credits)

    @property
    def position(self) -> tuple[float, float, float]:
        x, z = POINTS[self.location_id]
        return x, 0, z


@dataclass(frozen=True, slots=True)
class Facility:
    facility_id: str
    food_stock: int
    credits: int = 0

    def __post_init__(self) -> None:
        _check_count("food_stock", self.food_stock)
        _check_count("credits", self.credits)


@dataclass(frozen=True, slots=True)
class WorldState:
    MINUTES_PER_TICK: ClassVar[int] = 5
    run_id: str
    scenario_id: str
    village_name: str
    seed: int
    tick: int
    agents: tuple[Agent, ...]
    facilities: tuple[Facility, ...]
    event_sequence: int = 0

    def __post_init__(self) -> None:
        _check_count("tick", self.tick)
        _check_count("event_sequence", self.event_sequence)
        if len({a.agent_id for a in self.agents}) != len(self.agents):
            raise ValueError("Duplicate agent ID")
        if len({f.facility_id for f in self.facilities}) != len(self.facilities):
            raise ValueError("Duplicate facility ID")

    @property
    def elapsed_minutes(self) -> int:
        return self.tick * self.MINUTES_PER_TICK

    def agent(self, agent_id: str) -> Agent:
        for agent in self.agents:
            if agent.agent_id == agent_id:
                return agent
        raise KeyError(agent_id)

    def facility_at(self, location_id: str) -> Facility | None:
        return next((f for f in self.facilities if f.facility_id == location_id), None)

    def with_agent(self, updated: Agent) -> "WorldState":
        for index, actor in enumerate(self.agents):
            if actor.agent_id == updated.agent_id:
                return replace(
                    self, agents=(*self.agents[:index], updated, *self.agents[index + 1 :])
                )
        raise KeyError(updated.agent_id)


def create_initial_world(*, run_id: str, seed: int) -> WorldState:
    """Buat state tick 0 dari susunan tetap skenario village_food."""
    if not isinstance(run_id, str) or not run_id.strip():
        raise ValueError("run_id harus berupa teks yang memiliki isi")
    if type(seed) is not int or not 0 <= seed < 2**32:
        raise ValueError("seed harus berupa integer antara 0 dan 4294967295")

    return WorldState(
        run_id=run_id,
        scenario_id="village_food",
        village_name="Desa Lembah",
        seed=seed,
        tick=0,
        agents=(
            Agent("warga-01", "Sari", "petani", "ladang"),
            Agent("warga-02", "Joko", "petani", "ladang", energy=4),
            Agent("warga-03", "Wati", "pedagang", "kios", energy=9),
            Agent("warga-04", "Budi", "mekanik", "bengkel", energy=2),
            Agent("warga-05", "Dewi", "penjaga gudang", "gudang", energy=11),
            Agent("warga-06", "Agus", "pengangkut", "gudang", energy=6),
        ),
        facilities=(
            Facility("ladang", food_stock=6),
            Facility("gudang", food_stock=8),
            Facility("kios", food_stock=4),
            Facility("bengkel", food_stock=0),
        ),
    )

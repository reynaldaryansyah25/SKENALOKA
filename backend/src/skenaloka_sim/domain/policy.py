from dataclasses import replace
from hashlib import blake2s
from typing import Protocol

from .actions import ActionProposal, Candidate, Decision, Factor
from .perception import Observation
from .rules import ENERGY_COST, PRICE
from .village import GATHER_SITES, SHOP, WORKPLACE, route
from .world import Memory


class Policy(Protocol):
    def decide(self, observation: Observation, memory: Memory, seed: int) -> Decision:
        """Return a ranked proposal using only personal knowledge and the public map."""
        ...


def _option(here: str, destination: str, goal: str, kind: str, *factors: Factor) -> Candidate:
    path = route(here, destination)
    if len(path) > 1:
        proposal = ActionProposal("move", path[1])
        factors = (*factors, Factor("travel_edges", -4 * (len(path) - 1)))
    else:
        proposal = ActionProposal(kind, None if kind in ("wait", "eat") else destination)
    return Candidate(goal, destination, proposal, factors)


def _tie_key(candidate: Candidate, agent_id: str, seed: int) -> str:
    identity = f"{seed}/{agent_id}/{candidate.goal}/{candidate.destination}"
    return blake2s(identity.encode(), digest_size=8).hexdigest()


class UtilityPolicy:
    def decide(self, observation: Observation, memory: Memory, seed: int) -> Decision:
        actor = observation.actor
        here = actor.location_id
        options = [
            _option(
                here,
                here,
                "rest",
                "wait",
                Factor("rest_base", 3),
                Factor("fatigue", 19 * max(0, 5 - actor.energy)),
            )
        ]
        if actor.food_inventory and actor.hunger:
            options.append(
                _option(
                    here,
                    here,
                    "satisfy_hunger",
                    "eat",
                    Factor("hunger", 8 * actor.hunger),
                    Factor("preserve_ration", -15),
                )
            )
        if actor.energy >= ENERGY_COST["move"] and actor.food_inventory < 2:
            for site in (*GATHER_SITES, SHOP):
                purchase = site == SHOP
                if purchase and actor.credits < PRICE:
                    continue
                sighting = memory.last_seen(site)
                # After twelve ticks a previously empty remote site is worth checking again.
                fresh = sighting is not None and observation.tick - sighting.tick < 12
                if fresh and sighting.food_stock == 0:
                    continue
                options.append(
                    _option(
                        here,
                        site,
                        "obtain_food",
                        "buy_food" if purchase else "collect_food",
                        Factor("reserve_deficit", 14 * (2 - actor.food_inventory)),
                        Factor("unfed_hunger", 3 * actor.hunger if not actor.food_inventory else 0),
                        Factor("stock_knowledge", 4 if fresh else -4),
                        Factor("purchase_cost", -PRICE if purchase else 0),
                    )
                )
        job = WORKPLACE.get(actor.role)
        if job is not None and actor.energy >= ENERGY_COST["work"]:
            options.append(
                _option(
                    here,
                    job,
                    "earn_credits",
                    "work",
                    Factor("role_work", 14),
                    Factor("packed_rations", 8 if actor.food_inventory >= 2 else 0),
                    Factor("income_need", 2 * max(0, 5 - actor.credits)),
                )
            )
        ranked = [replace(c, tie_key=_tie_key(c, actor.agent_id, seed)) for c in options]
        ranked.sort(key=lambda c: (-c.score, c.tie_key, c.goal, c.destination))
        return Decision("utility-v1", tuple(ranked))

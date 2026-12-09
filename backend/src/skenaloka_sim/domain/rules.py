"""Aturan otoritatif. Setiap resolusi memakai saldo saat giliran aktor diproses."""

from dataclasses import replace

from .actions import ActionProposal, ActionResult
from .village import GATHER_SITES, SHOP, WORKPLACE, neighbors
from .world import Agent, Facility, WorldState

PRICE = 2
WAGE = 2
HARVEST = 2
ENERGY_COST = {"move": 1, "eat": 0, "collect_food": 1, "work": 2, "buy_food": 1, "wait": 0}


def rejection_reason(actor: Agent, local: Facility | None, proposal: ActionProposal) -> str | None:
    kind, target = proposal.kind, proposal.target_id
    if kind not in ENERGY_COST:
        return "unknown_action"
    if kind in ("wait", "eat"):
        if target is not None:
            return "unexpected_target"
        if kind == "eat" and not actor.food_inventory:
            return "no_food"
    elif kind == "move":
        if target not in neighbors(actor.location_id):
            return "not_adjacent"
    else:
        if target != actor.location_id or local is None:
            return "not_at_target"
        if kind == "collect_food" and target not in GATHER_SITES:
            return "wrong_facility"
        if kind == "buy_food" and target != SHOP:
            return "wrong_facility"
        if kind == "work" and target != WORKPLACE.get(actor.role):
            return "wrong_workplace"
        if kind in ("buy_food", "collect_food") and local.food_stock == 0:
            return "out_of_stock"
        if kind == "buy_food" and actor.credits < PRICE:
            return "insufficient_credit"
    if actor.energy < ENERGY_COST[kind]:
        return "insufficient_energy"
    return None


def resolve_action(
    world: WorldState, agent_id: str, proposal: ActionProposal
) -> tuple[WorldState, ActionResult]:
    actor = world.agent(agent_id)
    local = world.facility_at(actor.location_id)
    reason = rejection_reason(actor, local, proposal)
    if reason is not None:
        return world, ActionResult(world.tick, proposal, False, reason)

    kind = proposal.kind
    actor = replace(actor, energy=actor.energy - ENERGY_COST[kind])
    facility = local
    if kind == "move":
        actor = replace(actor, location_id=proposal.target_id)
    elif kind == "wait":
        actor = replace(actor, energy=min(12, actor.energy + 4))
    elif kind == "eat":
        actor = replace(
            actor, food_inventory=actor.food_inventory - 1, hunger=max(0, actor.hunger - 5)
        )
    elif kind in ("collect_food", "buy_food"):
        price = PRICE if kind == "buy_food" else 0
        actor = replace(
            actor, food_inventory=actor.food_inventory + 1, credits=actor.credits - price
        )
        facility = replace(local, food_stock=local.food_stock - 1, credits=local.credits + price)
    elif kind == "work":
        actor = replace(actor, credits=actor.credits + WAGE)
        if actor.location_id == "ladang":
            facility = replace(local, food_stock=local.food_stock + HARVEST)

    after = world.with_agent(actor)
    if facility is not local:
        after = replace(
            after, facilities=tuple(facility if f is local else f for f in world.facilities)
        )
    return after, ActionResult(world.tick, proposal, True, "ok")

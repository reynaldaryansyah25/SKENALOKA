extends RefCounted

## Validate a complete update before it can move a character or advance the cursor.
static func count_value(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(value) and value >= 0 and value == floor(value)


static func texts(obj: Variant, keys: Array) -> bool:
	if not obj is Dictionary:
		return false
	for key in keys:
		if not obj.get(key) is String or obj[key].is_empty():
			return false
	return true


static func valid_proposal(value: Variant) -> bool:
	return (texts(value, ["kind"]) and value.has("target_id")
		and (value.target_id == null or value.target_id is String))


static func valid_result(value: Variant) -> bool:
	return (texts(value, ["reason"]) and value.get("accepted") is bool
		and count_value(value.get("tick")) and valid_proposal(value.get("proposal")))


static func valid_memory(value: Variant) -> bool:
	if not value is Dictionary or not value.get("sightings") is Array or not value.has("last_result"):
		return false
	for sight in value.sightings:
		if (not texts(sight, ["location_id"]) or not count_value(sight.get("tick"))
				or not count_value(sight.get("food_stock"))):
			return false
	return value.last_result == null or valid_result(value.last_result)


static func valid_facility(value: Variant) -> bool:
	return (texts(value, ["facility_id"]) and count_value(value.get("food_stock"))
		and count_value(value.get("credits")))


static func valid_agent(a: Variant, roads: Node3D) -> bool:
	if not texts(a, ["agent_id", "name", "role", "location_id", "current_goal", "current_action"]):
		return false
	if not roads.point_ids.has(a.location_id) or not a.has("destination_id"):
		return false
	if a.destination_id != null and not roads.point_ids.has(a.destination_id):
		return false
	var site: Node3D = roads.get_node(NodePath(a.location_id))
	var p = a.get("position")
	if not p is Dictionary:
		return false
	for axis in ["x", "y", "z"]:
		if not (p.get(axis) is float or p.get(axis) is int) or not is_finite(p[axis]):
			return false
	if not Vector3(p.x, p.y, p.z).is_equal_approx(site.position):
		return false
	for key in ["hunger", "energy", "food_inventory", "credits"]:
		if not count_value(a.get(key)):
			return false
	return a.hunger <= 12 and a.energy <= 12 and valid_memory(a.get("memory"))


static func valid_record(e: Variant, a: Dictionary, world: Dictionary, roads: Node3D) -> bool:
	if not texts(e, ["agent_id", "run_id", "event_id"]) or e.agent_id != a.agent_id or e.run_id != world.run_id:
		return false
	if e.get("schema_version") != 1 or e.get("tick") != world.tick or not count_value(e.get("sequence")):
		return false
	if e.event_id != "%s/%d" % [e.run_id, e.sequence] or e.get("agent_after") != a:
		return false
	var obs = e.get("observation")
	if not obs is Dictionary or obs.get("tick") != world.tick - 1 or not obs.has("local_facility"):
		return false
	if not valid_agent(obs.get("actor"), roads) or obs.actor.agent_id != a.agent_id:
		return false
	if not valid_memory(e.get("memory_used")) or not e.has_all(["facility_before", "facility_after"]):
		return false
	for local in [obs.local_facility, e.facility_before, e.facility_after]:
		if local != null and not valid_facility(local):
			return false
	var decision = e.get("decision")
	if not texts(decision, ["policy_id"]) or not decision.get("candidates") is Array or decision.candidates.is_empty() or decision.get("chosen_index") != 0:
		return false
	for c in decision.candidates:
		if (not texts(c, ["destination", "goal"]) or not valid_proposal(c.get("proposal"))
				or not c.get("factors") is Array or not c.get("tie_key") is String):
			return false
		var total := 0
		for f in c.factors:
			if not texts(f, ["name"]) or not (f.get("points") is float or f.get("points") is int) or f.points != floor(f.points):
				return false
			total += int(f.points)
		if total != c.get("score"):
			return false
	var result = e.get("result")
	return (valid_result(result) and result.tick == world.tick
		and result.proposal == decision.candidates[0].proposal and a.memory.last_result == result)


static func valid_state(data: Dictionary, roads: Node3D, previous: Dictionary) -> bool:
	if data.get("schema_version") != 1 or not count_value(data.get("version")) or not data.get("playing") is bool:
		return false
	if not count_value(data.get("speed")) or int(data.speed) not in [1, 2, 4]:
		return false
	if not data.get("gap") is bool or not data.get("events") is Array or not data.get("latest") is Dictionary:
		return false
	var w = data.get("world")
	if not texts(w, ["run_id", "village_name", "scenario_id"]) or w.get("schema_version") != 1 or not count_value(w.get("tick")):
		return false
	if not count_value(w.get("elapsed_minutes")) or not count_value(w.get("event_sequence")) or not w.get("agents") is Array or w.agents.size() != 6:
		return false
	if w.event_sequence != w.tick * 6 or data.latest.size() != (6 if w.tick > 0 else 0):
		return false
	if not count_value(w.get("seed")) or not w.get("facilities") is Array or w.facilities.size() != roads.FACILITIES.size():
		return false
	var facilities := {}
	for f in w.facilities:
		if not valid_facility(f):
			return false
		if not roads.FACILITIES.has(StringName(f.facility_id)) or facilities.has(f.facility_id):
			return false
		facilities[f.facility_id] = true
	var ids := {}
	for a in w.agents:
		if not valid_agent(a, roads) or ids.has(a.agent_id):
			return false
		ids[a.agent_id] = true
		if w.tick > 0 and not valid_record(data.latest.get(a.agent_id), a, w, roads):
			return false
	var cursor := 0
	if not previous.is_empty() and previous.world.run_id == w.run_id:
		cursor = int(previous.world.event_sequence)
		if data.version < previous.version or w.tick < previous.world.tick:
			return false
		if (data.version == previous.version and (w != previous.world or data.playing != previous.playing
				or data.speed != previous.speed or data.latest != previous.latest)):
			return false
		for old in previous.world.agents:
			if not ids.has(old.agent_id):
				return false
	if data.events.size() > 96:
		return false
	if data.gap:
		if data.events.is_empty() or not data.events[0] is Dictionary or not count_value(data.events[0].get("sequence")) or data.events[0].sequence <= cursor + 1:
			return false
		cursor = int(data.events[0].sequence) - 1
	for event in data.events:
		cursor += 1
		if not texts(event, ["event_id", "agent_id", "action", "reason", "location_id"]) or event.get("sequence") != cursor:
			return false
		if not ids.has(event.agent_id) or not roads.point_ids.has(event.location_id) or not event.get("accepted") is bool:
			return false
		if event.event_id != "%s/%d" % [w.run_id, cursor] or event.get("tick") != ceili(cursor / 6.0):
			return false
	return cursor == w.event_sequence


static func valid_catalog(data: Dictionary) -> bool:
	var catalog = data.get("catalog")
	if not catalog is Dictionary or not catalog.get("runs") is Array or not catalog.get("snapshots") is Array:
		return false
	var ids := {}
	for r in catalog.runs:
		if (not texts(r, ["label", "run_id"]) or ids.has(r.run_id)
				or not count_value(r.get("head_tick")) or not count_value(r.get("fork_tick"))
				or r.fork_tick > r.head_tick or not count_value(r.get("intervened")) or r.intervened > 1):
			return false
		ids[r.run_id] = r
	if not texts(catalog, ["active_run_id"]) or not ids.has(catalog.active_run_id):
		return false
	var w: Dictionary = data.world
	if not ids.has(w.run_id) or w.tick < ids[w.run_id].fork_tick or w.tick > ids[w.run_id].head_tick:
		return false
	var snapshots := {}
	for s in catalog.snapshots:
		if (not texts(s, ["run_id", "snapshot_id"]) or not ids.has(s.run_id)
				or snapshots.has(s.snapshot_id) or not count_value(s.get("tick"))):
			return false
		snapshots[s.snapshot_id] = true
	if data.get("mode") == "replay":
		if not data.get("audit_tail") is Array:
			return false
		var previous := -1
		for e in data.audit_tail:
			if (not texts(e, ["run_id", "event_type"]) or e.run_id != w.run_id
					or not e.has("agent_id") or not count_value(e.get("tick")) or e.tick > w.tick
					or not count_value(e.get("sequence")) or (previous >= 0 and e.sequence != previous + 1)):
				return false
			previous = int(e.sequence)
	return true

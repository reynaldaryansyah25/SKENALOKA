extends RefCounted

const Wire := preload("res://integration/wire.gd")
const METRICS := ["agents","hungry","warehouse","food","consumed","purchases","accepted","rejected"]


static func counts(value: Variant, keys: Array) -> bool:
	if not value is Dictionary: return false
	for key in keys:
		if not Wire.count_value(value.get(key)): return false
	return true


static func projects(data: Dictionary) -> bool:
	if not Wire.texts(data,["active_project_id"]) or not data.get("projects") is Array or not data.get("templates") is Array:
		return false
	var ids := {}
	for p in data.projects:
		if (not Wire.texts(p,["project_id","name","active_run","scenario_id"]) or ids.has(p.project_id)
				or not counts(p,["version","tick","agent_count"]) or not p.has("last_saved")): return false
		ids[p.project_id] = true
	for t in data.templates:
		if not Wire.texts(t,["id","name"]): return false
	return not data.templates.is_empty() and (data.projects.is_empty() or ids.has(data.active_project_id))


static func actor(a: Variant) -> bool:
	return Wire.texts(a,["agent_id","name","role","current_action","current_goal"])


static func valid(path: String, data: Dictionary) -> bool:
	var route := path.get_slice("?",0)
	if route=="/projects": return projects(data)
	if route=="/commands": return Wire.texts(data,["request_id","run_id"]) and Wire.texts(data.get("details"),["project_id"])
	if route=="/state":
		if not Wire.texts(data.get("world"),["run_id"]) or not counts(data.world,["tick"]) or not data.get("catalog") is Dictionary or not Wire.valid_catalog(data): return false
		for r in data.catalog.runs:
			if not Wire.texts(r,["project_id"]) or not r.has_all(["parent_run_id","snapshot_id"]): return false
		for s in data.catalog.snapshots:
			if not Wire.texts(s,["created_at"]): return false
		return true
	match route.get_file():
		"overview":
			if (not counts(data.get("metrics"),METRICS) or not Wire.texts(data.get("run"),["label","run_id"])
					or not Wire.texts(data,["project_name","active_run_id","scenario"])
					or not counts(data,["tick","elapsed_minutes"]) or not data.get("agents") is Array or not data.get("history") is Array): return false
			for p in data.history:
				if not counts(p,["tick","warehouse"]): return false
			for a in data.agents:
				if not actor(a): return false
		"timeline":
			if (not counts(data,["accepted","rejected"]) or not data.has_all(["agent","older_before"])
					or not data.get("events") is Array or (data.agent!=null and not actor(data.agent))): return false
			for e in data.events:
				if (not Wire.texts(e,["run_id","event_id","event_type"]) or not counts(e,["sequence","tick"])
						or not e.has_all(["agent_id","hunger_before","hunger_after","energy_before","energy_after"])): return false
		"compare":
			if (not Wire.texts(data,["parent_run_id","snapshot_id"]) or not counts(data,["start_tick","end_tick"])
					or data.get("status") not in ["common_horizon","at_checkpoint","comparable"] or not data.get("limited") is bool or not counts(data.get("absolute_delta"),METRICS)): return false
			for key in ["A","B"]:
				var b = data.get(key)
				if not Wire.texts(b,["run_id"]) or not counts(b,["head_tick"]) or not counts(b.get("metrics"),METRICS) or not b.get("interventions") is Array: return false
				for item in b.interventions:
					if not counts(item,["tick","delta"]): return false
		"event":
			var e = data.get("event")
			if not Wire.texts(e,["run_id","event_type"]) or not counts(e,["tick"]) or not e.get("payload") is Dictionary: return false
			if e.payload.has("decision"):
				var d = e.payload.decision
				if not Wire.texts(d,["policy_id"]) or not d.get("candidates") is Array or not Wire.valid_result(e.payload.get("result")): return false
				for c in d.candidates:
					if not Wire.texts(c,["goal","destination"]) or not (c.get("score") is float or c.get("score") is int): return false
		_: return false
	return true

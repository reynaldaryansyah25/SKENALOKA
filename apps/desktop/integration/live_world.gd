extends Node3D

const Resident := preload("res://agents/villager/villager.tscn")
const Cast = preload("res://agents/residents/catalog.gd")
const Worker = preload("res://agents/residents/worker.gd")
const ClockLight = preload("res://world/village/daylight.gd")
const Mechanic = preload("res://agents/budi/performer.gd")
const Bench = preload("res://agents/budi/workbench.gd")
var residents := {}
var run_id := ""
var replay := false
var last_version := -1
var selected_id := ""
var place := {}
var first_tour := "--lihat-budi" in OS.get_cmdline_user_args()
var daylight = ClockLight.new()
@onready var panel := $HUD/SimulationPanel
@onready var roads := $Village/Roads


func _ready() -> void:
	add_child(daylight)
	daylight.configure(self)
	$API.state_received.connect(apply_state)
	$API.status_changed.connect(panel.availability)
	panel.command_requested.connect($API.submit)
	panel.agent_selected.connect(select_agent)
	$Cameras.resident_picked.connect(select_agent)
	$Cameras.place_picked.connect(inspect_place)
	var modes: HBoxContainer = $HUD/CameraPanel/Modes
	var icons := preload("res://ui/components/icons.gd")
	for entry in [["Jelajah",$Cameras.explore,"compass"],["Ikuti",$Cameras.follow_selected,"follow"],["Taktis",$Cameras.enter_tactical,"orbit"]]:
		var button := Button.new()
		button.name = entry[0]
		button.text = entry[0]
		icons.decorate(button,entry[2],15)
		button.add_theme_font_size_override("font_size",14)
		button.pressed.connect(entry[1])
		modes.add_child(button)
	var angles := MenuButton.new()
	angles.name = "Views"
	angles.text = "Sudut lain"
	angles.flat = false
	icons.decorate(angles,"camera",15)
	angles.get_popup().add_item("Serong dari atap",2)
	angles.get_popup().add_item("Tur bengkel Budi",0)
	angles.get_popup().add_item("Potret warga",1)
	angles.get_popup().id_pressed.connect(func(id):
		if id == 0: $Cameras.tour_budi()
		elif id == 1: $Cameras.portrait_selected()
		else: $Cameras.rooftops())
	modes.add_child(angles)
	$Cameras.mode_changed.connect(update_camera_bar)
	update_camera_bar($Cameras.mode_caption)
	panel.get_node("Inspector/Box/Follow").pressed.connect($Cameras.follow_selected)
	var experiment = panel.get_node("Bar/Box/Experiment")
	experiment.command_requested.connect($API.submit)
	experiment.review_requested.connect($API.review)
	experiment.live_requested.connect($API.return_live)


func update_camera_bar(caption: String) -> void:
	var modes: HBoxContainer = $HUD/CameraPanel/Modes
	var active := "Jelajah"
	if $Cameras.tactical.current:
		active = "Taktis" if caption == "Taktis" else "Views"
	elif $Cameras.following:
		active = "Ikuti"
	for key in ["Jelajah", "Ikuti", "Taktis", "Views"]:
		modes.get_node(key).theme_type_variation = &"NavSelected" if key == active else &""
	modes.get_node("Views").text = caption if active == "Views" else "Sudut lain"
	modes.get_node("Ikuti").tooltip_text = caption if active == "Ikuti" else "Ikuti warga yang dipilih"


func spawn(actor: Dictionary, slot: int) -> Node3D:
	var view = Resident.instantiate()
	view.name = actor.agent_id
	$Residents.add_child(view)
	# Keep the root at the logical coordinate. Offset the mesh/picking shape only.
	var offset: Vector3 = [Vector3(-1.15,0,-.10),Vector3(.91,0,-.10),Vector3(.15,0,.38),Vector3.ZERO,Vector3(.87,0,.25),Vector3(-.85,0,.32)][slot]
	var slug: String = Cast.PROFILES[actor.agent_id].id
	view.get_node("Rig").hide()
	if actor.agent_id == "warga-04":
		offset = Vector3.ZERO
		view.get_node("Rig").hide()
		view.performer = Mechanic.new()
		view.add_child(view.performer)
		var station = Bench.new()
		$Village.add_child(station)
		station.position = roads.get_node("bengkel").position
		station.rotation.y = PI/2
		view.performer.station = station
	else:
		var performer = Worker.new()
		performer.resident = slug
		performer.model = Cast.MODELS[slug]
		view.performer=performer
		view.add_child(performer)
		performer.position = offset
		var body_scale: Vector3 = {"sari":Vector3(.87,.91,.91),"joko":Vector3(.93,.97,.94),"wati":Vector3(.92,.92,.96),"dewi":Vector3(.84,.94,.88),"agus":Vector3(1.01,.98,1.02)}[slug]
		performer.scale=body_scale
	view.get_node("Rig").position += offset
	var area := Area3D.new()
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("agent_id", actor.agent_id)
	area.position = offset + Vector3.UP * 0.90
	var shape := CapsuleShape3D.new()
	shape.height = 1.8
	shape.radius = 0.32
	var collision := CollisionShape3D.new()
	collision.shape = shape
	area.add_child(collision)
	view.add_child(area)
	var label := Label3D.new()
	label.text = actor.name
	label.name = "NameTag"
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 36
	label.pixel_size = 0.0022
	label.position = offset + Vector3.UP * 2.02
	label.visibility_range_begin = 2.6
	label.visible = false
	view.add_child(label)
	return view


func apply_state(data: Dictionary) -> void:
	var reviewing: bool = data.get("mode") == "replay"
	var fresh: bool = run_id != data.world.run_id or replay != reviewing or reviewing or panel.get_node("Bar/Box/Experiment").reviewing
	if not fresh and last_version == int(data.version):
		return
	run_id = data.world.run_id
	replay = reviewing
	last_version = int(data.version)
	daylight.apply_minutes(int(data.world.elapsed_minutes))
	var interval := 0.8 / float(data.speed)
	for a in data.world.agents:
		var id: String = a.agent_id
		if not residents.has(id):
			var view := spawn(a, residents.size())
			view.position = Vector3(a.position.x, a.position.y, a.position.z)
			residents[id] = {"view": view, "path": [], "end": a.location_id,
				"state": a, "interval": interval, "rate": 0.0}
		var r: Dictionary = residents[id]
		if fresh:
			r.view.position = Vector3(a.position.x, a.position.y, a.position.z)
			r.path.clear()
			r.rate = 0.0
			r.end = a.location_id
		r.state = a
		r.interval = interval
		if not fresh:
			if not data.gap:
				for event in data.events:
					if event.agent_id == id and event.accepted and event.action == "move":
						append_route(r, event.location_id)
			# After a long disconnect, reconnect along the village graph.
			append_route(r, a.location_id)
		r.view.at_bench = a.location_id == "bengkel" and r.path.is_empty()
	panel.show_state(data, fresh)
	if fresh:
		select_agent(selected_id if residents.has(selected_id) else "")
	if not place.is_empty(): show_place()
	if first_tour and residents.has("warga-04"):
		first_tour = false
		$Cameras.tour_budi.call_deferred()


func append_route(r: Dictionary, destination: String) -> void:
	if r.end == destination:
		return
	var points: PackedVector3Array = roads.path_between(r.end, destination)
	for i in range(1, points.size()):
		r.path.append(points[i])
	r.end = destination


func select_agent(id: String) -> void:
	if not id.is_empty() and not residents.has(id):
		return
	place.clear()
	selected_id = id
	for key in residents:
		residents[key].view.get_node("NameTag").visible = key == id
	panel.inspect(id)
	if not residents.is_empty():
		var target: Dictionary = residents[residents.keys()[0] if id.is_empty() else id]
		$Cameras.set_target(target.view, target.state.name)


func _process(delta: float) -> void:
	for r in residents.values():
		var view = r.view
		var sample: Vector3 = view.position
		if not r.path.is_empty():
			var target: Vector3 = r.path[0]
			if r.rate == 0.0:
				r.rate = sample.distance_to(target) / r.interval
			sample = sample.move_toward(target, r.rate * delta)
			if sample.is_equal_approx(target):
				r.path.pop_front()
				r.rate = 0.0
		view.at_bench = r.state.location_id == "bengkel" and r.path.is_empty()
		view.performer.location_id = r.state.location_id if r.path.is_empty() else ""
		view.performer.village_hour = daylight.hour
		view.present_position(sample, delta, r.state.current_action)


func inspect_place(title: String, detail: String) -> void:
	select_agent("")
	place = {"title":title,"detail":detail}
	show_place()


func show_place() -> void:
	panel.inspect_place(place.title, place.detail)

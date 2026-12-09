extends SceneTree

var live
var api
var panel
var experiment
var errors: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		errors.append(message)


func settled(version: int, mode: String = "live", tick: int = -1) -> bool:
	var until := Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < until:
		var state: Dictionary = panel.state
		if (api.online and api.pending.is_empty() and live.last_version >= version
				and state.get("mode") == mode and (tick < 0 or state.world.tick == tick)):
			return true
		await process_frame
	check(false, "Versi/mode/tick gagal %s %s %s" % [version, mode, tick])
	return false


func press(path: String) -> void:
	var button = experiment.get_node(path)
	check(not button.disabled, "Tombol terkunci " + path)
	var before: int = live.last_version
	button.pressed.emit()
	await settled(before + 1)


func steps(n: int) -> void:
	for _i in range(n):
		var version: int = live.last_version
		panel.buttons.get_node("Step").pressed.emit()
		await settled(version + 1)


func pick_run(id: String) -> void:
	for i in range(experiment.runs.item_count):
		if experiment.runs.get_item_metadata(i) == id:
			experiment.runs.select(i)
			experiment.runs.item_selected.emit(i)
			return
	check(false, "Run hilang " + id)


func run() -> void:
	create_timer(55).timeout.connect(func(): push_error("Timeout E2E history"); quit(1))
	change_scene_to_file("res://main/main.tscn")
	await scene_changed
	live = current_scene
	api = live.get_node("API")
	panel = live.panel
	experiment = panel.get_node("Bar/Box/Experiment")
	if not await settled(0):
		quit(1)
		return
	panel.buttons.get_node("Experiments").button_pressed = true
	check(experiment.visible, "Panel dapat dibuka")
	live.select_agent("warga-04")
	var camera = live.get_node("Cameras")
	var follow := InputEventAction.new()
	follow.action = "change_camera"
	follow.pressed = true
	root.push_input(follow)
	var residents := {}
	for id in live.residents:
		residents[id] = live.residents[id].view
	var parent: String = live.run_id
	await steps(4)
	await press("CheckpointRow/Save")
	check(experiment.snapshots.item_count == 1, "Checkpoint t4")
	var origins: Array = panel.state.world.agents.duplicate(true)
	await steps(1)
	await press("BranchRow/Restore")
	check(panel.state.world.tick == 4 and live.run_id != parent and panel.state.world.agents == origins, "Restore anak di t4")
	await press("BranchRow/Fork")
	var pair := {}
	for r in panel.state.catalog.runs:
		if r.label in ["A", "B"]:
			pair[r.label] = r.run_id
			check(r.parent_run_id == parent and r.fork_tick == 4, "Asal cabang")
	for label in ["A", "B"]:
		pick_run(pair[label])
		await press("RunRow/Switch")
		check(panel.state.world.agents == origins and live.run_id == pair[label], "State cabang awal")
		if label == "B":
			await press("BranchRow/Food")
			check(experiment.get_node("BranchRow/Food").disabled, "Intervensi terkunci sesudah sukses")
		await steps(12)
		check(panel.state.world.tick == 16, "Horizon t16")
	var version: int = live.last_version
	pick_run(pair.A)
	experiment.tick.value = 4
	experiment.get_node("HistoryRow/Review").pressed.emit()
	await settled(version, "replay", 4)
	check(panel.state.world.run_id == pair.A and panel.state.world.agents == origins, "Replay A t4")
	check(panel.buttons.get_node("Play").disabled and experiment.get_node("CheckpointRow/Save").disabled, "Mutasi dikunci saat replay")
	api.submit("play")
	check(api.pending.is_empty() and api.state.world.run_id == pair.B and api.state.world.tick == 16, "Head live tetap pada B t16")
	for a in panel.state.world.agents:
		var v = live.residents[a.agent_id].view
		check(residents[a.agent_id] == v and v.position.is_equal_approx(Vector3(a.position.x, a.position.y, a.position.z)), "Posisi dan instance historis")
	check(camera.following and camera.villager == residents["warga-04"], "Kamera mengikuti warga yang sama")
	for e in panel.state.audit_tail:
		check(e.run_id == pair.A, "Jurnal terisolasi")
	var output := OS.get_environment("SKENALOKA_HISTORY_CAPTURE")
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output) == OK, "Simpan tampilan replay")
	experiment.get_node("HistoryRow/Live").pressed.emit()
	await settled(version, "live", 16)
	check(live.run_id == pair.B and live.get_node("Residents").get_child_count() == 6, "Kembali ke B tanpa duplikasi")
	if errors.is_empty():
		print("OK: Godot HTTP end-to-end · checkpoint, restore, A/B t16, replay A t4 ke live B t16; enam instance dan kamera sama")
	quit(int(not errors.is_empty()))

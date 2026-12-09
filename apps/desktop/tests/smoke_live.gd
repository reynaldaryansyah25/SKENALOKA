extends SceneTree

var live
var api
var panel
var errors: Array[String] = []
var faults: Array[String] = []


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		errors.append(message)


func settled(minimum: int) -> bool:
	var until := Time.get_ticks_msec() + 7000
	while Time.get_ticks_msec() < until:
		if api.online and api.pending.is_empty() and live.last_version >= minimum:
			return true
		await process_frame
	check(false, "State tidak mencapai versi %d: %s" % [minimum, panel.get_node("Bar/Box/Notice").text])
	return false


func press_control(button: String) -> void:
	var before: int = live.last_version
	var control: Button = panel.buttons.get_node(button)
	check(not control.disabled, "Tombol terkunci: " + button)
	control.pressed.emit()
	await settled(before + 1)


func run() -> void:
	create_timer(50).timeout.connect(func(): push_error("Batas waktu uji live"); quit(1))
	if change_scene_to_file("res://main/main.tscn") != OK:
		quit(1)
		return
	await scene_changed
	live = current_scene
	api = live.get_node("API")
	panel = live.panel
	if not await settled(0):
		quit(1)
		return
	check(live.residents.size() == 6, "Enam ID stabil")
	if "--faults" in OS.get_cmdline_user_args():
		await fault_test()
	else:
		await integration_test()
	if errors.is_empty():
		print("OK: Godot HTTP end-to-end")
	quit(int(not errors.is_empty()))


func integration_test() -> void:
	var prior_run: String = live.run_id
	var version: int = live.last_version
	panel.speeds.item_selected.emit(panel.speeds.get_item_index(4))
	await settled(version + 1)
	await press_control("Play")
	await settled(live.last_version + 1)
	await press_control("Pause")
	var paused: int = api.state.world.tick
	await create_timer(0.40).timeout
	check(not api.state.playing and api.state.world.tick == paused and api.state.speed == 4, "Pause dan Speed")
	await press_control("Reset")
	check(live.run_id != prior_run and api.state.world.tick == 0 and api.state.speed == 1, "Reset run")
	check(live.get_node("Residents").get_child_count() == 6, "Reset tidak menggandakan karakter")
	var budi = live.residents["warga-04"].view
	var camera: Camera3D = root.get_camera_3d()
	var focus: Vector3 = budi.get_node("Rig").global_position + Vector3.UP
	var explorer: Node3D = live.get_node("Cameras/Explorer")
	explorer.position = focus + Vector3(1.0, -1.0, 3.0)
	camera.look_at(focus)
	await physics_frame
	await physics_frame
	var click := InputEventMouseButton.new()
	click.position = camera.unproject_position(focus)
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	root.push_input(click, true)
	check(live.selected_id == "warga-04" and panel.get_node("Inspector").visible, "Klik karakter 3D membuka Budi")
	var follow := InputEventAction.new()
	follow.action = "change_camera"
	follow.pressed = true
	root.push_input(follow)
	check(live.get_node("Cameras").following and live.get_node("Cameras").villager == budi, "Kamera mengikuti ID terpilih")
	var source: Vector3 = budi.position
	for target_tick in range(1, 19):
		await press_control("Step")
		check(api.state.world.tick == target_tick, "Step tepat satu tick")
		var actor: Dictionary = live.residents["warga-04"].state
		if target_tick == 14:
			check(actor.current_action == "move" and actor.location_id == "utara", "Move resmi ke utara")
			await create_timer(0.24).timeout
			var end: Vector3 = live.roads.get_node("utara").position
			check(budi.position.distance_to(source) > 0.01 and budi.position.distance_to(end) > 0.01,
				"Interpolasi melewati posisi antara")
			check(budi.animation.current_animation == "walk", "Animasi walk dari perpindahan")
		if target_tick >= 14 and target_tick <= 17:
			await create_timer(0.9).timeout
			var point: Vector3 = live.roads.get_node(NodePath(actor.location_id)).position
			check(budi.position.distance_to(point) < 0.01, "Posisi visual tiba di simpul logis")
	await process_frame
	var record: Dictionary = api.state.latest["warga-04"]
	check(record.result.accepted and record.result.proposal.kind == "collect_food", "Hasil collect_food sah")
	check(record.agent_after.food_inventory == record.observation.actor.food_inventory + 1, "Inventori bertambah satu")
	check(record.facility_after.food_stock == record.facility_before.food_stock - 1, "Stok ladang berkurang satu")
	check(budi.animation.current_animation == "activity", "Animasi aktivitas")
	var details: String = panel.get_node("Inspector/Box/Details").text
	check(details.contains("collect_food") and details.contains("Diterima") and details.contains("Memori"), "Inspector memakai rekaman resmi")
	var log_before: PackedStringArray = panel.entries.duplicate()
	await create_timer(0.5).timeout
	check(log_before == panel.entries and live.residents["warga-04"].view == budi, "Polling tanpa duplikasi")
	print("Tick 18: %s di %s, %s, pangan %d -> %d, stok %d -> %d. Urutan event %d." %
		[record.agent_id, record.agent_after.location_id, record.result.proposal.kind,
		record.observation.actor.food_inventory, record.agent_after.food_inventory,
		record.facility_before.food_stock, record.facility_after.food_stock, api.state.world.event_sequence])
	var output := OS.get_environment("SKENALOKA_CAPTURE")
	if not output.is_empty() and DisplayServer.get_name() != "headless":
		Input.action_press(&"look_left")
		await create_timer(0.8).timeout
		Input.action_release(&"look_left")
		await create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png(output) == OK, "Simpan frame dari renderer")


func fault_test() -> void:
	api.status_changed.connect(func(connected, awaiting, message):
		if not connected and not message.is_empty():
			faults.append(message)
			check(panel.buttons.get_node("Step").disabled, "Mutasi dikunci saat offline")
			if not awaiting:
				check(live.residents.size() == 6, "State terakhir dipertahankan"))
	var until := Time.get_ticks_msec() + 14000
	while faults.size() < 4 or not api.online:
		if Time.get_ticks_msec() > until:
			check(false, "Tidak pulih dari empat fault")
			return
		await process_frame
	check(live.last_version == 0 and api.state.world.tick == 0, "Kegagalan baca tidak memajukan tick")
	var stale: Dictionary = api.state.duplicate(true)
	await press_control("Step")
	check(api.state.world.tick == 1 and api.state.world.event_sequence == 6, "Timeout dan retry menghasilkan satu tick")
	check(not api.Wire.valid_state(stale, live.roads, api.state), "State lama setelah Step ditolak")
	check("\n".join(faults).contains("Timeout"), "Timeout konfirmasi dikenali")
	print("Gangguan tertangani: ", faults)

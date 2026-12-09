extends SceneTree

## Jalankan dengan --fixed-fps 60. Argumen pengguna opsional: -- --capture-dir=...
var failures: Array[String] = []
var explorer: CharacterBody3D
var roads
var resident: Node3D
var capture_dir := ""


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		failures.append(description)
		push_error(description)


func frames(count: int) -> void:
	for i in range(count):
		await physics_frame


func key_state(key: Key, down: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func tap(key: Key) -> void:
	key_state(key, true)
	key_state(key, false)


func capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	check(image != null and image.save_png(capture_dir.path_join(filename)) == OK,
		"Gagal menyimpan " + filename)


func run() -> void:
	# Kegagalan skrip di callback Godot dapat meninggalkan SceneTree terus berjalan.
	create_timer(125.0).timeout.connect(func(): push_error("Smoke test melewati batas waktu"); quit(1))
	if change_scene_to_file("res://main/preview.tscn") != OK:
		quit(1)
		return
	await scene_changed
	roads = current_scene.get_node("Village/Roads")
	resident = current_scene.get_node("Villager")
	explorer = current_scene.get_node("Cameras/Explorer")
	var eyes: Camera3D = explorer.get_node("Eyes")
	var follow: Camera3D = current_scene.get_node("Cameras/Follow/SpringArm3D/Camera3D")
	await frames(12)
	check(root.get_camera_3d() == eyes and explorer.is_on_floor(), "Kamera awal dan lantai")
	check(roads.FACILITIES.size() == 4 and roads.graph.get_point_count() == 11, "Isi graf desa")
	for id: StringName in [&"kios", &"gudang", &"ladang", &"bengkel"]:
		var path: PackedVector3Array = roads.path_between(&"gerbang", id)
		check(path.size() >= 2 and path[-1] == roads.get_node(NodePath(id)).position, "Akses " + id)
	for link: Array in roads.LINKS:
		var a: Vector3 = roads.get_node(NodePath(link[0])).global_position
		var b: Vector3 = roads.get_node(NodePath(link[1])).global_position
		var start := Transform3D(Basis.IDENTITY, a + Vector3.UP * 0.07)
		check(not explorer.test_move(start, b - a, null, 0.001, true), "Jalur terhalang " + str(link))

	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--capture-dir="):
			capture_dir = arg.trim_prefix("--capture-dir=")
	if not capture_dir.is_empty():
		if DisplayServer.get_name() == "headless" or DirAccess.make_dir_recursive_absolute(capture_dir) != OK:
			push_error("Capture membutuhkan renderer dan direktori yang dapat ditulis.")
			quit(1)
			return
		await capture("jelajah.png")
		await frames(75)

	var original := explorer.global_transform
	key_state(KEY_W, true)
	await frames(24)
	key_state(KEY_W, false)
	check(explorer.position.distance_to(original.origin) > 1.0, "WASD memindahkan penjelajah")
	var yaw := explorer.rotation.y
	key_state(KEY_LEFT, true)
	await frames(10)
	key_state(KEY_LEFT, false)
	check(explorer.rotation.y > yaw + 0.1, "Kontrol pandang")
	var parked := explorer.global_transform
	tap(KEY_F)
	await frames(2)
	check(root.get_camera_3d() == follow, "F mengaktifkan kamera pengikut")
	var old_camera := follow.global_position
	var leg: Node3D = resident.get_node("Rig/LeftLeg")
	var swing_min := leg.rotation.x
	var swing_max := swing_min
	for i in range(60):
		await physics_frame
		swing_min = minf(swing_min, leg.rotation.x)
		swing_max = maxf(swing_max, leg.rotation.x)
	check(swing_max - swing_min > 0.8, "Sendi kaki berayun saat berjalan")
	check(follow.global_position.distance_to(old_camera) > 1.0, "Kamera mengikuti perpindahan warga")
	check(follow.is_position_in_frustum(resident.global_position + Vector3.UP), "Warga dalam bingkai")
	if not capture_dir.is_empty():
		Input.action_press(&"look_right")
		await frames(36)
		Input.action_release(&"look_right")
		await frames(9)
		await capture("mengikuti.png")
		await frames(120)
		var memory := RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
		if memory > 0:
			print("Memori video dilaporkan renderer saat follow: %.1f MiB." % (memory / 1048576.0))
		print("Capture dua kamera selesai.")
		quit(int(not failures.is_empty()))
		return

	tap(KEY_F)
	await frames(2)
	check(root.get_camera_3d() == eyes and explorer.global_transform.is_equal_approx(parked),
		"F mengembalikan kamera ke posisi jelajah")
	tap(KEY_G)
	check(roads.overlay != null and roads.overlay.visible, "G menampilkan graf rute")
	tap(KEY_G)
	check(roads.overlay != null and not roads.overlay.visible, "G menyembunyikan graf rute")

	# Berjalan dari titik layanan kios ke arah tembok. Tanpa collision, x akan melampaui 10 m.
	explorer.position = Vector3(4.6, 0.02, 9)
	explorer.rotation.y = -PI / 2
	Input.action_press(&"walk_forward")
	await frames(140)
	Input.action_release(&"walk_forward")
	check(explorer.position.x > 5.0 and explorer.position.x < 6.3 and explorer.is_on_wall(),
		"Dinding/teras kios menahan penjelajah")

	var animation: AnimationPlayer = resident.get_node("AnimationPlayer")
	var visited: Array[StringName] = []
	var resumed := false
	for i in range(6200):
		await physics_frame
		if animation.current_animation == &"idle":
			for id: StringName in roads.FACILITIES:
				var stop: Marker3D = roads.get_node(NodePath(id))
				if resident.position.distance_to(stop.position) < 0.01 and id not in visited:
					visited.append(id)
		elif animation.current_animation == &"walk" and visited.size() == 4:
			resumed = true
			break
	check(visited == [&"ladang", &"bengkel", &"gudang", &"kios"] and resumed,
		"Urutan kunjungan, idle saat tiba, dan mulai berjalan lagi")
	print("Graf %d simpul / %d ruas. Tujuan saat idle: %s. Rentang ayun kaki: %.2f rad." %
		[roads.graph.get_point_count(), roads.LINKS.size(), visited, swing_max - swing_min])
	if failures.is_empty():
		print("OK: jelajah, collision, follow, animasi, dan rute desa.")
	quit(int(not failures.is_empty()))

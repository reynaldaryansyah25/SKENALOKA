extends SceneTree

var folder := OS.get_environment("SKENALOKA_VISUAL_DIR")
var movie := OS.get_environment("SKENALOKA_VISUAL_FRAMES")
var portrait_movie := OS.get_environment("SKENALOKA_PORTRAIT_FRAMES")
var failed := false


func _initialize() -> void:
	start.call_deferred()


func expect(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func until(fn: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+20000
	while not fn.call() and Time.get_ticks_msec()<deadline: await process_frame
	return fn.call()


func photo(id: String) -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	var result := root.get_texture().get_image().save_png(folder.path_join(id+".png"))
	expect(result==OK,"Menyimpan "+id)


func start() -> void:
	change_scene_to_file("res://main/desktop.tscn")
	await scene_changed
	var app = current_scene
	if not await until(func(): return not app.studio.busy and not app.studio.current.is_empty()):
		push_error("Studio gagal membaca proyek")
		quit(1)
		return
	app.studio.get_node("Body/Library/Open").pressed.emit()
	if not await until(func(): return app.world and app.world.residents.size()==6):
		push_error("Desa gagal disinkronkan")
		quit(1)
		return
	var world = app.world
	for tick in [1,2]:
		world.panel.buttons.get_node("Step").pressed.emit()
		if not await until(func(): return int(world.panel.state.world.tick)==tick):
			quit(1)
			return
	var budi = world.residents["warga-04"].view
	var actor: Dictionary = world.residents["warga-04"].state
	expect(actor.current_action=="work" and actor.location_id=="bengkel","Budi bekerja di bengkel")
	var player = budi.performer
	var cameras = world.get_node("Cameras")
	cameras.tour_budi()
	var cam = cameras.tactical
	await create_timer(.6).timeout
	cam.set_process(false)
	var tour_start: int = Time.get_ticks_usec()
	world.get_node("HUD").hide()
	var left_err := 0.0
	var right_err := 0.0
	for i in range(529 if not movie.is_empty() else 8):
		var t: float = i/24.0 if not movie.is_empty() else [0.,2.66,8.25,9.65,12.2,13.8,18.0,21.5][i]
		cam.sample_tour(t)
		var bench = player.station
		left_err=maxf(left_err, player.left_contact.distance_to(bench.to_global(bench.brace)))
		right_err=maxf(right_err, player.right_contact.distance_to(bench.to_global(bench.grip)))
		if not movie.is_empty():
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg(movie.path_join("%05d.jpg"%i),.94)
		else:
			await photo(["atap","jalan","bengkel","wajah","profil","belakang","tiga-perempat","kontak"][i])
		await process_frame
	expect(left_err<.012 and right_err<.012,"Genggaman terlepas lebih dari 12 mm")
	if not movie.is_empty(): print("Captured frames=529 time_s=",(Time.get_ticks_usec()-tour_start)/1000000.)
	print("Budi tick=",world.panel.state.world.tick," action=",actor.current_action," bones=",player.skeleton.get_bone_count()," max palm marker error metres L=",left_err," R=",right_err)
	if not folder.is_empty() and movie.is_empty():
		cam.global_position = budi.camera_anchor()+Vector3(.77,1.62,.15)
		cam.look_at(budi.camera_anchor()+Vector3(.05,1.56,0))
		await photo("potret-godot")
		cam.sample_tour(0)
		await profile_view("Roof")
		var all_visible := false
		for candidate: Vector3 in [Vector3(0,22,13),Vector3(0,27,3),Vector3(1,29,-2),Vector3(-1,32,3)]:
			cam.global_position = candidate
			cam.look_at(Vector3(0,0,-1))
			var seen := 0
			for resident in world.residents.values():
				var target: Vector3 = resident.view.camera_anchor()+Vector3.UP*1.43
				var ray := PhysicsRayQueryParameters3D.create(cam.global_position,target,1)
				if cam.is_position_in_frustum(target) and cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(): seen+=1
			if seen==6:
				all_visible = true
				break
		expect(all_visible,"Enam warga dalam frustum dan garis pandang kamera")
		await profile_view("Six")
		await photo("enam-warga")
	# Raycast to the live selection collider, then to the shop's actual facade.
	world.get_node("HUD").show()
	for entry in [[budi.camera_anchor()+Vector3.UP*1.2,budi.camera_anchor()+Vector3(1.8,1.3,.15)], [Vector3(6.7,1.5,9),Vector3(3.3,1.72,9)]]:
		cam.global_position=entry[1]
		cam.look_at(entry[0])
		await physics_frame
		var click:=InputEventMouseButton.new()
		click.position=cam.unproject_position(entry[0])
		click.button_index=MOUSE_BUTTON_LEFT
		click.pressed=true
		root.push_input(click,true)
		if entry[0].x<0:
			expect(world.selected_id=="warga-04","Klik Budi")
			if not folder.is_empty() and movie.is_empty(): await photo("inspektor-budi")
		else: expect(world.panel.get_node("Inspector/Box/Header/Name").text=="Warung Sari","Klik warung")
	expect(world.panel.state.world.tick==2,"Kamera dan inspeksi mempertahankan tick")
	if not folder.is_empty() and movie.is_empty(): await photo("inspektor-warung")
	var head: int = world.last_version
	var run_id: String = world.run_id
	world.get_node("API").review(run_id,0,true)
	if not await until(func(): return world.replay and int(world.panel.state.world.tick)==0):
		quit(1)
		return
	expect(world.residents["warga-04"].view==budi,"Replay mempertahankan instance Budi")
	await create_timer(.7).timeout
	cameras.portrait_budi()
	expect(cam.current and cam.portrait_subject == player and cam.fov == 30,"Mode potret aktif pada kepala Budi")
	if not portrait_movie.is_empty():
		world.get_node("HUD").hide()
		var first_angle: float = cam.yaw
		for i in range(193):
			cam.yaw = first_angle + TAU*smoothstep(0.,192.,i)
			cam.follow_face()
			await RenderingServer.frame_post_draw
			expect(root.get_texture().get_image().save_jpg(portrait_movie.path_join("%05d.jpg"%i),.94)==OK,"Rekam orbit potret")
			await process_frame
		world.get_node("HUD").show()
	if not folder.is_empty() and movie.is_empty():
		world.get_node("HUD").hide()
		# Perspective matched to the portrait's measured face plane and vertical frame.
		var centre: Vector3 = player.skeleton.to_global(Vector3(-.0494,1.52876,.14002))
		var direction: Vector3 = player.skeleton.global_basis*Vector3(-.23176,-.07381,.96997)
		var up: Vector3 = player.skeleton.global_basis*Vector3(.06008,.99422,.08898)
		cam.fov=30
		cam.global_position=centre+direction*.913
		cam.look_at(centre,up)
		await photo("potret-diam")
		for entry in [["depan",0.0],["tiga-perempat-diam",.65],["samping",-PI*.5],["tengkuk",PI]]:
			var local_target := Vector3(0,1.57,.045)
			var target: Vector3 = player.skeleton.to_global(local_target)
			var ray: Vector3 = player.skeleton.global_basis*Vector3(sin(entry[1]),.035,cos(entry[1]))
			cam.global_position=target+ray*.86
			cam.look_at(target)
			await photo(entry[0])
		world.get_node("HUD").show()
	world.get_node("API").return_live()
	if not await until(func(): return not world.replay and int(world.panel.state.world.tick)==2):
		quit(1)
		return
	expect(world.last_version==head,"Replay mempertahankan versi head")
	if not failed: print("OK: Godot HTTP end-to-end Warung Sari")
	quit(int(failed))

func profile_view(label: String) -> void:
	await create_timer(.55).timeout
	var frames := 0
	var begin := Time.get_ticks_usec()
	while Time.get_ticks_usec()-begin<3000000:
		await process_frame
		frames+=1
	var ms := (Time.get_ticks_usec()-begin)/1000.
	print(label," viewport=",root.size," frames=",frames," seconds=",ms/1000.," FPS=",1000.*frames/ms," mean_ms=",ms/frames)

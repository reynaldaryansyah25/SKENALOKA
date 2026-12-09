extends SceneTree

func _initialize() -> void:
	run.call_deferred()

func capture(label: String) -> void:
	var folder:=OS.get_environment("SKENALOKA_PACKED_CAPTURE")
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	if root.get_texture().get_image().save_png(folder.path_join(label+".png"))!=OK:
		push_error("Gagal merekam ekspor "+label)
		quit(1)

func run() -> void:
	create_timer(15).timeout.connect(func(): push_error("Desktop timeout"); quit(1))
	if change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene")) != OK:
		quit(1)
		return
	await scene_changed
	var shell = current_scene
	var assets: Array[String]=[
		"res://world/village/foliage/kelapa.glb","res://world/village/foliage/pisang.glb",
		"res://world/village/foliage/daun-dekat.glb","res://world/village/foliage/daun-jauh.glb",
		"res://world/village/materials/sawah.tres","res://world/village/materials/papan-warung.webp",
		"res://ui/components/lambang.svg","res://ui/components/simbol.svg"]
	for path in assets:
		if not ResourceLoader.exists(path) or load(path)==null:
			push_error("Aset visual gagal dibuka dalam PCK: "+path)
			quit(1)
			return
	var preview := "--lihat-budi" in OS.get_cmdline_user_args()
	if not preview:
		while shell.studio.current.is_empty(): await process_frame
		await capture("ekspor-studio")
		shell.studio.open()
	while shell.world==null or shell.world.residents.size()!=6:
		await process_frame
	for entry in shell.world.residents.values():
		var actor=entry.view.performer
		if not actor or not actor.skeleton or actor.skeleton.get_bone_count()!=47:
			push_error("Rig warga tidak lengkap di PCK")
			quit(1)
			return
	for id in ["warga-03","warga-06"]:
		var performer=shell.world.residents[id].view.performer
		if performer.find_children("Kaus*","MeshInstance3D",true,false).is_empty():
			push_error("Busana berkulit gagal dimuat dari PCK: "+id)
			quit(1)
			return
	print("OK: delapan resource visual, enam rig 47 tulang, dan kaus Wati/Agus termuat dari ekspor.")
	if preview:
		var world = shell.world
		var budi = world.residents["warga-04"]
		var camera = world.get_node("Cameras").tactical
		while not camera.current or camera.elapsed < 0: await process_frame
		if budi.state.current_action != "work" or not budi.view.at_bench or world.panel.state.world.tick != 2 or budi.view.performer.skeleton.get_bone_count() != 47:
			push_error("Pratinjau gagal membuka Budi yang bekerja di bengkel.")
			quit(1)
			return
		world.get_node("Cameras").portrait_budi()
		if camera.portrait_subject != budi.view.performer:
			quit(1)
			return
		print("OK: tur Warung Sari dan mode Potret pada tick 2.")
	await capture("ekspor-budi" if preview else "ekspor-dunia")
	shell.show_analytics()
	while shell.analytics.report.is_empty():
		await process_frame
	await capture("ekspor-analytics")
	print("OK: kandidat desktop membuka Studio, enam warga, dan Analytics.")
	quit(0)

extends SceneTree

var app
var studio
var dash
var world
var failed := false
var movie_dir := OS.get_environment("SKENALOKA_DEMO_FRAMES")
var output := OS.get_environment("SKENALOKA_DASH_CAPTURE")


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, reason: String) -> void:
	if not ok:
		failed = true
		push_error(reason)


func until(condition: Callable, label: String) -> bool:
	var start := Time.get_ticks_msec()
	while not condition.call():
		if Time.get_ticks_msec() - start > 10000:
			check(false,"Timeout: "+label)
			quit(1)
			return false
		await process_frame
	return true


func fits(control: Control) -> void:
	var rect := control.get_global_rect()
	check(root.get_visible_rect().encloses(rect) and rect.size.y > 5 and rect.size.x > 5,
		"Kontrol terpotong: %s %s" % [control.name,rect])


func capture(label: String) -> void:
	if output.is_empty() or DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(output.path_join("%s-%d.png" % [label,root.size.x]))==OK,"Capture")


func record_viewport() -> void:
	var n := 0
	while not movie_dir.is_empty():
		await RenderingServer.frame_post_draw
		if movie_dir.is_empty(): return
		root.get_texture().get_image().save_jpg(movie_dir.path_join("frame%05d.jpg" % n),0.92)
		n += 1
		await create_timer(0.08).timeout


func hold_for_movie() -> void:
	if not movie_dir.is_empty():
		await create_timer(1.15).timeout


func run() -> void:
	await process_frame
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--size="):
			var dims = arg.trim_prefix("--size=").split("x")
			var expected := Vector2i(int(dims[0]),int(dims[1]))
			if DisplayServer.get_name()=="headless":
				root.content_scale_size = expected
				await process_frame
				check(Vector2i(root.get_visible_rect().size)==expected,"Viewport logis %s" % root.get_visible_rect().size)
			else:
				check(root.size==expected,"Resolusi aktual %s" % root.size)
	print("Ukuran window uji=",root.size)
	var start := Time.get_ticks_msec()
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	app = current_scene
	studio = app.studio
	dash = app.analytics
	if "--fault" in OS.get_cmdline_user_args():
		await until(func(): return not studio.busy and studio.status.text.contains("gangguan"),"pesan backend")
		studio.get_node("Heading/Refresh").pressed.emit()
	await until(func(): return not studio.busy and not studio.current.is_empty(),"Project Studio")
	print("Studio siap ms=",Time.get_ticks_msec()-start)
	fits(studio.projects)
	fits(studio.form.get_node("CreateProject"))
	if not movie_dir.is_empty(): record_viewport()
	await capture("studio")
	await hold_for_movie()
	var pid: String = studio.current.project_id
	studio.form.get_node("Name").text = "Proyek uji navigasi"
	studio.form.get_node("Name").text_changed.emit("Proyek uji navigasi")
	studio.form.get_node("CreateProject").pressed.emit()
	await until(func(): return app.world!=null and app.world.residents.size()==6,"proyek baru")
	check(app.project_id!=pid and app.world.panel.state.world.tick==0,"Proyek terisolasi")
	app.show_studio()
	await until(func(): return not studio.busy and studio.rows.size()==2,"katalog")
	for i in studio.rows.size():
		if studio.rows[i].project_id==pid:
			studio.projects.select(i)
			studio.projects.item_selected.emit(i)
	start=Time.get_ticks_msec()
	studio.get_node("Body/Library/Open").pressed.emit()
	await until(func(): return app.project_id==pid and app.world.residents.size()==6,"buka proyek arsip")
	print("Dunia siap ms=",Time.get_ticks_msec()-start)
	world=app.world
	var version: int=world.last_version
	var rid: String=world.run_id
	check(world.panel.state.world.tick==16,"Head tersimpan harus t16")
	world.select_agent("warga-04")
	var inspector: Control = world.panel.get_node("Inspector")
	var modes: Control = world.get_node("HUD/CameraPanel")
	var dock: Control = world.panel.get_node("Bar")
	var history: BaseButton = inspector.get_node("Box/HistoryToggle")
	check(world.get_node("Cameras").tactical.current, "Proyek dibuka dari sudut atap")
	check(inspector.visible and not inspector.get_node("Box/Details").visible, "Inspektor ringkas")
	check(app.menu.get_node("Project").text==studio.current.name, "Nama proyek aktif di sidebar")
	await process_frame
	fits(modes)
	fits(inspector)
	check(not modes.get_global_rect().intersects(inspector.get_global_rect()), "Kamera dan inspektor terpisah")
	await capture("dunia")
	if not output.is_empty():
		world.get_node("Cameras").portrait_selected()
		await process_frame
		await capture("inspektor")
	history.button_pressed = true
	await process_frame
	check(inspector.get_node("Box/Details").is_visible_in_tree(), "Riwayat dapat dibuka")
	fits(inspector)
	check(not inspector.get_global_rect().intersects(dock.get_global_rect()), "Riwayat dan kontrol simulasi terpisah")
	world.inspect_place("Warung Sari", "Kios pangan desa.")
	await process_frame
	check(not history.visible and inspector.size.y < 180, "Inspektor objek menyesuaikan isi")
	world.select_agent("warga-04")
	check(history.visible and not history.button_pressed, "Profil warga kembali ringkas")
	await hold_for_movie()
	start=Time.get_ticks_msec()
	app.show_analytics()
	await until(func(): return not dash.report.is_empty() and not dash.pair.is_empty() and not dash.page.is_empty(),"Analytics")
	print("Analytics lengkap ms=",Time.get_ticks_msec()-start)
	check(dash.report.metrics.warehouse==16 and dash.report.run.run_id==rid,"Metrik run B")
	check(dash.get_node("Tabs/Ringkasan/Stock").points.size()==13,"Grafik stok per tick")
	var tabs: TabContainer=dash.get_node("Tabs")
	await hold_for_movie()
	tabs.current_tab=2
	dash.measure.select(1)
	dash.measure.item_selected.emit(1)
	var chart=dash.comparison.get_node("Plots/Bars")
	check(chart.points[0].value==4 and chart.points[1].value==16,"Bar A/B")
	await process_frame
	fits(chart)
	fits(dash.comparison.get_node("Selectors/B"))
	await capture("perbandingan")
	await hold_for_movie()
	tabs.current_tab=1
	dash.people.select(4)
	dash.people.item_selected.emit(4)
	await until(func(): return dash.page.get("agent") is Dictionary and dash.events.item_count>0,"Riwayat Budi")
	dash.events.select(dash.events.item_count-1)
	dash.events.item_selected.emit(dash.events.item_count-1)
	await until(func(): return not dash.selected_event.is_empty(),"Decision trace")
	check(dash.selected_event.payload.agent_id=="warga-04","Detail event terpilih")
	await hold_for_movie()
	fits(dash.activity.get_node("Filters/Replay"))
	var historical_tick: int=dash.selected_event.tick
	dash.activity.get_node("Filters/Replay").pressed.emit()
	await until(func(): return world.replay and world.panel.state.world.tick==historical_tick,"Replay timeline")
	check(world.last_version==version and world.get_node("API").state.world.tick==16,"Head live terpelihara")
	await hold_for_movie()
	world.get_node("API").return_live()
	await until(func(): return not world.replay,"Kembali live")
	world.panel.buttons.get_node("Experiments").button_pressed=true
	check(world.panel.get_node("Bar/Box/Experiment").visible,"Experiment Panel")
	app.show_studio()
	await until(func(): return not studio.busy and studio.current.project_id==pid,"Kembali Studio")
	check(world.run_id==rid and world.last_version==version and world.residents.size()==6,"Navigasi tidak memutasi dunia")
	if "--profile" in OS.get_cmdline_user_args():
		studio.get_node("Body/Library/Open").pressed.emit()
		await until(func(): return not app.get_node("Pages").visible,"profil dunia")
		world.panel.buttons.get_node("Play").pressed.emit()
		await until(func(): return world.panel.state.playing,"Play untuk profil")
		await create_timer(1.5).timeout
		var first: int = world.panel.state.world.tick
		var begin := Time.get_ticks_usec()
		var frames := 0
		while Time.get_ticks_usec()-begin < 4000000:
			await process_frame
			frames+=1
		print("FPS_RENDER=",frames*1000000.0/(Time.get_ticks_usec()-begin)," viewport=",root.size,
			" tick_awal=",first," tick_akhir=",world.panel.state.world.tick," video_bytes=",Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),
			" engine_static_bytes=",Performance.get_monitor(Performance.MEMORY_STATIC))
		world.panel.buttons.get_node("Pause").pressed.emit()
		await until(func(): return not world.panel.state.playing,"Pause setelah profil")
		if OS.get_name()=="Windows":
			var memory := []
			OS.execute("powershell.exe",["-NoProfile","-Command","(Get-Process -Id %d).WorkingSet64" % OS.get_process_id()],memory)
			print("Godot working_set_bytes=",str(memory[0]).strip_edges() if not memory.is_empty() else "unavailable")
	if not movie_dir.is_empty():
		movie_dir = ""
		await create_timer(0.25).timeout
	if not failed: print("OK: Godot HTTP end-to-end Studio, grafik, A/B, timeline dan replay")
	quit(int(failed))

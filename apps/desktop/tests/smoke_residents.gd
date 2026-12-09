extends SceneTree

var folder := OS.get_environment("SKENALOKA_CAST_DIR")
var frames := OS.get_environment("SKENALOKA_CAST_FRAMES")
var failed := false
var app
var world
var cam
var ids: Array
const Cast = preload("res://agents/residents/catalog.gd")

func _initialize() -> void:
	start.call_deferred()

func check(ok: bool, hint: String) -> void:
	if not ok:
		failed=true
		push_error(hint)

func until(fn: Callable) -> bool:
	var deadline := Time.get_ticks_msec()+18000
	while not fn.call() and Time.get_ticks_msec()<deadline: await process_frame
	return fn.call()

func capture(label: String) -> void:
	if folder.is_empty(): return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png(folder.path_join(label+".png"))==OK,label)

func review(tick: int) -> bool:
	world.get_node("API").review(world.run_id,tick,true)
	return await until(func(): return world.replay and int(world.panel.state.world.tick)==tick)

func measure(label: String) -> void:
	if folder.is_empty() or not frames.is_empty(): return
	await create_timer(.35).timeout
	var start_us := Time.get_ticks_usec()
	var count := 0
	while Time.get_ticks_usec()-start_us<3000000:
		await process_frame
		count+=1
	var duration: float=(Time.get_ticks_usec()-start_us)*.001
	print("VIEW ",label," ",root.size," frames=",count," fps=",1000.*count/duration," mean_ms=",duration/count)

func select_at(point: Vector3) -> void:
	var click := InputEventMouseButton.new()
	click.position=cam.unproject_position(point)
	click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true
	root.push_input(click,true)

# Read the exported shoe geometry and its skin binding; no assumptions about ankle height.
func sole_samples(actor) -> Array:
	var samples: Array=[]
	var shoes=actor.find_children("Sepatu*","MeshInstance3D",true,false)
	if shoes.is_empty(): return samples
	var shoe: MeshInstance3D=shoes[0]
	var a:=shoe.mesh.surface_get_arrays(0)
	var vertices: PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array=a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
	var stride:=weights.size()/vertices.size()
	for side in [-1,1]:
		for front in [-1,1]:
			var best:=-1
			var score:=INF
			for i in vertices.size():
				var v:=vertices[i]
				if v.x*side<0.0 or (v.z-.067)*front<0.0: continue
				if v.y<score:
					score=v.y
					best=i
			if best<0: continue
			var bindings: Array=[]
			for j in stride:
				var k:=best*stride+j
				if weights[k]<.0001: continue
				var bind:=indices[k]
				var bone:=actor.skeleton.find_bone(shoe.skin.get_bind_name(bind)) as int
				if bone<0: bone=shoe.skin.get_bind_bone(bind)
				bindings.append([bone,shoe.skin.get_bind_pose(bind)*vertices[best],weights[k]])
			samples.append(bindings)
	return samples

func floor_error(actor, samples: Array) -> float:
	var worst:=0.
	for sample in samples:
		var p:=Vector3.ZERO
		for bind in sample:
			p+=(actor.skeleton.get_bone_global_pose(bind[0])*bind[1])*bind[2]
		worst=maxf(worst,absf(actor.skeleton.to_global(p).y))
	return worst

func face_camera(v, slug: String) -> void:
	var rig: Skeleton3D=v.performer.skeleton
	var head := rig.get_bone_global_pose(rig.find_bone("head"))
	var at: Vector3=rig.to_global(head*Vector3(0,-.025,.065))
	var offset: Vector3 = Vector3(-.23,.035,.973)
	if slug=="budi":
		at=rig.to_global(Vector3(-.0494,1.52876,.14002))
		offset=Vector3(-.23176,-.07381,.96997)
	cam.fov=30
	cam.global_position=at+rig.global_basis*offset*(1.14 if slug=="sari" else .96)
	cam.look_at(at)

# Test contact in the imported skeleton, independently of the IK target markers.
func finger_clearance(actor,side: String) -> float:
	var pad: Vector3=actor.skeleton.to_global(actor.point("f33"+side))
	var station=actor.station
	if side=="L":
		var p: Vector3=station.to_local(pad)-station.CENTRE
		return absf(Vector2(Vector2(p.x,p.z).length()-.258,p.y).length()-.039)
	var q: Vector3=station.wrench.to_local(pad)-Vector3(-.102,0,0)
	var outside:=q.abs()-Vector3(.0885,.0045,.008)
	return outside.max(Vector3.ZERO).length()+minf(0.,maxf(outside.x,maxf(outside.y,outside.z)))

func gait_check(actor,slug: String) -> void:
	actor.location_id=""
	var increment: float=actor.STRIDE_LENGTH/100.
	actor.stride=0.
	var worst:=0.
	var swing_height:=0.
	var last:=Vector3.ZERO
	for i in 120:
		actor.present(1./60.,increment,"move",false)
		var ankle: Vector3=actor.point("footL")
		var t:=fposmod(actor.stride/TAU,1.)
		if i>14 and t>.025 and t<.47:
			worst=maxf(worst,absf(ankle.z-last.z+increment))
		swing_height=maxf(swing_height,ankle.y-float(actor.rest.footL.y))
		last=ankle
	print("GAIT ",slug," stance slip per sample_mm=",worst*1000.," swing_m=",swing_height)
	check(worst<.005 and swing_height>.04,"Pijakan saat berjalan "+slug)

func daylight_faces(group: Array) -> void:
	for id in group:
		var actor=world.residents[id].view
		var rig: Skeleton3D=actor.performer.skeleton
		check(world.residents[id].state.current_action=="wait","Potret pada jeda yang tercatat "+str(id))
		var slug: String=Cast.PROFILES[id].id
		var at:=rig.to_global(rig.get_bone_global_pose(rig.find_bone("head"))*Vector3(0,-.008,.060))
		cam.fov=30
		for kind in ["wajah","profil"]:
			if kind=="wajah":
				cam.portrait(actor)
				cam.set_process(false)
				await capture(kind+"-pembanding-"+slug)
				cam.portrait_subject=null
				continue
			var directions: Array=[Vector3(.94,.045,.30),Vector3(-.94,.045,.30)]
			cam.fov=30
			for dir in directions:
				var eye: Vector3=at+rig.global_basis*dir*(1.12 if slug=="sari" else .98)
				var ray:=PhysicsRayQueryParameters3D.create(at,eye,1)
				if cam.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
					cam.global_position=eye
					cam.look_at(at)
					await capture(kind+"-pembanding-"+slug)
					break

func start() -> void:
	change_scene_to_file("res://main/desktop.tscn")
	await scene_changed
	app=current_scene
	if not await until(func(): return not app.studio.busy and not app.studio.current.is_empty()):
		push_error("Studio gagal membaca proyek");quit(1);return
	await capture("studio")
	app.studio.get_node("Body/Library/Open").pressed.emit()
	if not await until(func(): return app.world and app.world.residents.size()==6):
		push_error("Dunia gagal dibuka");quit(1);return
	world=app.world
	ids=world.residents.keys()
	ids.sort()
	var version: int=world.last_version
	var cameras=world.get_node("Cameras")
	cam=cameras.tactical
	cam.set_process(false)
	cam.make_current()
	var hud=world.get_node("HUD")
	hud.hide()
	if not await review(0): quit(1);return
	await create_timer(.63).timeout
	for id in ids:
		var slug: String=Cast.PROFILES[id].id
		var v=world.residents[id].view
		check(v.performer.skeleton.get_bone_count()==47,"Rig "+slug)
		check(v.performer.find_children("Kuku_tangan*","MeshInstance3D",true,false).size()==1,
			"Kuku mengikuti rig "+slug)
		face_camera(v,slug)
		await capture("wajah-"+slug)
		if not folder.is_empty():
			var rig: Skeleton3D=v.performer.skeleton
			var at: Vector3=rig.to_global(rig.get_bone_global_pose(rig.find_bone("head"))*Vector3(0,-.015,.03))
			cam.global_position=at+rig.global_basis*Vector3(.94,.04,.26)*1.08
			cam.look_at(at)
			await capture("profil-"+slug)
	var all_visible := false
	var roof := Vector3(0,25,11)
	for pos: Vector3 in [Vector3(0,24,12),Vector3(1,31,4),Vector3(0,36,.5),Vector3(0,40,0)]:
		cam.fov=58
		cam.global_position=pos
		cam.look_at(Vector3(0,0,-1))
		var seen := 0
		for id in ids:
			var at: Vector3=world.residents[id].view.camera_anchor()+Vector3.UP*1.4
			if cam.is_position_in_frustum(at) and cam.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(pos,at,1)).is_empty(): seen+=1
		if seen==6:
			print("Six visible from ",pos)
			all_visible=true
			break
	check(all_visible,"Enam warga di dalam pandangan")
	await capture("enam-warga")
	await measure("six")
	roof=Vector3(10.6,20.8,24.4)
	for entry in [[0,"pagi"],[66,"siang"],[129,"sore"],[156,"malam"]]:
		if not await review(entry[0]): quit(1);return
		check(world.daylight.phase==entry[1],"Jam rekaman "+str(entry))
		cam.fov=45
		cam.global_position=roof
		cam.look_at(Vector3(.0,.30,-.50))
		await capture(entry[1])
		if entry[0] in [0,156]: await measure(entry[1])
	if not folder.is_empty():
		for pair in [[34,["warga-01","warga-03"]],[35,["warga-02","warga-05"]],[36,["warga-04","warga-06"]]]:
			if not await review(pair[0]): quit(1);return
			await create_timer(.69).timeout
			await daylight_faces(pair[1])
		cameras.tour_budi()
		cam.sample_tour(0)
		await capture("atap-pembanding")
		cam.sample_tour(2.66)
		await capture("jalan-pembanding")
	if not await review(2): quit(1);return
	await create_timer(.8).timeout
	for id in ids:
		var slug: String=Cast.PROFILES[id].id
		var r: Dictionary=world.residents[id]
		var v=r.view
		var actor=v.performer
		var samples:=sole_samples(actor)
		check(samples.size()==4,"Sampel telapak sepatu "+slug)
		var floor_mm:=floor_error(actor,samples)*1000.
		if slug=="budi":
			var distal:=Vector2.ZERO
			for frame in 120:
				actor.present(1./30.,0.,"work",true)
				distal.x=maxf(distal.x,finger_clearance(actor,"L"))
				distal.y=maxf(distal.y,absf(finger_clearance(actor,"R")))
			print("BUDI middle distal clearance_mm=",distal*1000.)
			check(distal.x<.019 and distal.y<.019,"Genggaman fisik roda dan kunci")
		else:
			var errs := Vector2.ZERO
			var soles := Vector2.ZERO
			var finger_error := 0.0
			for frame in 160:
				actor.present(1./30.,0.,r.state.current_action,false)
				if actor.blend<.999: continue
				floor_mm=maxf(floor_mm,1000*floor_error(actor,samples))
				errs.x=maxf(errs.x,actor.left_contact.distance_to(actor.skeleton.to_global(actor.targets[0])))
				errs.y=maxf(errs.y,actor.right_contact.distance_to(actor.skeleton.to_global(actor.targets[1])))
				soles.x=maxf(soles.x,absf(actor.feet[0].y))
				soles.y=maxf(soles.y,absf(actor.feet[1].y))
				if slug=="dewi":
					var pad: Vector3=actor.pencil.to_local(actor.skeleton.to_global(actor.point("f23R")))
					finger_error=maxf(finger_error,pad.distance_to(Vector3(.006,.043,-.008)))
				elif slug=="agus":
					for side: String in ["L","R"]:
						var pad: Vector3=actor.item.to_local(actor.skeleton.to_global(actor.point("f33"+side)))
						finger_error=maxf(finger_error,pad.distance_to(Vector3(.18 if side=="L" else -.18,.081,.016)))
			print("CONTACT ",slug," ",r.state.current_action," hands_m=",errs," feet_m=",soles)
			check(actor.item.visible and actor.blend>.99,"Kerja terhubung ke tick 2: "+slug)
			check(errs.x<.018 and errs.y<.018 and soles.x<.025 and soles.y<.025,"Kontak: "+slug)
			if slug in ["dewi","agus"]:
				print("DISTAL ",slug," error_mm=",finger_error*1000)
				check(finger_error<.020,"Ujung jari menyentuh benda "+slug)
		print("SHOE ",slug," heel_toe_mm=",floor_mm)
		check(floor_mm<25.,"Sepatu bertumpu di tanah "+slug)
		if slug!="budi" and not folder.is_empty():
			await until(func(): return actor.phase>.51 and actor.phase<.65)
		var look: Vector3=actor.skeleton.to_global(Vector3(0,.90,.10))
		cam.fov=46
		var shot: Vector3={"sari":Vector3(-1.27,.45,2.10),"joko":Vector3(1.27,.45,2.10),"wati":Vector3(.20,.43,2.25),"dewi":Vector3(1.97,.47,.44),"agus":Vector3(-1.94,.47,.52),"budi":Vector3(2.05,.59,.87)}[slug]
		cam.global_position=look+shot
		cam.look_at(look)
		await capture("kerja-"+slug)
		if slug!="budi" and not folder.is_empty():
			var grip: Vector3=(actor.left_contact+actor.right_contact)*.5
			cam.fov=36
			cam.global_position=grip+shot.normalized()*.65+Vector3.UP*.19
			cam.look_at(grip)
			await capture("tangan-"+slug)
		if slug=="budi" and not folder.is_empty():
			var centre: Vector3=actor.station.to_global(actor.station.CENTRE)
			cam.fov=43
			cam.global_position=centre+Vector3(.42,.51,.32)
			cam.look_at(centre+Vector3.UP*.038)
			await capture("tangan-budi")
	cameras.tour_budi()
	cam.sample_tour(0)
	await capture("atap")
	cam.sample_tour(2.66)
	await capture("jalan")
	var budi=world.residents["warga-04"].view
	var person: Vector3=budi.camera_anchor()+Vector3.UP*1.26
	var motor:=Vector3(-5.35,.55,-13.05)
	var last_eye: Vector3
	var last_aim: Vector3
	var selected := false
	for i in (range(673) if not frames.is_empty() else [0,528,552,553,612,632,672]):
		if i<=528:
			cam.sample_tour(i/24.)
			last_eye=cam.global_position
			last_aim=cam.focus
		elif i<=553:
			var t:=smoothstep(528,552,i)
			var eye:=last_eye.lerp(person+Vector3(1.83,.26,.25),t)
			cam.global_position=eye
			cam.look_at(last_aim.lerp(person,t))
			hud.show()
			if i==552:
				select_at(person)
				selected=world.selected_id=="warga-04"
				check(selected,"Klik Budi dalam pengambilan")
				await capture("inspektor")
		else:
			var t:=smoothstep(553,622,i)
			cam.global_position=(person+Vector3(1.83,.26,.25)).lerp(motor+Vector3(2.5,.92,1.85),t)
			cam.look_at(person.lerp(motor,t))
			if i==632:
				select_at(motor)
				check(world.place.get("title")=="Motor bengkel","Klik motor dalam pengambilan: "+str(world.place))
				await capture("pilih-motor")
		if not frames.is_empty():
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_jpg(frames.path_join("%05d.jpg"%i),.93)==OK,"Rekam bingkai")
		await process_frame
	for kind in ["Sapi pekarangan","Rumpun pisang","Rumah Teras","Rumpun bambu"]:
		var targets: Array=world.get_node("Village").find_children("*","StaticBody3D",true,false).filter(func(b): return b.get_meta("title","")==kind)
		check(not targets.is_empty(),"Objek desa "+kind)
		if targets.is_empty(): continue
		var at: Vector3=targets[0].global_position+Vector3.UP*(1.20 if kind=="Rumah Teras" else .85)
		var success:=false
		for delta: Vector3 in [Vector3(0,.1,3.3),Vector3(2.9,.2,.36),Vector3(-3.4,.2,.16)]:
			cam.global_position=at+delta
			cam.look_at(at)
			select_at(at)
			if world.place.get("title")==kind:
				success=true
				break
		check(success,"Pilihan melalui raycast: "+kind)
	world.get_node("API").return_live()
	if not await until(func(): return not world.replay and int(world.panel.state.world.tick)==156):
		quit(1);return
	check(version==world.last_version and world.residents.size()==6,"Head/identitas setelah replay")
	app.show_analytics()
	if not await until(func(): return not app.analytics.report.is_empty()): quit(1);return
	await capture("analytics")
	await until(func(): return not app.analytics.page.is_empty())
	for id in ids: gait_check(world.residents[id].view.performer,Cast.PROFILES[id].id)
	if not failed: print("OK: Godot HTTP end-to-end enam warga, empat waktu, kontak dan seleksi")
	quit(int(failed))

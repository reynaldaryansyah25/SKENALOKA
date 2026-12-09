extends SceneTree

# Run with the desktop project and a real rendering driver after importing the GLBs.
const Cast = preload("res://agents/residents/catalog.gd")

func _initialize() -> void:
	render.call_deferred()

func render() -> void:
	var studio := SubViewport.new()
	studio.size = Vector2i(600, 600)
	studio.world_3d = World3D.new()
	studio.msaa_3d = Viewport.MSAA_4X
	root.add_child(studio)
	var light := Environment.new()
	light.background_mode = Environment.BG_COLOR
	light.background_color = Color("#687269")
	light.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	light.ambient_light_color = Color("#f3efe5")
	light.ambient_light_energy = .85
	studio.world_3d.environment = light
	for setup: Array in [[Vector3(-2.2,3.2,4),Color("#fff1de"),.82],
			[Vector3(2.7,1.8,-2),Color("#e9efef"),.44]]:
		var lamp := DirectionalLight3D.new()
		studio.add_child(lamp)
		lamp.position = setup[0]
		lamp.look_at(Vector3.ZERO)
		lamp.light_color = setup[1]
		lamp.light_energy = setup[2]
	var camera := Camera3D.new()
	studio.add_child(camera)
	camera.fov = 31
	for slug: String in Cast.MODELS:
		var actor: Node3D = Cast.MODELS[slug].instantiate()
		studio.add_child(actor)
		var rig: Skeleton3D = actor.find_children("*","Skeleton3D",true,false)[0]
		for side: String in ["L","R"]:
			var upper := rig.find_bone("upperarm"+side)
			var lower := rig.find_bone("forearm"+side)
			var arm := rig.get_bone_global_rest(lower).origin-rig.get_bone_global_rest(upper).origin
			var relaxed := Vector3(.19 if side=="L" else -.19,-1,.06)
			rig.set_bone_pose_rotation(upper,Quaternion(arm.normalized(),relaxed.normalized()))
		var head := rig.to_global(rig.get_bone_global_rest(rig.find_bone("head")).origin)
		var focus := head + Vector3(0,-.035,.057)
		camera.position = focus + Vector3(-.145,.044,1.02)
		camera.look_at(focus)
		studio.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var image := studio.get_texture().get_image()
		var target := "res://agents/residents/%s-potret.webp" % slug
		if image == null or image.save_webp(ProjectSettings.globalize_path(target),true,.95) != OK:
			push_error("Gagal menyimpan potret " + slug)
			quit(1)
			return
		studio.remove_child(actor)
		actor.free()
	quit()

extends SceneTree


func _initialize() -> void:
	check_main_scene.call_deferred()


func check_main_scene() -> void:
	var main_path: String = "res://main/main.tscn"
	if main_path.is_empty() or change_scene_to_file(main_path) != OK:
		push_error("Scene utama gagal dimuat: " + main_path)
		quit(1)
		return
	await scene_changed
	if not current_scene is Node3D or root.get_camera_3d() == null:
		push_error("Scene utama harus memiliki root Node3D dan kamera 3D aktif.")
		quit(1)
		return
	var meshes := current_scene.find_children("*", "MeshInstance3D", true, false)
	if meshes.is_empty():
		push_error("Scene utama tidak memiliki geometri 3D.")
		quit(1)
		return
	for node in meshes:
		var instance := node as MeshInstance3D
		if instance.mesh == null:
			push_error("Mesh gagal dimuat: " + str(instance.get_path()))
			quit(1)
			return
	print("OK: scene utama 3D, kamera aktif, dan %d mesh termuat." % meshes.size())
	quit(0)

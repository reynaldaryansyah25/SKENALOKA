@tool
extends RefCounted

## Komponen geometri untuk placeholder yang dirakit di ruang lokal induknya.
static var materials := {}


static func material(color: Color) -> StandardMaterial3D:
	if not materials.has(color):
		var surface := StandardMaterial3D.new()
		surface.albedo_color = color
		surface.roughness = 0.94
		materials[color] = surface
	return materials[color]


static func place(parent: Node3D, mesh: Mesh, at: Vector3, surface: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	instance.material_override = surface
	parent.add_child(instance)
	return instance


static func box(parent: Node3D, at: Vector3, size: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return place(parent, mesh, at, material(color))


static func collider(parent: StaticBody3D, at: Vector3, size: Vector3) -> CollisionShape3D:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = at
	parent.add_child(collision)
	return collision


static func beam(parent: Node3D, start: Vector3, end: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.radial_segments = 8
	mesh.rings = 0
	mesh.bottom_radius = radius
	mesh.top_radius = radius * 0.90
	mesh.height = start.distance_to(end)
	var stem := place(parent, mesh, (start + end) * 0.5, material(color))
	stem.quaternion = Quaternion(Vector3.UP, (end - start).normalized())
	return stem


static func sign_text(parent: Node3D, text: String, at: Vector3, height: float) -> void:
	var label := Label3D.new()
	label.text = text
	label.font_size = 64
	label.pixel_size = height / 64.0
	label.outline_size = 0
	label.position = at
	parent.add_child(label)

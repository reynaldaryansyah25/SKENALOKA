@tool
extends Node3D

## Koordinat lokal Roads sama dengan koordinat desa. Lebar jalan dalam meter.
const LINKS := [
	["gerbang", "selatan", 4.2], ["selatan", "simpang", 4.2],
	["simpang", "utara", 4.2], ["utara", "ujung", 3.5],
	["simpang", "barat", 3.4], ["simpang", "timur", 3.4],
	["selatan", "kios", 2.4], ["barat", "ladang", 2.2],
	["timur", "gudang", 2.6], ["utara", "bengkel", 2.4],
]
const FACILITIES := [&"kios", &"ladang", &"gudang", &"bengkel"]

var graph := AStar3D.new()
var point_ids := {}
var overlay: Node3D


func _ready() -> void:
	var lanes := PackedVector4Array()
	var widths := PackedFloat32Array()
	for marker: Marker3D in get_children():
		var id := graph.get_available_point_id()
		graph.add_point(id, marker.position)
		point_ids[marker.name] = id
	for link: Array in LINKS:
		var a: int = point_ids[StringName(link[0])]
		var b: int = point_ids[StringName(link[1])]
		graph.connect_points(a, b)
		var start := graph.get_point_position(a)
		var end := graph.get_point_position(b)
		lanes.append(Vector4(start.x, start.z, end.x, end.z))
		widths.append(link[2] * 0.5)
	var ground: MeshInstance3D = $"../Ground"
	var surface: ShaderMaterial = ground.material_override
	surface.set_shader_parameter("lanes", lanes)
	surface.set_shader_parameter("half_widths", widths)


func path_between(start: StringName, end: StringName) -> PackedVector3Array:
	return graph.get_point_path(point_ids[start], point_ids[end])


func toggle_debug() -> void:
	if overlay:
		overlay.visible = not overlay.visible
		return
	overlay = Node3D.new()
	add_child(overlay)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color("#ffe477")
	var lines := ImmediateMesh.new()
	lines.surface_begin(Mesh.PRIMITIVE_LINES, material)
	for link: Array in LINKS:
		for point: Vector3 in path_between(link[0], link[1]):
			lines.surface_add_vertex(point + Vector3.UP * 0.12)
	lines.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = lines
	overlay.add_child(instance)
	for key: StringName in point_ids:
		var label := Label3D.new()
		label.text = key
		label.font_size = 32
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.position = graph.get_point_position(point_ids[key]) + Vector3.UP * 0.75
		overlay.add_child(label)

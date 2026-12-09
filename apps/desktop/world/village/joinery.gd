@tool
extends RefCounted

const P = preload("res://world/village/parts.gd")
const Boards = preload("res://world/village/materials/boards.tres")

static func zinc(parent: Node3D, width: float, at: Vector3) -> void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var metal:=StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo=true
	metal.vertex_color_is_srgb=true
	metal.cull_mode=BaseMaterial3D.CULL_DISABLED
	metal.roughness=.73
	metal.metallic=.36
	metal.albedo_texture=preload("res://world/village/materials/seng-warung.webp")
	mesh.set_material(metal)
	var waves:=ceili(width/.093)*5
	for i in waves:
		for j in 12:
			for corner: Vector2 in [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.ZERO,Vector2.ONE,Vector2.DOWN]:
				var u: float=(i+corner.x)/waves
				var v: float=(j+corner.y)/12.0
				var oxide:=clampf(.21+.25*sin(u*41.+sin(v*5.))+.27*sin(u*83.)+.28*v*v,0.,1.)
				mesh.set_color(Color("#89867b").lerp(Color("#854f34"),oxide))
				mesh.set_uv(Vector2(u*4.2,v*1.3))
				mesh.add_vertex(Vector3((u-.5)*width,.082+.018*cos(u*waves*TAU/5.)-.16*(v-.5)*1.78,(v-.5)*1.78))
	mesh.generate_normals()
	P.place(parent,mesh.commit(),at,null)

static func shutters(parent: Node3D, x: float, z: float) -> void:
	var paint: StandardMaterial3D=Boards.duplicate()
	paint.albedo_color=Color("#9eb29d")
	for sign_x: float in [-1,1]:
		for slat in 7:
			var board:=P.box(parent,Vector3(x+.296*sign_x,1.22+slat*.13,z+.113),Vector3(.49,.13,.055),Color.WHITE)
			board.material_override=paint
			board.rotation.x=-.27
		P.box(parent,Vector3(x+.533*sign_x,1.62,z+.107),Vector3(.061,1.03,.09),Color.WHITE).material_override=paint
	P.box(parent,Vector3(x,1.005,z+.08),Vector3(1.42,.083,.23),Color.WHITE).material_override=Boards

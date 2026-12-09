@tool
extends RefCounted

# One batched clay mesh per pitch. Overlapping courses cast shadows at a real 28 cm gauge.
static func lay(parent: Node3D, width: float, slope: float, pitch: float, side: int, color: Color, hip := false) -> void:
	var n := ceili(width/.217)
	var across := width/n
	var rows := ceili(slope/.285)
	var step := slope/rows
	var mesh := SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = preload("res://world/village/materials/roof_tiles_14_diffuse.jpg")
	mat.roughness = .92
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.set_material(mat)
	for row in rows:
		for col in n:
			var x0 := col*across-width/2.
			var offset := 0.80 + .19*fposmod(sin(row*14.143+col*5.131)*4563.1,1.0)
			var tint := Color("#ebbaa2").lerp(Color("#a77e66"),(1.-offset)*3.6).lerp(color,.12)
			for seg in 5:
				var quad := PackedVector3Array()
				for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
					var u := (seg+corner.x)/5.
					var down := row*step+corner.y*(step+.052)
					var tile := .012+.044*pow(.5+.5*cos(u*TAU),2)+.023*corner.y
					var edge := width*.5 - maxf(0,slope-down)*cos(pitch)
					var tile_x := clampf(x0+u*across,-maxf(0,edge),maxf(0,edge)) if hip else x0+u*across
					quad.append(Vector3(tile_x,4.432-down*sin(pitch)+tile,side*down*cos(pitch)))
				for k in [0,1,2,0,2,3]:
					mesh.set_color(tint)
					mesh.set_uv(Vector2(quad[k].x*.58,quad[k].z*.58))
					mesh.add_vertex(quad[k])
	mesh.generate_normals()
	var inst := MeshInstance3D.new()
	inst.mesh = mesh.commit()
	parent.add_child(inst)

# Each ridge tile overlaps the downslope mouth of the previous tile. One draw per ridge.
static func ridge(parent: Node3D, start: Vector3, end: Vector3, radius: float) -> void:
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var clay:=StandardMaterial3D.new()
	clay.albedo_texture=preload("res://world/village/materials/roof_tiles_14_diffuse.jpg")
	clay.roughness=.90
	clay.vertex_color_use_as_albedo=true
	clay.vertex_color_is_srgb=true
	clay.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.set_material(clay)
	var line:=(end-start).normalized()
	var across:=line.cross(Vector3.UP).normalized()
	var up:=across.cross(line).normalized()
	var n:=ceili(start.distance_to(end)/.29)
	for cap in n:
		var origin:=start.lerp(end,float(cap)/n)
		var length:=start.distance_to(end)/n+.038
		var color:=Color("#bba18a").lerp(Color("#896f5c"),.5+.45*sin(cap*13.4))
		for j in 12:
			for corner: Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(1,1),Vector2(0,0),Vector2(1,1),Vector2(0,1)]:
				var a:=(j+corner.x)*PI/12.
				var norm:=across*cos(a)+up*sin(a)
				mesh.set_normal(norm)
				mesh.set_color(color)
				mesh.set_uv(Vector2((j+corner.x)*.014,cap*.169+corner.y*.18))
				mesh.add_vertex(origin+line*length*corner.y+norm*radius*(.92+.13*corner.y))
	var instance:=MeshInstance3D.new()
	instance.mesh=mesh.commit()
	parent.add_child(instance)

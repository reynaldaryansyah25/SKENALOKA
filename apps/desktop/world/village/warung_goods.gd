@tool
extends RefCounted

const P = preload("res://world/village/parts.gd")
const TEXTURES = [
	preload("res://world/village/materials/kerupuk-warung.webp"),
	preload("res://world/village/materials/kacang-warung.webp"),
	preload("res://world/village/materials/emping-warung.webp"),
	preload("res://world/village/materials/toples-warung.webp"),
	preload("res://world/village/materials/anyaman-warung.webp")
]
static var meshes := {}

# Ring outlines describe pinched snack bags, screw-top jars and flared woven baskets.
static func geometry(kind: int) -> ArrayMesh:
	if meshes.has(kind): return meshes[kind]
	var profile: Array
	if kind == 4:
		profile=[[0,.62],[.07,.70],[.22,.86],[.90,1.0],[.99,1.06],[1.,1.01],[.92,.91],[.26,.74]]
	elif kind == 3:
		profile=[[0,.80],[.035,.91],[.085,1.],[.77,1.],[.86,.84],[.93,.80],[.945,.89],[1.,.87]]
	else:
		profile=[[0,.13],[.033,.79],[.16,1.],[.64,.95],[.79,.77],[.88,.39],[.92,.23],[1.,.51]]
	var mesh:=SurfaceTool.new()
	mesh.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=TEXTURES[kind]
	mat.roughness=.89 if kind==4 else (.34 if kind==3 else .53)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.set_material(mat)
	for row in range(profile.size()-1):
		for col in 24:
			for k in [Vector2i.ZERO,Vector2i.RIGHT,Vector2i.ONE,Vector2i.ZERO,Vector2i.ONE,Vector2i.DOWN]:
				var u: float=(col+k.x)/24.
				var y: float=profile[row+k.y][0]
				var r: float=profile[row+k.y][1]*.5
				var a:=TAU*u
				if kind<3: r*=1.+.072*cos(5*a+1.7*y)+.036*sin(9*a-4.1*y)
				var x:=sin(a)*r
				var z:=cos(a)*r
				var v:=Vector3(x,y,z)
				if kind<3: v.y+=.018*sin(4*a)*y
				mesh.set_uv(Vector2(u*2.,1.-y))
				mesh.add_vertex(v)
	# Close the lid or gathered folds at the top.
	if kind<4:
		var r: float=profile[-1][1]*.50
		for i in 24:
			for j in [i,-1,i+1]:
				var v:=Vector3.UP if int(j)<0 else Vector3(r*sin(TAU*j/24.),1.,r*cos(TAU*j/24.))
				mesh.set_uv(Vector2(.5+v.x,.04)); mesh.add_vertex(v)
	mesh.generate_normals()
	meshes[kind]=mesh.commit()
	return meshes[kind]

static func place(parent: Node3D, at: Vector3, size: Vector3, kind: int, yaw: float) -> MeshInstance3D:
	var prop:=P.place(parent,geometry(kind),at,null)
	prop.scale=size;prop.rotation.y=yaw
	if kind==3:
		var lid:=CylinderMesh.new()
		lid.radial_segments=16;lid.rings=0;lid.bottom_radius=.45;lid.top_radius=.43;lid.height=.072
		P.place(prop,lid,Vector3.UP*.973,P.material(Color("#814734")))
	return prop
